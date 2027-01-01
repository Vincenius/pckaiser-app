# Architecture Guide

Turn-based mobile strategy game with async online multiplayer (V2; up to 16 humans per match, world always 30 realms — AI fills the rest).
Stack: Flutter + Flame (client) · Dart `shelf` + PostgreSQL (backend) · FCM (push) · Docker + Nginx.

## Principles

- **One game-logic implementation**: all rules in a pure Dart package (`game_core`), shared verbatim by client (local) and server (online). Only persistence/orchestration differ.
- **Pure, deterministic logic**: `(state, action, rng) → state + events`; RNG injected and seeded — testable, and the server can reproduce/validate outcomes.
- No auth in V1 of online; players = device-generated UUIDs.
- Game state is the source of truth — one JSONB column on `matches`, never split across tables.
- The server always validates turns; clients submit actions, never mutate state.
- Push is fire-and-forget; the game works without it.

## Shared Game Core (`packages/game_core`)

```
lib/src/
  state/        # GameState, Realm, Dynasty, Person, Town, Troop, Ship … hand-written toJson/fromJson (add-only forward compat)
  rules/        # economy, population, market, troops, war, espionage, dynasty, titles, offices, events, realm_merge, …
  ai/           # ai_turn.dart — same action primitives as humans
  actions/      # PlayerAction types + validation + applyAction dispatcher
  visibility/   # visibleStateFor(state, slot), IntelReport
  rng/          # seeded Borland-LCG Rng
test/           # golden-state + regression tests per module
```

Key API: `applyAction(GameState, PlayerAction, Rng)`, `runAiTurn`, `advanceUntilHuman`, `completeTurn`, `checkWinCondition`, `visibleStateFor`.

`GameEvent {year, slot, type, visibility, payload}` is the single source for all player-facing notifications (event feed, recap, replay); `visibility` = public / owner / participants.

**Realm indexing**: slots 1–30, `0` = "Niemand" — same in JSON state and `match_players.dynasty_index`.

**Pending decisions** (required for async online): mechanics that prompt a player outside their turn (marriage consent, elector votes, deposition votes, outlawing a peace breaker, convert-or-die, heir choice, coercion) live in a `pendingDecisions` queue `{id, type, decidingSlot, payload}`. Local: resolved inline at the handoff. Online: pipeline pauses, FCM `YOUR_DECISION`, resolved via the turn endpoint. Every type has an AI/default fallback so timeouts can resolve it. Answers given by tapping a tile (`decisionNeedsMap`) cannot be prompted on the online waiting view, which has no map: `relocateCapital` gets a card there that opens `MapViewerScreen(chooseSeat)`, `troopTransfer` waits for the own turn.

## Data Model

```sql
players       (id UUID PK, display_name TEXT, fcm_token TEXT,
               push_opt_out TEXT[],     -- optional notification kinds switched off
               app_version TEXT,        -- build last launched (reported since 0.3.0; null = older)
               locale TEXT,             -- 'de'/'en' for push texts, from Accept-Language (null = de)
               created_at)
matches       (id TEXT PK,                -- 5-letter room code (legacy rows: UUID)
               current_turn UUID→players, state JSONB,
               settings JSONB,         -- e.g. {"turn_timeout_hours":24,"war_round_timeout":600,
                                       --        "reformation_year":1020,"ottoman_year":1040,
                                       --        "war_start_year":1010,"is_public":false,
                                       --        "gender_equal_succession":true,
                                       --        "template":null}  -- matchmaking room type
               turn_deadline TIMESTAMPTZ, status TEXT,  -- waiting|active|finished
               auto_start_at TIMESTAMPTZ,   -- matchmaking room: scheduled start
               expiry_warned_at TIMESTAMPTZ,  -- retention sweep: MATCH_EXPIRING warning sent
               war_prep_fallback_deadline TIMESTAMPTZ,  -- war preparation: fixed fallback start
                                       -- (the agreed duel time may be revised, this may not)
               championship_exits JSONB, -- Weltmeisterschaft only: seats that dropped out, in order
               winner UUID→players, created_at, updated_at)
match_players (match_id, player_id, turn_order SMALLINT,
               dynasty_index SMALLINT,  -- realm slot 1–30
               idle_turns SMALLINT,     -- consecutive timed-out turns; ≥3 ⇒ creator may kick (championship: auto-kick)
               PK (match_id, player_id))
turns         (id UUID PK, match_id, player_id, action JSONB, created_at)  -- audit/replay
championships (year INT PK, match_id, announced_at, old_build_notice_at, finished_at,
               ranking JSONB)          -- final placings, never pruned (FileStore: championships.json)
```

## API (`/api/v1`)

| Method | Path | Description |
|--------|------|-------------|
| POST | `/players` | Register device `{id, display_name, fcm_token}` |
| PATCH | `/players/:id` | Update name / FCM token |
| POST | `/matches` | Create `{player_id, settings}` → `status: waiting`, id = 5-letter room code. `settings.is_public` lists it publicly; `settings.gender_equal_succession` (default true) drops male-priority heirs + the §15.5 Islamic crisis |
| GET | `/matches/public` | List open **public** waiting matches with their settings (turn timer, joined count, host) — the lobby's discovery list. Matchmaking rooms come first, each with `seats` + `auto_start_at` |
| POST | `/matches/:id/join` | Join a waiting match (≤ 16 seats, no fixed count) |
| POST | `/matches/:id/start` | Start the match — creator (first seat) only |
| POST | `/matches/:id/leave` | Leave/delete: waiting + creator → match deleted, otherwise the seat is freed; in a running game the realm falls to the AI (`playerLeft` event, awaited input auto-resolves like the timeout sweep); an empty match is deleted |
| POST | `/matches/:id/kick` | `{player_id, target_player_id}` — creator only, allowed once the target has missed ≥ 3 turns by timeout (`idle_turns`); the realm falls to the AI (`playerKicked` public event). Never in a championship (no creator — 403) |
| GET | `/matches/:id?player_id=` | State **filtered for the requester**; each player row carries `idle_turns` |
| GET | `/matches/:id?player_id=&since=` | Long poll: the match as soon as its `revision` differs from `since`, else `{unchanged: true}` after 25 s |
| POST | `/matches/:id/turn` | Submit turn action or pending decision (resets the seat's `idle_turns`) |
| GET | `/players/:id/matches` | List player's matches (incl. `is_creator`, `unread_messages`) |
| GET | `/players/:id/stats` | The player's statistics and achievements from online matches: `{counters, records, unlocked}` (`PlayerStats` without per-match trackers), see "Player statistics" |
| GET | `/matches/:id/messages?player_id=` | `{unread, contacts}`, see "Messages" |
| GET | `/matches/:id/messages/:ref?player_id=` | One conversation; marks it as read |
| POST | `/matches/:id/messages/:ref` | `{player_id, text}` |
| POST | `/matches/:id/messages/:ref/react` | `{player_id, message_id, emoji}`; `emoji: null` takes the reaction back |
| POST | `/matches/:id/messages/:ref/block` | `{player_id, blocked}` |
| POST | `/matches/:id/messages/:ref/report` | `{player_id, reason, comment, message_id?}` |
| GET | `/championship?player_id=` | `{championship}`: the Weltmeisterschaft open for sign-up (year, `match_id`, `starts_at`, joined/16, `joined_by_me`), `null` outside the sign-up window. `player_id` optional |
| GET | `/championship/results?player_id=` | Hall of fame: every finished championship with its full ranking, newest first. Never exposes player ids (they are credentials); `player_id` optional — marks the requester's own lines `you: true` |

Match ids are 5-letter uppercase room codes (typed by hand; lowercase
accepted on lookup). There is no fixed player count: players join via the
code until the creator starts the game.

### Player ids are credentials (2026-12-03)

A player id is the only proof of identity, so no view shows it to anyone else:
other seats appear as `seatRef(matchId, playerId)` (a hash, fixed per match).
`/kick` accepts it as `target_player_id`. Ids an older server already sent out
stay valid.

### Messages (2026-12-03, user request)

**Group channel "An alle" (2026-12-04, user decision):** `:ref = all`; stored in the same file with `to = '*'` (`ChatMessage.everyone`), read mark `reader>*`; the inbox adds `group {ref, players, unread, last, last_at, last_name}` and `order` (turn order) per contact; one shared rate limit; blocked senders are hidden only for the blocker; at most one push per player while group messages are unread; a report on a group message copies the channel history plus the third parties' names (`ReportRecord.names`); the admin API adds `by`/`to_all`. Clients share one `UnreadMessages` poll per match.

Private one-to-one messages inside a match, championship included
(`message_service.dart`, `chat_models.dart`). Stored apart from the match
(`messages/<match>.json`, deleted with it), so a message never changes a
revision, deadline or the match's age. `:ref` is the other player's `seatRef`.
Former seats stay reachable for reading and reporting. Limits: 500 characters,
10 messages per minute, 200 kept per conversation, one push
(`PushKind.message`, optional, without the text) per unread conversation.
Clients poll (button 20 s, conversation 5 s).

**Emoji reactions (2026-12-27, user request):** one emoji per player and
message, own messages included (`ChatMessage.reactions`, player id → emoji).
Threads send `reactions: [{emoji, mine, names}]` per message; a client hides
the feature when the field is missing (older server). The server accepts
exactly one emoji (`isSingleEmoji`), so a reaction cannot carry text past the
limits or a ban. Blocks and bans apply as for writing, taking one back always
works. Reactions are never unread and send no push. Reports copy them.
Client: `widgets/message_reactions.dart` (quick row, full list with search via
`emoji_picker_flutter`).

Blocks and writing bans are in `moderation.json`, reports in `reports.json`. A
report copies the conversation; a second one for the same player updates the
open report. `ReportNotifier` announces new ones: `SmtpReportNotifier`
(2026-12-06, `SMTP_*` env) mails the admin id, reason, time and a link, sent in
the background so a slow mail server never delays the report; without
`SMTP_HOST` a log line.
Handled reports are deleted after 90 days, later while the player is banned.

### Admin (2026-12-03, user request)

`/admin/api/*` (`admin.dart`) behind the static page `landing/public/admin/`.
Off without `ADMIN_PASSWORD_HASH` and `ADMIN_TOTP_SECRET`.

- Login: generated 160-bit password plus a one-time code (TOTP, each usable once).
- Lock: 5 failures per address (IPv6: per /64) in 15 min, counted before the
  check; 10 wrong codes with the right password lock logins for an hour.
  Nginx limits requests on top.
- Session: random token in a `Secure`, `HttpOnly`, `SameSite=Strict` cookie,
  stored hashed in memory, 30 min idle, 8 h at most; gone after a restart.
- Other sites: every call needs the header `x-pckaiser-admin`. The page has a
  strict CSP, renders player text as plain text and must not be framed.
- Player ids never reach the page; actions name the report.

### Matchmaking rooms (2026-07-29, user-designed)

Playing online must not require knowing anybody: the server itself hosts a
small, fixed set of permanently open matches (`backend/lib/src/match_templates.dart`),
listed in the lobby's own "Offizielle Partien" section (`client/lib/widgets/room_card.dart`).

| Room | Map / realms | Seats | Fallback start | Turn | War round |
|------|--------------|-------|----------------|------|-----------|
| Blitz | klein 48×28 / 12 | 4 | 24 h after the 3rd player | 12 h | 5 min |
| Standard | mittel 64×36 / 20 | 6 | 24 h after the 4th player | 24 h | 10 min |
| Kaiserreich | gross 80×44 / 30 | 10 | 24 h after the 6th player | 24 h | 10 min |

- **Exactly one open room per template** (`ensureTemplateMatches`, run at
  server start, in the minute sweep and right after a room starts) — several
  open rooms of the same kind would split the players across half-full lobbies.
- **Starts by itself**: full ⇒ immediately (in `joinMatch`); otherwise
  `matches.auto_start_at` is armed when the `fallbackSeats`-th player joins
  and `sweepTemplates()` starts the room at that instant with the humans it
  has — the remaining realms simply stay AI. Dropping back below the
  threshold disarms it again.
- **No creator**: `settings.template` marks the room; `view`/`matchesForPlayer`
  report `creator_id`/`is_creator` as null/false while it waits, `POST /start`
  is rejected (400), and leaving only frees the seat — even an emptied room
  stays open. Once the room is *running*, its first seat takes over the host
  duty that outlives the start (kicking a permanently idle player).
- The 7-day waiting retention applies to rooms too, and must: a room stuck
  below its threshold for a week is deleted (no game state exists yet) and
  immediately replaced by a fresh one, so a template can never be blocked.
- `settings.template` is stripped from client-supplied settings in `api.dart`
  (like the seed) — only the server hosts rooms. The key is stable and
  language-neutral; the client localizes the display name.

Responses `{data, error}`; 400 validation, 403 wrong turn, 404 missing.
`error` is player-facing prose (since 2026-08-08): `ApiException` carries a
key into the de/en catalog `backend/lib/src/api_messages.dart`, formatted at
response time in the language of the request's `Accept-Language` header (the
app sends it on every call; no header → German). The engine's rule
rejections are already localized (`messageLocale`, from the submit body's
`locale`) and pass through the catalog verbatim.

### Player statistics (2026-12-05, user request)

Lifetime statistics and achievements per player, one pure tracker for both
places (`packages/game_core/lib/src/stats/`):

- `PlayerStats`: `counters` (summed), `records` (maxima), `unlocked`
  (`'<achievement>.<tier>'` → ISO date) and per-game `GameTracker`s
  (event cursor, last year, per-game counters, `finished`; at most 200, the
  oldest dropped first). `merge` sums two documents for display.
- `recordStats(stats, state, gameKey, seat, context, date)` counts the
  seat's events since the tracker's absolute cursor (`prunedEventCount +
  index`), then one snapshot per new in-game year (army, treasury,
  offices, popularity streak, …). A finished game counts nothing more, so
  reloads and copied saves never count twice. A game counts as played
  after `minYearsForPlayed` years; feat wins skip the `leicht` AI.
- `StatsSeat.human(n)` follows `Dynasty.humanPlayer` across conquered and
  inherited realms; `StatsSeat.realm(slot)` is for the simulation.
- `GameState.gameId` (additive; new games `s<seed>`, older saves a hash of
  their terrain) keys local games; the server keys `'<match id>:<gameId>'`
  because room codes are reused.
- Local: `StatsService` (`client/lib/services/stats_service.dart`,
  `stats.json` in app documents) runs after every `LocalGameSession.save`
  for "Spieler 1" (human player 0); the tutorial never saves, so never
  counts. New unlocks raise an in-game toast.
- Server: `MatchService._recordStats` runs in every `_commit` for each seat
  (per-player lock, `GameStore.playerStats` — FileStore `stats/<id>.json`),
  never failing the commit. `StatsContext` carries online/championship and
  the room template (Kaiserreich trophy).
- Client screen `AchievementsScreen` (home → "Erfolge"): achievements and
  statistics for all / this device / online; Weltmeisterschaft medals are
  derived from `/championship/results` (`you: true` lines).
- Some events carry extra payload for this: `warDeclared`
  (`attackerMen`/`defenderMen`), `assassinationSucceeded` (`office`),
  `wedding` (`aHouse`/`bHouse`/`commoner`); reinforcing emits
  `troopsRecruited`/`soeldnerHired` with `reinforce: true`.
- Thresholds: `tool/achievement_sim.dart` plays all-AI worlds and tracks
  every realm as a player (docs/HISTORY.md 2026-12-05).

### Weltmeisterschaft (2026-10-26, user-designed)

Once a year the server hosts the **PCKaiser-Weltmeisterschaft**: ONE online
match for up to 16 players that starts on a fixed date with everybody who
signed up (`backend/lib/src/championship.dart`).

- **Calendar = fixed rule, no config:** start every **1 November, 18:00
  German time** (always CET → 17:00 UTC); sign-up opens 30 days before.
  Settings: large map, 30 realms, 24 h turns, 10 min war clock, AI defaults.
- **`sweepChampionship`** (minute sweep): when the window opens it creates
  the match (`settings.championship = year`, `auto_start_at` = the start,
  NOT public — the lobby list stays templates/player games) and sends the
  sign-up announcement **once** (`championships.announced_at`). At the start
  it starts the match with everybody signed up, the remaining realms AI, and
  pushes `CHAMPIONSHIP_STARTED` to every participant; with nobody signed up
  the empty match is deleted. Joins close at the start instant.
- **Server-hosted like a room** (`isServerHosted`): no creator while waiting,
  `POST /start` rejected, leaving only frees the seat. It never has a creator,
  not even once running (`creator_id` null, `POST /kick` → 403): instead the
  timeout sweep kicks a seat itself the moment it has missed 3 turns in a row
  (`_autoKickIdle`, reason `kicked`); kicking the last human ranks the
  championship and deletes the match. The client sees `template: 'championship'`
  (views, settings) and renders it as a room — no start button, seat bar
  `n/16`, start line as a date. Waiting-retention never reaps it.
- **Ranking:** every exit is recorded on the match as it happens
  (`championship_exits`: eliminated — detected in `_commit` as a seat that
  ruled land before the commit and none after; left / kicked — in
  `_dropSeatToAi`, before the seat is removed). At game end
  `_finishChampionship` ranks the winner, then seats still ruling land, then
  the exits from last to first (same commit → more tiles held first) and
  stores the ranking in the `championships` store, which outlives the
  match's 30-day retention. If no human wins, the human who lasted longest
  is first.
- **Announcement push = FCM topic**, not per player (it must reach players
  who never played online): `championship_de` / `championship_en`. The
  client subscribes to its UI language's topic only after an explicit yes to
  a one-time in-app question (promotional push → opt-in), follows language
  changes, and unsubscribes when **Options ▸ Benachrichtigungen ▸
  Weltmeisterschaft** is switched off (`championship_topic.dart`). Deploy
  note: the announcement fires on the first sweep inside the window — deploy
  the server once the app build carrying the opt-in is live, or nobody is
  subscribed yet.
- **Old builds (< 0.3.0) never subscribe**, so they get a **one-off
  per-player notice** instead (`bin/announce_championship.dart`, run by hand,
  at most once a year via `championships.old_build_notice_at`): "update the
  app to sign up", bilingual, to every player with a push token whose last
  reported build is older or unknown and who has not muted `championship`.
  The client reports its build (`app_version`) with its notification prefs
  on every launch (`OnlineService.syncPushPrefs`); players on 0.3.0+ are
  skipped — opted in, they got the topic push; declined, they asked not to
  be told — so nobody is notified twice.
- **Client:** sign-up banner (`widgets/championship_banner.dart`) on the
  home screen and in the lobby — ONLY during sign-up; hall of fame
  (`screens/championship_screen.dart`, trophy top-left on the home screen):
  every year's full ranking, gold/silver/bronze trophies for the top three.

## Versioning & compatibility

A game's rules are chosen by `GameState.ruleset` (additive field, default `modern`; classic is frozen, see PROJECT_REQUIREMENTS.md "Rulesets"). Online the host picks it at creation (`MatchSettings.ruleset`, additive, normalized to `classic`/`modern`, default `modern`); matchmaking rooms and the Weltmeisterschaft never set it, so they are always modern.

**Every game always plays under the latest rules of its ruleset** — there is no per-game ruleset version to pin or migrate. A rule or balance change ships in a new **app version**; local saves adopt the new behavior on load, and online matches require every seat to run the same app version before they may take their turn.

- **`schemaVersion`** (`game_core/src/state/versioning.dart`) — the JSON *shape* that travels inside every `GameState`. Additive changes (new field + `fromJson` default) never bump it; incompatible reshapes bump it and add a `schemaMigrations` step. `GameState.fromJson` migrates old documents on every load path. Newer-than-supported documents throw `UnsupportedSchemaVersionException` → shown as "update the app".
- **`appVersion`** (`game_core/src/state/versioning.dart`, mirrored in each `pubspec.yaml`) — the single build version shared by client and server. The client sends it with every online turn submission; the server rejects a build that differs from its own (HTTP **426**), and the match view flags `update_required` so the client blocks the turn before it starts. `GET /version` advertises the server's `app_version`.

Online additionally: API changes stay additive within `/api/v1`.

## State Visibility (hidden information)

- `visibleStateFor(GameState, slot)` strips other realms' treasury, food stocks, troops, colony ships, guard level etc.; keeps public data (map ownership, dynasty names/titles/religion, town tiers, offices, chronicle) and the viewer's own realm. Online the server filters for a realm the seat currently rules; a seat that rules none (its home realm was inherited by another player or fell to the AI) gets `visibleStateForSpectator`, where every realm is foreign (2026-12-04).
- Hidden information is per **player**, not per realm slot: every realm of the same human player (`humanControlledSlots` — control follows the ruler, §15.4) stays unredacted, incl. its owner-events, pending decisions, assassination orders and recap baselines. Basis of the online off-turn viewer ("Reich & Karte ansehen" → `MapViewerScreen`): read-only map (polled every 10 s, offers "Zug spielen" when the turn comes) + Info menu with a realm switcher; actions are no-ops (`GameController.readOnly`), the server would 403 them anyway.
- Also redacts election bribes/votes and war snapshots/movement budgets for non-participants; rebuilds troop markers from what the viewer may see; zeroes `rngSeed`.
- Hidden events are redacted **in place** (opaque `redacted` placeholder, slot 0, no payload), never removed: recap baselines and the client's drama-popup tracking address events by absolute position (`prunedEventCount + index`), so the filtered list must keep the master log's indices (0.1.13 fix — removing them silently emptied the online recap).
- Espionage writes fuzzed `IntelReport`s into the spying realm's private state.
- Online: applied to every state response — the authoritative state never leaves the server. Local: the same filter drives each seat's view; the handoff screen blocks the predecessor's intel.

## Turn Flow (online)

1. `POST /matches/:id/turn` `{player_id, action}` or `{player_id, end_turn: true, turn_year, turn_slot}` — 403 unless awaited from this player. `turn_year`/`turn_slot` (optional, 2026-12-04) name the turn being ended: a repeated end_turn for a turn already over (double tap, retry after a lost response) gets 409 `api.turnAlreadyEnded` instead of ending the same player's next turn. Wrongly typed fields get 400, never 500.
2. Apply via `game_core.applyAction` with the match's seeded RNG.
3. Advance the simulation (AI turns, world events, upkeep, AI-resolvable decisions) until a human is awaited or the game is over — synchronously in the request (pure transforms, fast).
4. Win check → `status: finished` + `winner`; save state + action to `turns`.
5. Set `current_turn`, `turn_deadline` (if timer), push `YOUR_TURN`/`YOUR_DECISION`; return the filtered match. The deadline is armed when a turn starts and kept for every later commit of the same turn (`_samePlayerTurn`, 2026-12-04, user decision): actions and out-of-turn answers by other seats never buy the awaited player another full timer — the same rule as for a war round (`_sameWarClockTurn`).

**Timeouts**: a periodic job auto-resolves expired inputs (turn → end-turn with no actions; decision → its default), then advances as above. Players are never eliminated for idling.

**Retention** (2026-07-27): a daily sweep (`sweepStale`, also run at server start) deletes matches nobody will come back to, keyed off `updated_at`. **Finished** → deleted 30 days after the last update (a game whose humans are all dead/defeated ends as `humansDefeated` and takes this path; before the sweep, a finished match also disappears as soon as every seat left it). **Waiting** → abandoned lobbies deleted after 7 days (no game state exists yet). **Active** → only truly silent matches are reaped: after 351 days without any update every seat gets one `MATCH_EXPIRING` push (`expiry_warned_at` dedups it), and the match is deleted no earlier than 14 days after that warning and 365 days after the last activity; any activity clears the pending warning. Matches WITH a turn timer never reach this age — the timeout sweep advances them at every deadline — so in practice this covers timer-less matches whose remaining humans all went silent.

Local mode runs the same loop on-device (`advanceUntilHuman`); auto-save after every completed turn.

### Human-vs-human wars: sequential round input on a short war clock (decided 2026-06-10, implemented 2026-06-12)

A war is up to 20 rounds × 2 sides of awaited inputs; `activeWar` is global and pauses the turn loop, so the match-level timer would freeze everyone for days.

**Mechanism:** wars stay sequential/global (original semantics, replayable). `ActiveWar.actingSlot` names the side whose interactive input is awaited — attacker first each round, as in the original. In a human-vs-human war the attacker's "Runde beenden" only **hands the round over** to the defender (`handWarRoundOver`); the defender's round end advances the round for real. `warActingSlot(state)` resolves the awaited side everywhere (engine gate on war actions, `GameController.currentSlot`, the server's awaited player); the engine entry point for awaited round input is `endWarRoundFor(state, slot, …)`.
- **Local hot-seat:** every acting-side change raises the regular handoff blocker (`GameController._maybeRequestSeatHandoff`) — the device passes between the combatants each half-round and returns to the paused turn's player when the war ends.
- **Online:** a human-vs-**human** war round runs on the short **war clock** (`settings.war_round_timeout`, default 10 min, host-configurable) — both combatants are expected live (worst case ≈ 20 × 2 × clock ≈ 7 h; live players finish in minutes). A human fighting an **AI** instead gets the full **turn timer** ("time like a normal turn"): an AI can drag a player into a war out of band (during another seat's end-of-turn AI advance), so the attacked player must be able to fight it interactively in the war panel at their leisure — not have it swept out from under them in 10 min. `_warIsHumanVsHuman` in the match service picks the clock. Expired war input falls back to the AI war logic for that side/round, which moves an idle human's units by each unit's **stance** (`TroopStance`: *hold position* — defend the base, advance only once the enemy army is gone; *attack* marches on the enemy capital). `startWar` issues the **starting orders**: the aggressor's units go in on *attack*, the defender's on *hold position* (fix 2026-08-08 — `Troop.stance` defaults to *hold position*, so an attacker who delegated the war without touching a unit had its whole army stand at home for all 20 rounds and the war ended in a guaranteed draw). Both sides re-order every unit individually during the preparation window. An idle attacker thereby hands over; an idle settlement winner auto-settles; the attacked human gets a `WAR_STARTED` push (whoever declared it does not). (AI sides also always keep one **home guard** on their base so a base is never left wholly undefended.)

**Preparation window + delegation (0.1.13, user-designed):** a human-vs-human war starts in `WarPhase.preparation`: BOTH combatants get a `warPlan` pending decision (created in `startWar`) — command their side live, or hand THIS one war to the stance autopilot (`ActiveWar.autoSlots`; `warSideIsHuman` treats delegated sides like AI sides everywhere — never awaited, AI peace test, auto settlement). Troop stances are NOT part of the answer (the bulk choice was removed 2026-07-13): throughout the preparation window each combatant sets every unit's stance individually over the visible map (`SetTroopStance` — war panel for the attacker/hot-seat, the read-only off-turn map viewer for the online defender; the match service accepts `SetTroopStance` OUT OF TURN while a war involving that realm is in preparation, mirroring the out-of-turn decision path). `resolveWarPreparation` (ai_turn.dart) applies the start rules after each answer and at the deadline: both delegated → the whole war fast-forwards like an AI-vs-AI war; exactly one live side → online it waits for the deadline like a both-live duel (since 2026-10-04: the live side's own earliest offered time, else the fallback — the old "begin as soon as both answered" let the live player miss a war they had picked times for), without a turn timer it begins at once unless that side offered a time; both live → online waits for the preparation deadline (see the duel scheduling below; without an agreed slot the FULL turn timer, armed in `_commit` even with nobody awaited; `_sweepMatch` forces the start) so the duel begins at a fair, predictable time — hot-seat starts immediately (both players are present). Unanswered sides default to the autopilot, so an absent player is protected, never steamrolled. `beginWarRounds` rolls the first round's movement when the preparation ends.

**Mobilization (2026-12-03, user request, modern only):** the preparation window accepts the `isMobilization` actions from BOTH combatants out of turn (next to `SetTroopStance`); the rounds lock them again. `startWar` runs `runTurnUpkeep` (`turn/turn_upkeep.dart`) early for a defender behind `currentPlayer` and stamps `Realm.earlyUpkeepYear`, so `_beginTurn` skips it that year. Recruits raised here get no quarters (`_quarter`), so `Realm.quarteredMen` (armySize without gifted men, `Troop.ownQuarters`) may exceed the town garrisons until `breakUpFieldCamp` in `_returnTroops`. Open troop gifts of either side stay a decision until `beginWarRounds` settles them. `beginWarRounds` re-takes the unit snapshots. "Decide later" on the `warPlan` prompt leaves the decision pending, because answering can start the war.

**Duel scheduling (2026-07-08, user-designed; refined 2026-07-24):** a LIVE `warPlan` answer may additionally propose duel start times (`'slots'`: epoch ms UTC on full hours, so both players' proposals land on identical instants). The client offers "sofort" — the top of the answering side's CURRENT hour — plus the following full hours over the turn-timer window (capped at 24 entries; matches without a timer offer 24 h), rendered in local time. A proposal before the current hour is rejected with 400 `api.warStartPast` (`_sanitizeWarPlanTimes`, 2026-12-04, user decision: no start in the past; 5 min allowance for a lagging device clock), for the `warPlan` answer and `WarPrepPlan` alike. Because "sofort" is pinned to the current hour, two sides only agree on it when both answer within the same clock hour — a late answer can no longer start the duel at an arbitrary future instant. Once every side has answered and both play live, the engine stores the earliest common proposal in `war.scheduledStartMs` (`apply_action` warPlan case): a real instant → `_commit` arms `turn_deadline` at exactly that instant (a "sofort" agreement is a current-hour instant already in the past, so `_sweepMatch` fires the start at once; an agreed instant may lie LATER than the full-turn fallback — both sides chose it — and also works without a turn timer); no overlap → null, the full-turn fallback governs. When both answers are in, the WAITING side gets a `WAR_START_FIXED` push (agreed or fallback; worded per role — the attacker, who chose first, is told the defender has now chosen), while the side whose own submission fixed the appointment sees it in the in-app confirmation instead of getting a push for what it just did (`_commit`'s `actorSlot`, 2026-08-24 — on the sweep path, where nobody submitted anything, both sides are told). An AGREED start additionally gets one `WAR_START_SOON` reminder ~15 min ahead (`_sendWarStartReminders` in the sweep, deduped via `match.warReminderFor`); a "sofort" agreement never gets one — its start already lies in the past. Both the confirmation and the preparation panel's status line also name the side that will OPEN the war (`warFirstActingSlot`, 2026-08-24: what `beginWarRounds` will pick — the attacker unless they delegated), so a player who booked a slot knows whether the first move is theirs.

**Revisable plan (2026-08-09, user request).** Nothing about the plan is final until the duel begins: the `WarPrepPlan` action (payload identical to the `warPlan` answer — `auto`, `slots`) may be re-submitted as often as the player likes for as long as `WarPhase.preparation` runs, by EITHER combatant and OUT OF TURN (match service, next to the `SetTroopStance` allowance; the client also permits it through the read-only map viewer, `_prepStanceAllowed`). It covers the three things a player could previously only answer once and then had to live with:
1. **command mode** — switch between commanding live and the stance autopilot (also *back* to live: someone who delegated in a hurry, or was defaulted to the autopilot, may still take the field),
2. **times** — replace the proposed instants (empty list withdraws them), so two sides who found no common hour can widen their offers instead of waiting out the fallback deadline,
3. **transparency** — `war.planAnsweredSlots` (who has already chosen) and both sides' `planSlots` live in the shared war state and survive `visibleStateFor` for the two COMBATANTS (bystanders get both cleared; `scheduledStartMs`, the resulting start, is public since 2026-12-03), so the time picker can flag the hours that suit the opponent and the panel can say "X hat noch nicht gewählt" / "noch kein gemeinsamer Termin".

`setWarPrepPlan` + `recomputeWarStart` (rules/war.dart) are the ONE place both the `warPlan` answer and `WarPrepPlan` record a plan, so a revision re-derives `scheduledStartMs` exactly like a first answer. With exactly one live side the start is that side's own offer (`recomputeWarStart`, 2026-10-04): an instant already set (e.g. agreed before the opponent delegated) is kept while the live side still offers it, else its earliest offer, else null → fallback. Online, `resolveWarPreparation` never starts the war in the request as long as one side plays live, so toggling Live↔Auto can never pull the start forward to "now". Instead the sole live side may start it itself (`StartWarNow`, accepted out of turn; `canStartWarNow`: preparation, both plans in, actor live, opponent delegated). Server side, a start moved by a commit whose ACTOR is now delegated is floored at `MatchService.warStartNotice` (30 min) from now — the live side's own offer may be a "sofort" from hours ago — and an UNCHANGED start keeps its armed deadline (re-deriving it would re-apply grace/floor from "now" on every unrelated commit). `WAR_START_FIXED` is also re-sent when a side's delegation flips (`opponentDelegated` wording: "your time applies, you may start at once"). The client reads the armed deadline (`GameSession.turnDeadline`, from the view's `turn_deadline`) as the true start for the preparation banner, offers "Krieg jetzt beginnen" to the sole live side, and asks before a hand-over to the computer when the live opponent's time (`soleLiveWarStart`) would then govern. Server side, `_commit` re-arms `turn_deadline` to the new appointment, falls back to `match.war_prep_fallback_deadline` (the window's FIXED declaration deadline, stored precisely so a withdrawn agreement cannot buy another full turn timer) and re-sends `WAR_START_FIXED` whenever the agreed instant actually changes — to the opponent, not to the reviser.

**No-show rule:** any interactive input during the ROUNDS phase marks the side in `war.actedSlots` (match service); a duelist whose round clock expires while they NEVER acted in this war is handed to the stance autopilot for the rest of the war (`_sweepMatch`) — applied after the round's classic fallback so the handover semantics stay intact, and only in a duel between two HUMAN seats (`_warIsHumanDuel`). That gate used to be `_warIsHumanVsHuman`, which turns false the moment ONE side is delegated: the SECOND absentee was then never handed over and kept the full turn clock for every remaining round, so a duel neither player attended blocked the match for ~20 days (fix 2026-08-08).

**Double clock for the opening move (2026-08-24, user request).** A side that has not yet acted in this war (`war.actedSlots`) gets **twice** `settings.war_round_timeout` for that one round; every later round runs on the normal clock. It is exactly the round the no-show rule keys on, and the one players kept missing: the duel starts at an appointment made hours earlier, not off the player's own last move, so the reaction window has to cover "notice that the war has begun" rather than "make your next move". The grace is granted at most once per side, so a live duel keeps its pace (`_commit`'s war-round branch). **The war clock is a deadline per side's round (fix 2026-12-04):** `_commit` sets it only when the round, the awaited side or the clock kind (delegation/takeover) changes, or when the war begins; moves inside the round keep it (`_sameWarClockTurn`). Before, every move restarted the clock and the double clock ended with the side's first action.

**Reclaiming a delegated side mid-war (2026-08-24, user request).** `ResumeWarCommand` reverses exactly the no-show handover, at any point, for the side that submits it — the one direction `WarPrepPlan` deliberately does not cover once the rounds are running. Accepted OUT OF TURN like `WarPrepPlan`/`SetTroopStance` (`war.autoSlots.contains(slot)` is enough proof this side is never the awaited player); it simply removes the slot from `war.autoSlots`, so `warSideIsHuman`/`warActingSlot` pick it up again from the very next check — including the round already under way, since `war.actingSlot` itself was never touched by the delegation. The client surfaces it in the off-turn map viewer's `WarPanel` (which now also mounts during the ROUNDS phase, not only preparation) as a "Kontrolle übernehmen" button whenever the seat's own side sits in `autoSlots`.

**Unattended wars must never stand (2026-08-08).** A war whose every side sits on the autopilot awaits nobody, so no clock belongs to it — left standing it freezes the whole match for good (a running war blocks every normal turn). `warIsUnattended`/`fastForwardUnattendedWar` (game_core) resolve it on the spot; the match service runs the guard in `_resumeAfterWarIfOver`, `_commit` refuses to leave an active war without a deadline (1-minute retry), the timeout sweep isolates per-match failures so one bad match cannot stop every other match's clock, and `_sweepFrozenMatches` revives matches that already entered that state on an older build.

Rejected: parallel war track (shared-state mutation breaks replay), WEGO plans (kills tactics), plain blocking (unbounded freeze), war input as pending decisions (the awaited-player mechanism already models it with less machinery).

**Watching the opponent (2026-12-03, user request).** The play screen stays open while an own war is in its rounds or settlement (`GameController.watchingWar`: read-only, view keyed to the own side) and unlocks on the own turn; in every other case it hands back to the match screen.
- **Troopless human side (2026-12-04, local only):** `endWarRoundFor(..., askTroopless: true)` (passed by `LocalGameSession`; the server keeps the default false) waits once for a human side without troops so it can offer peace; `ActiveWar.trooplessPeace` keeps that wish for the rounds skipped afterwards. Events `peaceDeclined` (AI refused a peace wish) and `bribeReceived` (an AI finalist bribed a human elector) are owner/participant-visible.
- **Display-only war fields (2026-12-04):** `ActiveWar.noShowSlots` (set by the server's no-show path and `resolveWarPreparation(force: true)`, so the autopilot text tells a handover from a missed start) and `ActiveWar.peaceWishedLastRound` (kept in `endWarRound` before the wishes reset, so the attacker sees the defender's wish). Recap bookkeeping: `GameState.recapHeld`/`turnStartEvent` with the shared helpers in `game_core/src/state/recap.dart` (server and client) keep what others did during a turn or beside a war round open for the next recap. Client memories in `settings.json`: `DramaMemory` (popups shown per match+seat), `TurnReportMemory` (yearly report shown once per match+seat+year), `MapZoomMemory`. The match view adds `seat_cap`.
- **Step log:** `applyWarMove` / `applyWarNavalTransport` append a `WarStep` to `ActiveWar.steps` (current and previous round, `stepSeq` ascending). Display data only, no rule reads it. `visibleStateFor` clears it for everyone but the two combatants.
- **Long poll:** every `_saveMatch` raises `MatchRecord.revision` and wakes the waiters of `viewWhenChanged`, which never holds the match lock. `OnlineGameSession.waitForChange` (`LiveGameSession`) loops on it while the war runs and the app is in the foreground. Responses are gzipped (`gzip_middleware.dart`).
- **Replay:** `WarReplay` plays new steps on the map: 0.25 s per tile for a person (at most 8 s), 0.08 s for the computer (at most 2.5 s, local games too). A tap on the own turn skips it. After a pause, or with animations switched off in the system, only the last path is marked.

**Seat vs. active player (local client):** while a war pauses another realm's turn (an AI attacker's, or the human attacker's while the defender responds), the engine's `currentPlayer` stays that realm; `GameController.currentSlot` is the *seat* (the acting human war side). Map filter, status row, recap, decisions all key off the seat; regular menus are locked while `warPauseActive`.

## RNG & Determinism

`game_core` never uses a global RNG; the seed lives in the state (save file / match row), making saves replayable and outcomes server-verifiable. Clients never roll dice online.

## FCM

HTTP v1 API via a Dart client (service-account creds from env). Send after state save in the turn handler; on failure log and continue (never fail the turn request). Token updated on launch via `PATCH /players/:id`. Texts are de/en (`push_messages.dart`): registering or patching a player stores the request's `Accept-Language` as `locale` (null = German).

Client (`client/lib/services/push_service.dart`, firebase_messaging): permission is requested via the system dialog when the player uses online play (home screen with a configured profile, or right after online setup); the token is uploaded then and on every rotation. Tapping a notification (`data.match_id`) opens the match screen. Push is optional end to end — without the platform Firebase config `PushService.init()` yields nothing and the game runs unchanged (desktop dev builds included); setup steps in README "Push notifications".

**Per-player notification settings (2026-08-24, user request).** Every notification kind is a `PushKind` string (`backend/lib/src/models.dart`, mirrored by `client/lib/services/push_kinds.dart` — the wire contract). `PushKind.optional` — `war_started`, `war_start_fixed`, `war_start_soon`, and since 2026-10-26 `championship` (a topic broadcast, see "Weltmeisterschaft") — is switchable under **Options ▸ Benachrichtigungen**, all on by default; everything else (`your_turn`, `your_decision`, `match_expiring`, `championship_started`) is essential and can never be muted, so nobody loses a turn or a match to a setting. The choice is stored as an **opt-OUT list** (a kind added by a later build therefore starts out on, exactly as on a fresh install): locally in `SettingsService.pushOptOut` for the screen, and authoritatively on the player record (`players.push_opt_out`), uploaded by `OnlineService.syncPushPrefs` on every change and again on launch with the token. The sending side reads it in ONE place — `MatchService._pushTarget(playerId, kind)` returns null for a muted kind, so no call site can bypass it — and `updatePlayer` drops anything outside `PushKind.optional` off the wire. A rename (`registerPlayer` upsert) carries the set over, like the token.

## Project Structure

```
/packages/game_core   # shared pure Dart rules engine (above)
/backend              # Dart shelf server (V2): lib/src/{api,match_service,store,models,push_service}.dart, bin/server.dart, Dockerfile
/client               # Flutter: services/ (incl. api_client + online_service), game/ (Flame), screens/ (incl. online lobby), widgets/, tutorial/
```

### V2 implementation status

The server is implemented (`backend/`): players/matches/join/start/turn/
list endpoints, per-requester `visibleStateFor` filtering, the full turn
flow (apply → AI advance → win check → deadline → push), submission
responses carry the action's events (visibility-filtered) for the
client's result popups, the recap baseline moves server-side at end_turn,
the timeout sweep auto-resolves expired input (incl. the war clock), FCM
HTTP-v1 push behind `FIREBASE_SERVICE_ACCOUNT` (logged stub without it),
and a single-node JSON **file store** behind the `GameStore` interface
(PostgreSQL slots in behind the same interface). Matches live under
5-letter room codes; the creator starts the game once everyone joined
(legacy fixed-size matches still auto-start when full). Deployment:
`backend/Dockerfile` + `backend/deploy/` (compose + Nginx example).

The client plays online matches end to end: the `GameSession` interface
(`services/game_session.dart`) splits local and online play —
`LocalGameSession` applies actions through the engine, the
`OnlineGameSession` round-trips every action to `/matches/:id/turn` and
rethrows server rejections as the engine's `ActionException`s, so the
entire game UI (menus, war panel, decisions) runs unchanged on top; the
`GameController` action path is async for both. The server URL is baked
in at build time via `--dart-define=PCKAISER_SERVER_URL` (manual entry is
the dev fallback). Lobby: device identity, create/join (by room code,
auto-uppercased)/list; the waiting room shows the room code and the
creator's "Spiel starten" button; the match screen polls while waiting,
prompts out-of-turn decisions, and opens the regular game screen on your
turn (undo hidden — the server is authoritative). Human-vs-human wars
work online and locally (the war clock / hot-seat handoff above) — V2 is
feature-complete; remaining: device testing.

## Backend env & infra (V2)

`DATABASE_URL`, `FIREBASE_SERVICE_ACCOUNT` (base64 JSON), `PORT=3000`.
Docker Compose (server + Postgres), Nginx reverse proxy + Let's Encrypt, daily `pg_dump` cron.

## Out of Scope (V1 of online)

Auth/JWT, skill-based matchmaking/ranking, leaderboard, spectator mode for non-combatants, WebSockets (client polls; long poll during an own war).
