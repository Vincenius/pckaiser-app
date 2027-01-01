# Decision & Fix History

Dated log of decisions, review rounds and fixes — kept for lookups.
Older entries refer to a per-game "ruleset version" (v1–v7); that concept
was removed on 2026-06-23 (see that day's entry) — every game now always
plays the latest rules. The deviations table lives in
`PROJECT_REQUIREMENTS.md`; entries here only summarize.

## 2027-01-01 — Landfrieden and Reichsacht (user request)

- `rules/landfrieden.dart`, state `landfrieden`, `landfriedenAllowedFrom`,
  `depositionUnlocked`, `Realm.lastAttackYear`; action
  `ProclaimLandfrieden`, decision `outlaw`; events `landfriedenProclaimed`,
  `landfriedenEnded`, `landfriedenBroken`, `outlawed`, `breachPardoned`
  (all public). Additive, modern only.
- Limits on the Kaiser's self-interest: fixed 3 years, no recall, 3 years'
  pause tied to the office, blocked after an own war this or last year, −2
  popularity per year, he is bound too and his own breach opens the
  deposition at once, he pays the normal price against outlaws.
- Simulated with computers and scripts only (36 all-AI games per variant to
  1150, without → with): wars 17.0 → 19.8, conquests 282 → 322, living
  realms at the end 17.6 → 15.6, depositions 0.1 → 0.1. 1.9 bans per game,
  about three in four followed by an attack.
- A scripted realm that attacks whenever it can (72 games to 1090) declared
  0.15 wars per year inside a Landfrieden and 0.37 outside, and grew 6.8
  instead of 9.6 tiles per year. Its final size did not change measurably
  (3.3 ± 0.3 vs 3.5 ± 0.3 times the average): the peace held in only about a
  quarter of the years. A warlike Kaiser was deposed as often as before
  (1.6 → 1.7).
- Computers never attacked outlaws at first: nearly all keep one unit and
  are weaker. They now hire Söldner ("Reichsheer") until twice as strong, for
  at most half the treasury. A pause of 5 years was tried too and made bans
  rarer (1.2 per game), so it stayed at 3.

## 2027-01-01 — The Kaiser's favourites, tribute 15 % (user request)

- `SetFavourites` (realm slot → percent, steps of 5, sum ≤ 100), state
  `favourites`, events `favouritesSet` (public) and `favouritePaid` (owner).
  Additive, modern only. Shares are split off as each tribute payment comes
  in (`reserveFavouriteShares`), so the Kaiser cannot empty the pot first,
  and paid at the year change (`advanceFavourites`).
- For computers the payments of 5 years count as the Kaiser's gift in a
  deposition vote. A first design (Taler plus popularity from the pot) was
  dropped: it bound no human, and popularity for money would undo war
  weariness.
- `tributeTaxPercent` 10 → 15. 30 all-AI games to 1150 per setting, first
  years: pot taken per Kaiser turn 5,300 T at 10 % without favourites,
  3,700 T at 10 % and 5,800 T at 15 % with two favourites at 15 %. The
  Kaiser's rank by land, wars and conquests stay within the noise.

## 2027-01-01 — Deposing the Kaiser, negotiation year (player request)

- New `DepositionVote` state, `DemandDeposition` action, decisions
  `depositionDefense` and `depositionVote`; events `depositionDemanded`,
  `depositionFailed`, `kaiserDeposed`. All additive, modern only.
- The popularity line is 50: in six 150-year all-AI games no AI Kaiser ever
  fell below 40, so the computer's own demands aim at human Kaisers.
- `runOfficePhase` (modern) finishes a running election before it starts a
  new one, so the Sultan's election does not wait an extra year.
- Bookkeeping, both rulesets: `ChronicleRecord.endYear` closes a reign that
  ended without a death; the chronicle used to show it as open.

## 2027-01-01 — Player feedback: lost victory, top bar, small displays

- Bug: after conquering the last rival the player sat on the fallen realm and
  the year stood still. Every "is it over" check read only the LAST event, and
  events may follow `gameWon`: the rival's paused turn is completed after the
  war, or a coercion decision is answered. `gameEndOf` (`rules/victory.dart`)
  scans the log and is the one check for client, engine and server.
  `completeTurn`/`advanceUntilHuman` do nothing after the end. Stuck saves show
  the victory on load. A won game asks no more decisions.
- Top bar: edge to edge and opaque. The camera used to stop at the map's edge,
  so the top rows stayed behind the bar. `MapGame.topInset` (reported by
  `HeightReporter`) lets it scroll until row 0 lies below. The game widget
  keeps its size: shrinking it would move the map whenever the bar's height
  changes (warn line, second row).
- Reinforce sheet: strength before/after, and the quality when it drops
  (`reinforcedQuality`, shared with the engine). Tile sheet: quarters of own
  towns. "Mein Reich": grain and cattle apart.
- Setup: the last started local game prefills the form, all players included
  (`lastLocalSetup` in `settings.json`). The save name stays automatic, the
  tutorial's end keeps its own values.

## 2026-12-27 — Flutter 3.50.4, emoji_picker_flutter 5

- Reason: `emoji_picker_flutter` 4 triggered the Kotlin Gradle Plugin
  warning. Version 5 fixes that and needs Flutter 3.47 or later.
- Android: AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20 (Flutter 3.50 rejects the
  old AGP and Gradle). `newDsl` and `builtInKotlin` stay `false`, the
  Flutter default.
- iOS: deployment target 13 → 15, set by Flutter. Xcode 27 refuses 13.
- All `flutter/material.dart` imports replaced by `material_ui`: the old
  library is deprecated, and the emoji picker already uses the new one, so
  it found neither theme nor localizations.
- Dialogs and sheets keep the 54 % dimming (`pk_theme.dart`); `material_ui`
  defaults to 32 %.
- The picker defaults to English emoji names now, so the German and English
  sets are passed explicitly.

## 2026-12-27 — Branch review 1.0.1: fixes

- After a famine a town can hold more men than beds until the year ends. A
  troop gift sent in that window took a bed per man and left the town with
  negative quarters; the next normalization then cut men from other units.
  `giveAwayQuarters` caps the beds on their own.
- "Field camp broken up" is no longer reported to a realm that fell in the
  same war, and the year's recap does not repeat it after the war report
  (`warReportEventTypes`).

## 2026-12-27 — Emoji reactions in the chat (user request)

- Long press on a message: 11 quick emojis (👑 ⚔️ 🤝 🗡️ 💰 👍 😂 😱 😡 💀 🍻), "+" for
  all of them with search. In private conversations the long press used to open
  the report dialog directly; "Melden" is now an entry in the same menu.
- One reaction per player and message; no unread mark, no push. Rules in
  ARCHITECTURE.md "Messages". New dependency `emoji_picker_flutter`.

## 2026-12-27 — Troop gifts bring their quarters, field camp (user request, modern only)

- Several players lost gifted men to missing quarters; in one online war a
  gift also filled the last 56 beds, so the defender could levy nobody.
- Gift: accept, decline or later. Every man arrives, needs no quarters at the
  recipient (`Troop.ownQuarters`) and does not count toward the levy limit.
  Open gifts settle at the recipient's turn end, at the first war round, or on
  a war against the computer at once. Declined troops go back complete.
- `Realm.quarteredMen` replaces armySize wherever beds are counted. Losses in
  battle and famine take a unit's gifted men first; a town that loses beds
  never costs gifted men.
- A first version sent men without a bed back and reserved the sender's
  quarters. The user decided against it. Known and accepted: allies can send
  armies of any size.
- The sender's towns lose the gifted quarters (`giveAwayQuarters`). Freed beds
  would let two allies pass troops back and forth to outgrow their quarters.
  A declined gift brings them back.
- Field camp: while mobilizing only levy and treasury limit recruits, for both
  sides. They hold no beds, so levy and gift do not depend on their order.
- Rejected: permanent overcrowding for higher pay, half the levy limit in the
  camp.

## 2026-12-23 — Winter claim is the lead; stuck AI turn (user request)

- Player feedback: a 2,750 : 1,750 winter win paid the full 2,750. Modern
  now claims the difference (`resolveWarEnd`). A captured seat keeps the full
  score. Losers worth < `smallRealmValue` fall whole only with their seat;
  on points the lead has to cover the tiles, else a 250-point lead would
  still swallow them.
- Open ideas, not done: show the score during the war, battle points by
  strength destroyed, troop gifts cut by missing quarters.
- Fix (both rulesets): the AI turn repairs its seat first. A save from before
  the seat repairs had a realm whose seat lay on foreign land; the home guard
  march threw on every sweep and the online match hung.

## 2026-12-06 — Review follow-ups (user decisions)

- **Leaving closes the game in the statistics** (yes): `recordStats(left:)`,
  called by `_dropSeatToAi` before the AI takes the realms. Lost, finished;
  "played" only after `minYearsForPlayed` years, so join-and-leave cannot
  farm "Veteran".
- **Idle turns per player and year** (yes): `MatchPlayer.lastIdleYear`
  (additive JSON `last_idle_year`). A player with several realms missed
  several turns a year and hit the 3-turn kick (and the championship
  auto-kick) after about one year. Applies to the creator's kick too.
- **Classic constants split** (yes): `classicUprisingPopularity`,
  `classicBankruptcyThresholds`/`classicBankruptcyLimit`,
  `classicMarriageAcceptOneIn`, `classicVillageFoundingPopulation(Roll)`,
  `classicMarkt/StadtPopulation` in `classic_rules.dart`, pinned in
  `classic_ruleset_test.dart`. Shared code reads them via
  `bankruptcyLimitFor`, `marriageAcceptOneInFor`, `rollVillagePopulation`.
  Values unchanged, same RNG draws.
- **Foreign houses hide pending proposals** (yes): the Dynastie overview's
  "heiratsfähig" chip ignores `awaitingMarriageConsent` on foreign houses.
- **Troops on the own Hafen** (no): players may still station/move onto it.
- **Client newer than server** (user: no preference): README release flow
  now says to deploy the server as soon as the store release is live.

## 2026-12-06 — Full-branch bug review (v1.0.0 vs main)

Review of the whole codebase, branch changes first. Fixed (each with a
regression test unless noted):
- **Hidden info:** views carried the secret setup seed in `gameId`
  (`newGame` derives it from the seed) — `_filterFor` now ships
  `legacyGameId(map)`. `warDeclared` showed `attackerMen`/`defenderMen` to
  everyone; each number now only reaches its own side.
- **AI:** peacetime repositioning picked the own Hafen (water) as a
  frontier tile, parking ~1 % of units at sea — land tiles only.
- **Stats:** a conversion to Islam (reset to Scheich, class 9) counted as
  "never left the first title" for "Der letzte Ritter" — `maxTitle` is now
  on the Christian scale. Tribute PAID was counted as `goldEarned` (wiki
  achievements page updated). Thresholds unchanged (tribute is ~10 % of tax).
- **Backend:** `FileStore` refused player ids with `_` (which
  `registerPlayer` accepts), so their stats were never saved. A refused
  default answer in the timeout sweep no longer stalls the match (no test).
  Admin `reset_name` on a deleted player: no 500 (no test).
- **Client:** an offline settlement finish lost the picked loot tiles;
  an outdated host's start/kick response dropped `update_required`;
  `markShown` rewrote settings.json on every poll; achievement toasts at
  turn end were wiped by the handoff clear (now held, no test); "Königssitz
  verlegen" was enabled with no second seat and mid-war; "Truppe verlegen"
  was enabled during war rounds; the war panel judged an autopiloted enemy's
  peace wish as human; the field batch sheet assumed a 100 T minimum; the
  warn line counted down a bankruptcy the first decade cannot have;
  `stats.json` writes are serialized (no test).

## 2026-12-06 — Named family news, "Mitspieler" section (user report)

"Bei den Meldungen sollen auch die Namen von Kindern und Städten angezeigt
werden, nicht nur '1 Hochzeit, 1 Geburt'": the turn report and recap card
bundled computer houses' weddings and births into one count line (the
online waiting overview lists events one by one, so one tester saw names,
the other only counts). `RecapSections` now carries them as `family` events,
one muted line each under "Hochzeiten und Geburten" at the end of "Aus
aller Welt". New section `players` ("Mitspieler" / "Other players"): news
of the other human seats, between "Dein Reich" and "Aus aller Welt"; empty
in single-player games. Feed lines: a wedding names the spouse's realm or
"(bürgerlich)" (engine payload gains additive `bCommoner`; older events fall
back to the person in state), a birth says son/daughter and both parents,
town promotions/abandonment name the realm.

## 2026-12-06 — Text fields on parchment (user report)

"Die Namen von neuen Kindern sind schwer zu lesen": `pkParchmentTheme` had
no `inputDecorationTheme`, so the child-name field in the turn report kept
the wood fill (`eicheHell`) under ink text. Parchment fields are now unfilled
with an ink outline, ink cursor/selection and `tinteMatt` label/counter.
Applies to every text field on parchment (report, decision dialogs). Audit
of all 16 client inputs: only the child-name card sits on parchment, the
rest are on wood and readable. `test/input_contrast_test.dart` pins text,
label, hint, counter and cursor contrast for both themes (it measured
1.08 : 1 for the typed text before the fix).

## 2026-12-06 — War marches ship by arrival round, any landing coast (user report, modern)

"Im Krieg laufen Truppen nie über Häfen": `marchWarUnit` only shipped
straight onto the clicked tile (`warSeaEmbark` floods the water touching the
target), so an inland target, the AI's enemy capital included, was always
walked to; a coastal one also needed the road to be `warSeaRouteAdvantage`
(5) steps longer and out of the round's reach. Modern now plans with
`warSeaRoute` (movement.dart): every usable port (shortest walk to it)
paired with every reachable beach, priced as walk + voyage + onward walk on
a `WarClock` (round, Züge left; later rounds at `expectedWarMoves` =
popularity part + 2 + cavalry bonus). It ships when that arrives sooner
than the road; ties walk.

Follow-up the same day (user request: "der Marsch soll auch nach der
Landung weiterlaufen"): a modern war voyage no longer spends the whole
round. `applyWarNavalTransport` charges `warVoyageCost` = 1 to board + 1 per
further water tile + 1 to land (the manual-steering price); with fewer Züge
it still lands and leaves 0. `marchWarUnit` continues overland from the
beach with the rest (`allowSea: false`, no second voyage). Classic keeps
the whole-round voyage and the old routing (`warSeaEmbark` +
`warSeaRouteAdvantage`). Tests: `war_sea_route_2026_12_06_test.dart`.

## 2026-12-06 — Online match: war card flush with the other cards (user report)

`WarStatusCard` ("Krieg in Vorbereitung" / rounds) used a bare `Card` (4 px
margin all round, radius 8), so it sat indented between the status card and
the messages row. It now uses the `LobbyStatusCard` war frame: no side margin,
12 px below, radius 12, zinnober border, shield icon; both realms show their
arms (`state` passed in so they match the map).

## 2026-12-06 — Handel: market first, price highlighted (user request)

The Handel sheet lists the Markt group (sell grain/cattle, ships) above
Einnahmen (taxes). The sell rows render the price per unit bold in brass;
`uxm.surplusPrice` was split into `uxm.surplus` + `uxm.unitPrice`.

## 2026-12-06 — Wiki linked from the main menu only (user request)

The in-game "?" buttons (menus, amount sheets, warn line, turn and war
reports, war bar, campaign sheet, tile sheet) and the "All changes in the
wiki" button in the What's-new modal are gone, with `WikiTopic`/`WikiTopics`,
`WikiButton` and `test/wiki_topics_test.dart`. The only link left is the
About screen's "Wiki — alle Regeln" (main menu → Über). This supersedes the
A9/C2 entry below; the 1.0.0 changelog row about the "?" was dropped
(unreleased).

## 2026-12-06 — Births by the mother's age, twins (user request)

Modern only. The flat 33 % birth chance per couple and year became a table by
the mother's age (`birthChanceAgeLimits`/`birthChancePercents`: 40/50/48/45/40/28/12 %
for ≤19 … ≤49, none from 50), plus twins per birth (`twinChancePercents`:
1/1/2/2/3/3/3 %, rising with age like real non-identical twins). AI houses
announce twins in one `birth` event (`twin` = second name); human twins get two
linked `childName` cards (`twinId`) and one announcement after the second name.
Stats count a twin event as two births.

Calibrated with `tool/birth_sim.dart` (180 all-AI worlds, 1000–1200): births
927 → 1070, mother's age at birth 32.5 → 27.7, ~19 twin pairs per world (1 in
57 births), extinct houses 24.7 → 29.0, ruler-years without heir 16.2 → 16.9 %.
Ending births at 50 alone already costs +3.4 extinct houses (old couples were
saving houses); steeper curves after 35 cost about 4 more, so the drop is
gentle. Player family (`family … heir`: ruler and heir wed a commoner from age
A, 10 000 runs, 100 years, realm lost): A=18 1.9 → 1.3 %, 25 12.8 → 10.7 %,
30 30.3 → 35.0 %, 35 47.1 → 65.9 %, 40 61.1 → 86.3 %. Early marriage is now
safer than before, late marriage much riskier, as intended. The commoner
spouse's age stays ±9 around the person (§14.1 gap), so an old widower can no
longer save his line by marrying again.

## 2026-12-05 — Achievements and player statistics (user request)

Lifetime statistics and 38 achievements per player (design in
ARCHITECTURE.md "Player statistics", player view in the wiki page
"Erfolge und Statistik"). User decisions taken from the proposal: local
games count for "Spieler 1" only, online on the server; a game counts as
played after 10 years and never twice; feat wins skip the Leicht AI;
Weltmeisterschaft medals come from the hall of fame (retroactive).

Engine side effects (bookkeeping, both rulesets): `GameState.gameId`
(additive), extra payload on `warDeclared`, `assassinationSucceeded` and
`wedding`; reinforcing now emits `troopsRecruited`/`soeldnerHired`
(`reinforce: true`) so it shows in the event feed and counts as raised men.
The action toast "Söldner angeworben" stays limited to `HireSoeldner`.

Thresholds were calibrated with the new `tool/achievement_sim.dart`
(all-AI worlds, every realm tracked as a player, 100 years, Groß):

| per realm and game | Mittel p50 / p90 | Schwer survivors p50 / p90 |
|---|---|---|
| men raised | 1,128 / 3,074 | 18,178 / 29,474 |
| largest army | 637 / 1,579 | 3,870 / 7,668 |
| Taler taken in | 374k / 810k | 1.99M / 3.24M |
| wars won | 0 / 1 | 15 / 24 |
| tiles conquered | 0 / 7 | 321 / 527 |
| castles + palaces at once | 1 / 2 | 6 / 12 |
| rulers in one game | 6 / 11 | 7 / 12 |
| years as Kaiser | 0 / 19 | 7 / 27 |

A player who wants to win has to conquer every other house, so a good
game looks like a surviving Schwer realm; an average Mittel game earns the
bronze tiers. Resulting share of realms reaching a tier in ONE 100-year
game (Mittel / Schwer): Feldherr 1,000 men 57 % / 30 %, 10,000 1 % / 15 %;
Große Armee 4,000 2 % / 8 %; Siegreich 10 wars 0 % / 15 %; Eroberer 50
tiles 4 % / 26 %; Blitzkrieg 7 % / 41 %; David gegen Goliath 5 % / 8 %;
Ewiger Kaiser (30 years) 6 % / 2 %; Hausmacht (10 rulers) 17 % / 4 %;
Festungsbauer 3/6/12 8/1/0 % / 25/10/2 %; Geliebt (10 years at 100) 2 % /
0 %. The first sim run found a tracker bug: `winterEndsWar`/`peaceAgreed`
come BEFORE the points `warWon`, so the war's army ratio must survive them
(only `warDraw` drops it). The AI never plunders, spies, colonizes or sets
0 % tax, so those thresholds (Brandschatzer, Spionagenetz, Neue Welt,
Steuerparadies) are set by hand. Two proposed thresholds moved after the
sim: Hausmacht 5 → 10 rulers (5 was reached by 72 % of realms) and
Heiratspolitik 3 → 5 weddings; the proposed "Feldherr 100" became 1,000
(the first levy reaches 100).

## 2026-12-05 — Realm and tile transfers curbed (user request, modern)

Online, giving land away felt unfair: a losing or befriended player could
hand a whole realm (or all of it tile by tile in one turn) to another and
so pick the winner. Changes (modern only; classic never had transfers):

- "Reich übertragen" removed. `TransferRealm` still decodes (older builds
  may submit it) but always throws `cannotTransferRealm`; the
  `transferRealm` rule function and the Handel row are gone. Old
  `realmTransferred` events still render in the feed. Merging two own
  bordering realms is unchanged.
- "Felder übertragen": each tile must border the recipient
  (`canGiveTileTo`, `tileNotBorderingTarget`), checked per tile against
  the current map, so a chain deep into the giver's land is allowed (user
  choice, for war tactics). At most `tileGivePercent` (25 %) of the tiles
  held at turn start per turn, minimum 1 (`Realm.tilesGivenThisTurn` /
  `tileGiveBase`, additive JSON, reset in `runTurnUpkeep`;
  `tileGiveLimit`). No popularity cost.
- Client: the recipient picker locks realms without a shared border; tap
  and box selection mirror the border chain and the limit; the confirm
  sends tiles in `orderTileGifts` order (wave from the recipient).
- Money and troop transfers stay unlimited for now (user choice).

## 2026-12-05 — Classic ruleset online (user request)

The online host setup now shows the "Regelwerk" picker too. The server
stores it in `MatchSettings.ruleset` (additive, unknown/missing → modern)
and builds the world with it; until now it forced modern. Matchmaking
rooms and the Weltmeisterschaft stay modern (they never set it). Joiners
see it in the room's settings card and, when classic, in the room summary.

## 2026-12-05 — Tribute from tax income (user request, modern)

The Kaiser's only real perk, the crown pot, stayed nearly empty: the
5 %-of-treasury tribute was dodged by spending before ending the turn.
Modern tribute is now `tributeTaxPercent` (10 %) of the turn's tax
income (`runEconomy`), also paid in debt (it never exceeds the taxes
just received). Vacant throne / holder exemptions unchanged; classic
untouched (10 % of treasury). Wiki economy + versions (de/en) updated.

## 2026-12-05 — Codebase bug review (user request)

Static review of game_core, backend and client (tests could not be run
in that session). Bug fixes only, both rulesets; no rule, price or
constant changed. Regression tests: `game_core/test/review_*_2026_12_05`,
`backend/test/review_2026_12_05_test.dart`,
`client/test/review_state_2026_12_05_test.dart`.

- Engine: spectator view (`visibleStateForSpectator`) no longer redacts
  public events, so a seat that lost its realm online sees `gameWon`;
  earthquake razing resets `devastatedUntil`; coercion/convert decision
  ids include the victor (two captors of one ruler collided); off-map
  `relocateCapital` picks no longer throw; troop markers are rebuilt on
  move (a stacked unit lost its marker).
- Backend: a commit after an expired deadline no longer re-arms the full
  turn timer (only the sweep does); push token / build string lengths
  capped (400).
- Client: serialized settings writes (concurrent writes corrupted
  `settings.json`); no notify after controller dispose; hot-seat war
  round report filtered for the acting side; end certificate uses the
  full state; double-tap guards on opening games, war round end,
  marriage card and turn start; stale-response guards in online screens.
- Open, needs a decision: stale `stanceTargetX/Y` kept at war start
  (wiki war.mdx says the target stays), small-realm claims ignore the
  war score, capital fallback may pick a Hafen, AI parks troops on
  Hafen tiles, `warStartYear` < 1010 allows wars in the protected
  decade, predictable LCG RNG online, no rate limiting on the server.

## 2026-12-04 — Design review: UI and flows (user request)

A design review of all 322 screenshots (126 findings, 5 flows, mockups
M01–M10) was checked against the code; the user approved a curated set.
Pure UI, both rulesets; no rule, price or constant changed.

- Map: one dock (4 menus + "Runde beenden"), warn line under the HUD with
  all warnings and remedies, a critical "Bankrott nach diesem Zug"
  (`bankruptAtTurnEnd`/`bankruptcyLimit` in game_core, a read-only query
  extracted from `runEliminationChecks`), target-mode bar for map picks,
  build mode for further fields, floating undo only when useful, toasts
  one at a time, "nicht mehr fragen" on unused moves, no handoff screen
  with a single local human, end screen as a parchment certificate.
- Report: full-screen on phones, deadlines first, ledger table, decision
  cards inside, folded logs; heir choice as radio + confirm; a proposal
  to a person who died meanwhile is settled silently ("Hand von ?" bug).
- Menus: groups, icons, final actions last in vermilion, every disabled
  row with its reason, realm picker with arms everywhere, verb buttons.
- War: attack preview + second tap instead of the "Angreifen?" modal,
  shorter panel, goal chip, clock with unit, land claim with pre-set
  selection and one finishing button, war start as an hourly grid with
  the opponent's proposals, "Wer führt dein Heer?" with consequences.
- Main menu, online overview and setup: "Weiterspielen" card, ⋮ menus
  for final actions, status card, setup labels above segments, compact
  extra players, inline save-name hint; tutorial folds into a task bar,
  rings the target, and ends with "Eigenes Spiel mit Brandenburg".
- Fixes: draw titled "Sieg!", online HUD showing the opponent's realm
  after a peace (seat keyed to `yourSlot` while awaiting remote), missing
  strength glyph, realm name breaking in the report header.
- Screenshot tour (`client/test_screenshots/`) adapted to the new flows;
  its run surfaced and fixed: HUD wrapping on longer realm names (now
  measured, one row when it fits), double drag handle on menu sheets,
  reveal dialog notifying during build, outcome sentence in blackletter,
  stale toast after undo, bare message button, mid-word break in lobby
  value tiles, truncated war goal, loose settlement buttons.
- Rejected: per-match push settings (backend), merged local/online game
  list, swipe-to-delete, an invented consequence line for proposals.

## 2026-12-04 — Code audit fixes

Four parallel reviews (rules, actions/AI/state, backend, client); every
finding was checked against the code before fixing.

- Backend: a seat that lost its home realm saw its new owner's hidden
  state (`_viewSlot` fell back to `seat.slot`). It now views a realm it
  rules, or `visibleStateForSpectator` (new in game_core) when it rules
  none; `_submit` no longer returns the lost slot's events.
- Backend: end_turn takes an optional turn key (`turn_year`, `turn_slot`);
  a repeat for a turn already over gets 409 `api.turnAlreadyEnded`
  instead of ending the same player's next turn. The client sends it.
- Backend: TypeError → 400 in `_guard`; timers capped at 168 h / 30 min
  (a huge value overflowed DateTime); player ids must match
  `[A-Za-z0-9_-]{1,64}` (`*` is the group-chat address); war-start
  reminders try/catch per match; `_writeAtomic` uses unique temp names.
- game_core: Reformation picks only Catholic houses (modern; classic
  frozen); Ottoman garrison in the town nearest the capital (§18.4, both);
  win/draw re-checked and a vacant current slot skipped after
  `_startRound` (both); `WarPlunder` checks the acting side;
  `ResolveDecision.choice` shape validated; pending ship outcomes zeroed
  in every view.
- Client: rejected online submit resyncs (hand back instead of 403
  loop); save failure keeps the hot-seat handoff + toast
  `game.saveFailed`; toasts cleared at handoff; irreversible actions
  saved at once (no re-roll by reload); war selection by troop id; setup
  start double-tap guard; men badges for every own realm; one ApiClient
  per base URL.
- Dropped: "uprising also takes the ruler's other realms" is the
  documented rule (collapse.mdx). Not fixed, open for decision: classic
  plunder rolls `+1` vs the original; small-realm full takeover on a tiny
  score; no rate limits / full-store scans / id rotation / pushes before
  save / strict version gate in the backend.
- `npm run reviewed` not run: the wiki also holds unreviewed pages of
  parallel sessions.

## 2026-12-04 — Turn timer from turn start, no past war starts (user decision)

- Online, the normal turn deadline is armed when a turn starts and kept for
  the rest of it (`_samePlayerTurn` in `_commit`): actions and other seats'
  out-of-turn answers used to re-arm the full timer, so a player could
  stretch a turn indefinitely. Same rule as the war clock fix of today.
- War start proposals before the current hour are rejected with 400
  `api.warStartPast` (`_sanitizeWarPlanTimes`, warPlan answer and
  `WarPrepPlan`); before, anything up to 2 h old was accepted and the war
  began at once. "sofort" (current hour) stays, with 5 min clock-skew grace.
- Wiki (online, war, versions) updated; `npm run reviewed` NOT run because
  it would also sign off a parallel session's unreviewed engine changes.

## 2026-12-04 — Extinct house → new AI house (modern, user request)

- A house without heirs no longer hands every realm to a random living
  ruler (a windfall that could make an uninvolved player dominant after
  one assassination). Modern: `replaceExtinctHouse` (events.dart) founds a
  new AI house per slot, debt-free treasury, `dynastyExtinct` event with
  `newRuler`/`human` (popup for a lost human seat). Same for the other
  slots of a house replaced by uprising/bankruptcy. Classic unchanged.
- Cross-house spouse inheritance stays (deliberate marriage strategy).

## 2026-12-04 — Online test with two agents (user request)

Two agents played a match on a local server (seats Mähren/Hessen, war start
year 1001) through the HTTP API, sending what the new UI sends; the real
GameScreen was rendered per seat from the live view. Verified: marriage
answer in the report (+ dialog fallback), war bar in preparation and
rounds for both sides, `warPlan` `{auto:false, slots}` matching and the
sweep starting the war, peace by both wishes, the year turn resuming.
Fixed: map plaques were recorded into the cached map picture at the zoom of
the last rebuild (huge after zooming) — painted per frame now; the men
badge / brass rim keyed off the focused realm, which online is the
opponent — `MapGame.viewerSlot` (= `GameController.viewerSlot`, online the
own seat); the own war's `peaceAgreed` (slot 0) counted as world news —
participants now count as own; war panel banners used Material green/
orange — theme palette now. Open (design questions, not changed): the
normal turn deadline re-arms on every action (war rounds do not).

## 2026-12-04 — Handover block 3: report, war bar, campaign sheet (user request)

- B1: the turn report heads with the unseen drama (`dramaRows`,
  `isDrama` in event_feed) and answers `marriageConsent` in place
  (`_MarriageConsent`); all of the recap counts as shown, so no popups
  follow it. Open decisions still come as dialogs after it; the recap-card
  path (report already shown this year) keeps the popups. Other decisions
  (heir, war plan, bribe, …) stay dialogs.
- B5: `WarBar` (war_panel.dart) replaces the HUD during a war: menu,
  "gegen X"/"X greift an", round (winter rule on long press), who moves,
  war clock, year, wiki link. The war panel header lost round and clock.
  Not done: the attack comparison sheet (the 12-04 confirm dialog stays),
  tapping the bar to jump to the fighting.
- B4: `showCampaignSheet` (campaign_sheet.dart) replaces target list,
  confirm, live/auto dialog and start-time dialog: it applies `DeclareWar`
  and resolves the attacker's `warPlan` with the same `{auto, slots}`
  payload; "Später" leaves it open (former "Erst mobilmachen"). Non-
  neighbours folded into one line (A7 compromise). Stances stay in the
  preparation panel; the defender keeps the warPlan dialog.

## 2026-12-04 — Handover block 2: amounts, wiki sections, menus, men badge (user request)

- Men badge (user decision): own armies show their summed men on the map
  marker (`MapGame.menBadgeCount`, own seat only); foreign counts stay
  hidden information.
- A5: the shared `_AmountSlider` has −/+, a number field (clamped), 0/max
  labels, 25 %/50 %/Alles chips (plain amounts only) and a confirm button
  with verb + amount (`menus.confirm*`). The bribe dialog keeps its own
  per-elector sliders.
- A9/C2: `WikiTopic`/`WikiTopics` in `wiki_link.dart` link to heading
  slugs per language and open in the in-app browser where available;
  `test/wiki_topics_test.dart` fails when a linked heading is renamed.
  Kurfürsten: own ruler bold + link. The war-prep ⓘ dialog stays until the
  wiki explains Führung/Haltung.
- B8: Militär lists the troops inline (the separate Truppenliste sheet is
  gone); Spionage has "Was du weißt" with the newest reports per realm.

## 2026-12-04 — Handover block 1: places, warn line, notices (user request)

From the per-item review of the design handover, the first block:
- A4: `tileLocation()` (`l10n/tile_labels.dart`) names the town on a field,
  else "bei <nearest town>" within 5 tiles, else `tilePlace`. Used for troop
  lists, stationing, march targets and live battles; the settlement list
  dropped its coordinates. Not yet: the online "seat lost" line (raw view
  JSON) and the war report's secondary coordinate tag.
- A6: "Anschlag in Auftrag", "Antrag wird überbracht" (human target) and
  "Kriegstermin steht" are toasts now. The spy/AI-marriage suspense reveal
  stays a dialog on purpose.
- A8: "Felder übertragen" carries the danger color too.
- B2: `widgets/warn_line.dart`, one warning above the dock: uprising
  (modern, popularity < 20) > hunger (`missingFields` ≠ 0) > debt. "Enemy at
  the royal seat" stays in the war panel; open decisions are modal anyway.
- C1: the family tree's opening scale floor is 44/60, so boxes start as
  44 pt touch targets.

## 2026-12-04 — New look from the design handover (user request)

Visual pass after the Claude-Design handover (`Desktop/pckaiser-claude-code-
uebergabe`, mockups of old screenshots, so adapted rather than copied):
`client/lib/theme/pk_theme.dart` (wood/brass/parchment colors as
`PkColors` via `context.pk`, Grenze Gotisch for titles, Source Sans 3 for
text, both bundled under `assets/fonts` so nothing loads at runtime). The
game screen got one HUD bar (menu with royal seat / Mein Reich / leave,
shield + realm + year, taler/moves/popularity; the values open Mein Reich,
the explanation popup is gone), a dock row (undo · "N Züge übrig" · Runde
beenden) and the restyled category bar. Map names are plaques (generated arms, title face, brass rim for the own realm, constant screen size,
hidden below zoom 0.5). The turn report is on parchment with a ledger head.
Kept on purpose: "Runde beenden"/"Züge" (glossary rename would undo the
2026-12 wording decision), realm palette (setup colors are stored in saves),
and the structural mockups (campaign sheet, war bar, lobby rework) for a
later step. Both rulesets (UI only).
Follow-up the same day: generated coats of arms (`client/lib/game/realm_arms.dart`):
field = realm color, one of 16 ordinaries in silver or sable by luminance,
assigned per game from the home positions so nearby realms never share a
pattern (`test/realm_arms_test.dart`). Shown in the HUD, map plaques and
every realm list that had a color dot. The setup still picks colors only:
the pattern depends on the start positions, unknown before the game exists.

## 2026-12-04 — Foreign battles hidden (user request)

Live-watching a war was already combatant-only (`online.watchWar` button,
`visibleStateFor` clears snapshots/steps and foreign troops). But every
`battle` event was public, so the event feed ("Alle") showed outsiders the
unit names and losses of other realms' wars — army intel otherwise only
available through spies. `battle` is now `participants: [slotA, slotB]`.
Follow-up (user decision): men lost are combatant-only too. `visibleStateFor`
zeroes `activeWar.attacker/defenderMenLost` and drops those keys from war-end
`summary` payloads for outsiders; the online `WarStatusCard` no longer shows
losses (`online.warMenLost` removed), the war tally skips missing numbers.
Battle count, outcome, `tileConquered` and `plunder` (incl. loot) stay
public. Both rulesets (visibility fix, no rule change).

## 2026-12-04 — Online test round, second batch (user request)

From the checked findings of the online match (`Desktop/pckaiser-ux-test/
bewertung-online.md`), all bugs and UX points plus the group chat:
- Recap: the server keeps what others did during a human's turn
  (`recapHeld`/`turnStartEvent`, `game_core/src/state/recap.dart`) and what
  happened beside a war round; own routine actions are filtered. Popups once
  per match+seat (`DramaMemory`), yearly report once per year
  (`TurnReportMemory`). Marriage answers to the proposer as popups. Offices in
  names (`rulerLabel`: Kaiser/Sultan/Kurfürst). `bribeReceived` also for human
  bribes; `crowned`/`electionTie` carry votes; bribe dialog names the rival.
  Event feed names places (`describeEvent(state:)`).
- War: round report after watching the opponent (with plunder and moves),
  war summary when the war ends in the opponent's turn, "decides" status only
  without a plan answer, autopilot text by `noShowSlots`, enemy peace wish of
  the last round (`peaceWishedLastRound`), the own war is named first when
  declaring another, war clock in the own turn, unit legend, "Hierhin ziehen",
  "yearly turn continues", 3 s viewer poll during preparation.
- Messages: group channel "An alle" (see ARCHITECTURE "Messages"), fixed list
  order, shared unread poll, no preselected report reason. The privacy
  policy (§5.2, §5.3, retention) still describes one-to-one messages only:
  open, user decision.
- Menus/lobby: send money from 0 with confirmation and human markers, cavalry/
  artillery surcharges in the military menu, "3/6 Plätze" (`seat_cap`), war
  year range hint, similar-color warning in setup.
- Realm colors: CIEDE2000 instead of CIE76 (an auto blue next to a picked blue
  scored ΔE 47 in CIE76, 18.6 in CIEDE2000); constants retuned (0.75 per tile,
  floors 3 and 8, setup warning 10).
Not done (user decision): holding the peace wish across halves, food in year
one, exile instead of elimination, spy odds.

## 2026-12-04 — Online test round fixes (user request)

Three agents played an online match against each other on a local server
(web test build). Fixed from their findings:
- Server: the war clock is one deadline per side's round (`_sameWarClockTurn`
  in `_commit`); it used to restart with every move, so the double opening
  clock ended with the first action (59 → 29 min). Empty village name on a
  random seat: the server takes the drawn realm's first village.
- Client online: "Zug spielen" opens the turn directly (the handoff screen
  stays only when the turn comes back while the map is open,
  `beginOnlineTurn`); waiting room lists the settings and the host; a past
  war start time is no longer shown; spectators tap the war line to jump to
  the fighting; eliminated players get an explanation and a leave button;
  chat names the recipient and realm; the chat rules allow in-game threats
  (report reason "real threat").
- War reports name the place (`l10n/tile_labels.dart`, shared with the tile
  sheet) instead of coordinates; repeated `peaceDeclined` lines are merged;
  the peace button says the wish counts for the current round only.
Not changed (user decision): no warning before declaring war.

## 2026-12-04 — Zoom panel removed (user request)

The +/−/"Ganze Karte" buttons under the stats chip are gone (with
`MapGame.zoomBy`/`showWholeMap` and their strings); the map zooms by pinch
only. Tutorial welcome text updated. Both rulesets, no rule change.

## 2026-12-04 — Less explanation in the UI (user request)

The UI shows only what a decision needs (costs, blockers, warnings); the
mechanics live in the wiki. Removed: build-option effects (food per field,
village inhabitants, Burg/Palast/Hafen blurbs) and the next town stage,
marriage acceptance odds and the heirs hint, combat morale (turn report and
Mein Reich), the "enough food" and growth split in the turn report, the tax
subtitle and the assassination risk paragraph. War briefing, capital
banners, war-plan and start-time dialogs, settlement help and the religion
confirm are cut to one or two sentences. Both rulesets, no rule change.

## 2026-12-04 — "Frauen können überall herrschen" follows the ruleset (user request)

The setup option is gone (local + online setup, `GameSetup`, `MatchSettings`,
client `MatchSetup`). `GameState.genderEqualSuccession` is now a getter
`!isClassic`: modern always uses gender-equal succession (no §15.5 crisis),
classic always the original male priority. Rules are not versioned, so
running games switch to their ruleset's behaviour on load; the key is still
written to JSON for older readers and ignored on read. Tests that pinned
male priority now run the classic ruleset.

## 2026-12-04 — UX test round on a phone-sized browser build (user request)

Four agents that had not seen the code played hot-seat games at 393×852
(web build compiled to Wasm: dart2js lacks 64-bit ints, so map generation
found no starting position) and reported ~90 findings; each was checked
against the code. Implemented (UI unless noted, both rulesets):
- Camera keeps a per-seat zoom (session only; online each turn starts at the
  readable default because every turn builds a new controller), centres on
  the royal seat, +/−/whole-map buttons; realm chip re-centres; HUD popover
  explains the values; Siedlungen in "Mein Reich" jump to the tile.
- Undo now covers recruit/Söldner/reinforce: `rngSeed` is in the snapshot,
  so a redo rolls identically (a seed shift via another random action stays
  possible, as it already was for the Dorf). Greyed undo says why; action
  feedback snackbars (`state/action_feedback.dart`).
- Tax slider preview via new `taxRange`/`taxRatePopularityDelta`
  (economy.dart refactor, no rule change). Spy/assassination start at 1
  agent; spy result shows the report. Default troop names "{Gattung} {n}".
- Build sheet: shared `hafenSiteAnchored` (the sheet offered Häfen the engine
  rejected), Dorf name suggestion (empty OK used to cancel silently), tile
  highlight, yield lines (`newFieldYield`, classic constants extracted from
  `classic_population.dart` without changing the RNG order), greyed options
  with reasons, tile-type header.
- One turn-start dialog (report + recap; own news first, foreign family news
  bundled), drama popups after it; deltas from the previous `turnUpkeep`
  (additive payload keys `treasury`, `population`); `marriageRejected` gains
  `proposer`/`proposerSlot`/`target`/`targetSlot`; Kurfürst lines name the
  realm; army lines include Söldner; no "Tribut −0".
- War: declare-war list shows blocked realms with the reason; attack
  confirmation (no real enemy strength); reasons for "Unpassierbar"
  (`impassableNoRoute`); events `peaceDeclined`, `bribeReceived`; bribe list
  drops self and finalists; election tie text (no run-off exists); hot-seat
  handoff to a defeated human; a troopless human war side gets one round to
  offer peace (`ActiveWar.trooplessPeace`, local only — online an unasked
  peace wish could end the war, i.e. a rule change); online-only sentences
  hidden in hot-seat; main end button hidden during a war.
- Texts: plural syntax `{n|eins|mehrere}` in `tr`, `formatDecimal`,
  `formatTimestamp` for saves, NBSP before every German "!", "Zug beenden" →
  "Runde beenden", Material localizations, shorter tutorial (+ famine warning
  when selling grain), unique AI town names without extra RNG draws
  (`ai/place_names.dart`), computer realm colors with a minimum CIE76
  distance incl. protan/deutan, setup year fields 4 digits ≤ 1100, field
  errors, save names count up, tutorial as primary button without saves.
- Rule change (modern only): human dynasties no longer auto-propose in the
  §14.3 annual loop.
Follow-up the same day (user request): the map zoom is remembered per game
and seat in `settings.json` (`MapZoomMemory`), so it survives the per-turn
controller of online matches and app restarts. Realm colors are spread by
start position: additive `Realm.homeX/homeY` (set at game start; older saves
take the current royal seat once and keep it from the next save on). Worst
neighbor distance (homes ≤ 10 tiles apart) on the big map rose from
ΔE 9.7 to 22.5, median 13 → 29; the pool gained a very dark and a very light
step (five lightness levels).
Not done: finance/history screen, "what now" hints, minimap, war autopilot
against the AI, election tie-break (needs a decision).

## 2026-12-04 — Third review of 1.0.0 against main (user request)

Engine: a troop gift delivered at the war declaration now gets the starting
orders (before, it kept the giver's stance and plunder flag). Server: a new
match under a reused room code deletes a leftover chat file (a send racing a
match delete could leave one behind); the frozen-match sweep reads a missing
`currentPlayer` like `GameState.fromJson`. Client: mobilizing during the war
preparation on the own turn stays undoable and keeps the undo stack. Wiki
footer links the privacy policy. Imprint added at `/impressum/` and
`/en/imprint/` (same layout as the privacy pages), linked from the landing
and wiki footers. `game_core` and `backend` pubspec versions
mirror `appVersion` (1.0.0).

## 2026-12-03 — Privacy policy on the landing page (user request)

Moved from vincentwill.com to <https://pckaiser.com/datenschutz/> (+ English)
and rewritten for messages, reports, the championship and the website.

## 2026-12-03 — Second review of 1.0.0 and the older code (user request)

Engine: an open troop gift no longer enters a running war (crash, frozen
match); Kaiser/Sultan without a realm lose the office (`runOfficePhase`); a
house whose home fell moves to a realm it still rules (modern, `rehomeHouse`:
its members never aged); merges divorce mixed couples (modern); amounts cannot
overflow; a late forced marriage no longer overwrites one; enemy unit orders
are hidden. Server: a decision that costs the running turn no longer freezes
the match, the frozen-match sweep also covers matches without a war, FCM calls
time out after 10 s, war sides may only take war actions out of turn, the
attacker gets no "under attack" push, names are cut. Client: no build menu out
of turn, live watching across two wars, back button, event coordinates.
The reminder push at 80 % of the turn time was never built and is dropped
from the docs (decision).

## 2026-12-03 — Review of 1.0.0 against main

Fixed: a second human attacker in the same year gave the defender another
income and levy (`startWar`). The royal seat could still be moved for 5,000 T
during the own war (both rulesets). A second report dropped messages deleted
since the first. A live poll looped without pause when a server came back with
a lower revision. Hot-seat asked realms outside the war for their new seat.

## 2026-12-03 — Private messages, reports, admin dashboard (user request)

Private messages in online matches with block and report, an admin dashboard
for reports on the landing page, and stand-in ids for other players (the real
id is the credential and used to be sent to all seats). E-mail for new reports
is a placeholder by decision. See ARCHITECTURE.md "Messages" and "Admin".

## 2026-12-03 — Watching the war opponent live (user request)

The play screen used to close as soon as the opponent was awaited. Now it stays
open during an own war; see ARCHITECTURE.md "Watching the opponent". Long poll
instead of WebSockets: no new packages, and the existing Nginx template works
(60 s read timeout, the server answers after 25 s). A state is ~180 KB in 1030,
11 KB gzipped, so responses are compressed now. Only combatants may watch, and
computer moves must be quick (user decisions).

## 2026-12-03 — Commoners no longer inherit, birth chance 33 % (user request)

Modern only. A commoner married in became an ordinary member and inherited, so
marrying a new one after every death kept a house alive. `Person.commoner` now
bars them from the heir chain, the heir choice and remarriage
(`isBarredCommoner`); unmarked commoners of older saves keep their rights.
Simulated: AI worlds barely change (9 extinct houses per game before, 10 to 11
after); without assassins a simulated player family lost its realm by bad luck
within 50 years in 5 % of runs at 25 % births, 1 % at 33 %. The plague spares the last possible heir instead
of the last member. Assassins stay allowed in years 1000–1009 (user decision).

## 2026-12-03 — No turn report for combatants outside their turn (user report)

`showRecapAndDecisions` knew only the war rounds; a combatant entering during
the preparation or settlement got the full turn-start sequence, again for every
attack. They now only get their decisions. Both rulesets, local and online.

## 2026-12-03 — Online waiting view (user request)

No status card while a match runs: the turn order highlights the awaited realm
(with the time left) and the own rows count the turns before them, from
`state.currentPlayer` (a war or decision can await someone else meanwhile).
Over six rows the list starts shortened. Below it: own realms and the five
most important events since the last turn (`importantEvents`). Play/map button
pinned to the bottom; a player row opens the map there. The map viewer polls
every 10 s (paused during a tile pick); `OnlineGameSession.refresh` drops an
answer overtaken by an own action. War status and start moved to the war card.

## 2026-12-03 — One "Runde beenden" per player and war round (user request)

The alternating opener (2026-07-19) made the side that ended a round open the
next one, so it had to end twice in a row ("Runde beenden", then "Übergeben").
Two live humans now go attacker, defender, attacker, … (`_firstHumanSide`);
both buttons read "Runde beenden". Computer-played sides keep `warRoundOrder`.
Trade-off: the attacker's first-move edge between humans is back.

## 2026-12-03 — Ruler in the online player list (user request)

Each row of the match screen shows title and ruler, read from the state per
realm. Before the start the server sends `founder_name` per seat; an older
server omits it and the row stays as it was.

## 2026-12-03 — Troop selection on the map in the war preparation (user request)

The off-turn map viewer ignored taps on own troops. Both screens now use
`GameController.selectPrepTroopAt`: each tap takes the next troop of a stack,
then the selection clears and the own turn opens the tile sheet. The collapsed
panel shows the selected troop's stance; the list scrolls to its chip.

## 2026-12-03 — March target pick (user report)

0.2.8 to 0.3.0: the off-turn map viewer had no `onTileTap`, so "Auf Karte
wählen" armed a pick no tap could answer (fixed with the mobilization change).
The target label showed 0-based coordinates; it now counts from 1 like the
rest of the app.

## 2026-12-03 — Provisional seat after a loss (user request, both rulesets)

`ensureRealmSeat` re-seats humans at once like the AI and leaves the
`relocateCapital` decision open as a free choice (only with another seat tile
to choose). The decision survives year starts and wars; picking is blocked
while the realm fights (`seatChoiceBlocked`), an empty answer keeps the seat.
Online the waiting view shows a card that opens the map; hot-seat asks a war
loser before the paused turn resumes (`GameController.askSeatChoice`).
Bankruptcy re-seats at once. Modern only: the royal seat cannot be demolished.
Fixed along the way: the waiting view armed a
tile pick without a map and stopped refreshing (also for `troopTransfer`).

## 2026-12-03 — Victim may strike back (user feedback, modern only)

The post-war truce binds only the attacker (`_clearWar`); a counter-attack
binds the former victim in turn and does not free the first attacker. Entries
that older saves wrote for the defender expire on their own within a year.

## 2026-12-03 — Bystanders see online wars (user request)

Match lists, match screen and map viewer name both realms and the stage of the
war (`widgets/war_status.dart`; the match list carries a public `war` object).
The match screen adds a card with round, battles and losses, and one popup for
the start or end of foreign wars involving a human (`isForeignWarNews`). The
agreed start is no longer hidden from bystanders: the match deadline showed it
anyway, while the status line claimed there was none. Proposed times stay
hidden. Draw, peace and winter events now name both sides.

## 2026-12-03 — Uprising costs the realm (user request, modern only)

Ending a turn below popularity 20 hands the realm to a new AI house, whatever
the family size, from year 1000 and for AI realms too. Replaces the coup (a
relative took over) and the 2026-08-08 peasant revolt. The old house vanishes
like in a bankruptcy; the realm keeps its treasury, debts are cancelled. The
turn report warns below 30. Measured (100 games x 100 years on Mittel): 6.0
uprisings per game (before: 2.5 coups + 6.0 revolts), 19 realms alive as
before, none before 1010.

## 2026-12-03 — Hunger matters, early coups (user request, modern only)

Labour / 12.5 (was 10), cap 1.75 (was 2.0); tax × stock / population for a
hungry realm; −3 popularity in the 2nd hungry year in a row, −6 from the 3rd
(`Realm.hungerYears`). The turn report warns only when food ran short. Coups
strike in years 1000–1009 too (reworked the same day, see above).
Simulated first (60 maps, 20 years, no wars): village rushes were already the
weakest opening, a mix of villages and fields the best. Rejected: labour / 15
with cap 1.5 (halved every income), rising village prices (no effect),
settlers drawn from old towns, a field requirement per village (helped the
rusher), lower taxes without field work (hard to explain). AI left alone:
planning 7, 8 or 9 people per Kornfeld made no difference over 100 games
(peasant revolts per 100 years on Mittel: 3.2 before, 6 to 8 now). No
phase-in for running games.

## 2026-12-03 — Fair start of human wars (user request, modern only)

The earlier seat in the turn order fought with one turn of income and levy
more. Now both sides mobilize in the preparation window, and a defender still
to move gets its turn upkeep at the declaration. Rejected: wars at year end
(whoever already moved cannot react), wars at the attacker's next turn (the
defender may get the extra turn), random turn order, flat defence bonus.

## 2026-12-03 — Kavallerie as raider (user request, modern only)

+2 Züge per war round, ×1.05 in the open (neither unit on Burg/Palast),
×0.85 when attacked on a Burg/Palast. ×1.10 in the open was rejected: at
equal strength Infanterie would win only 54 % against its counter target.
The AI's home guard prefers other units within 5 tiles over Kavallerie.

## 2026-12-03 — Classic and modern ruleset (user request)

Local setup offers "Regelwerk": modern (default, unchanged) or classic (the
original rules). Online is always modern; the server ignores what a client
sends. Classic was rebuilt from ORIGINAL_GAME.md with the first commits
(db23035) as a reference and is frozen from now on. Details, shared parts
and reading choices: PROJECT_REQUIREMENTS.md "Rulesets". The third audit
also found: the original claims land as a separate Zug, the pots fill during
a vacancy, and a decisive victory or an agreed peace is settled on points.

Review the same day: after a classic capture the convert-or-die question
went to the captor (the loser's house was already theirs), now it rolls like
an AI; a unit standing on a seat that plunder moved under it now captures at
round end. The AI's crown-pot collection skips classic games.

## 2026-12-03 — Deviation table audited against the code

Compared `game_core` with ORIGINAL_GAME.md (user request, docs only).
Added the missing rows and corrected stale ones: earthquakes from 1010 (not
1005), drilling cost and cap 99 (not 10), battle casualties, AI recovery
grace, "Mittel = faithful". The shared-border rule for wars is NOT a
deviation (§6.2).

## 2026-12-03 — Rules wiki (user request)

Bilingual static rules site in `wiki/` (Astro Starlight), served at
wiki.pckaiser.com; `test/wiki_sync_test.dart` fails when the engine changes
without a wiki review (README "Rules wiki"). Writing it surfaced two points:
the merge bonus counted a female ruler's title byte (+12 Züge) and now uses
the rank; the fortification bonus also applies on an ENEMY Burg/Palast,
which the user confirmed as intended (comment corrected, code unchanged).
Same day, usability round: page summaries, search keywords, beginner page,
FAQ, calculators running the compiled engine, map tiles, and wiki links in
the app (About screen, turn report, war report).

An audit of all wiki pages against the code found three engine bugs, fixed
the same day: an unanswered elector vote (timeout, kick, leave) threw and
froze the online match, it now votes like an AI elector; the AI never built
a Burg or Palast because a Dorf always took the tile, it now rolls for them
first (balance_sim, 40 worlds: unchanged within noise); the merge bonus was
overwritten by the next roll, it now waits in `Realm.bonusMovementPoints`.

## 2026-10-26 — PCKaiser-Weltmeisterschaft (user request, v0.3.0)

A yearly online championship: one server-hosted match for up to 16
players, starting on a fixed date. User decisions: start 1 November
(18:00 German time chosen), 24 h turns, no minimum player count, no more
than 16 players (first come, first served), the banner only while sign-up
is open, no "starts tomorrow" push, and a stored ranking of ALL players
with gold/silver/bronze for the top three. Implementation choices: the
calendar is a fixed rule (sign-up 30 days before) rather than config; the
match is server-hosted like a matchmaking room but unlisted (banner
instead); the ranking orders players by how long they stayed in (pure
elimination has no score), recorded per exit because leaving/kicked seats
are removed from the match record; the announcement goes to per-language
FCM topics after an in-app opt-in, so it also reaches players who never
played online. Hall of fame behind a trophy button on the home screen
(the About page was the alternative). Details: ARCHITECTURE.md
"Weltmeisterschaft".

Follow-up the same day (user-approved): old builds never subscribe to the
topic, and an auto-updated app runs no code until opened — so players on
< 0.3.0 get a one-off "update the app to sign up" push instead
(`bin/announce_championship.dart`, run by hand, once per year). To avoid
double pushes the client now reports its build on launch
(`players.app_version`) and the one-off skips 0.3.0+.

Review fixes the same day: the public hall of fame (`GET
/championship/results`) no longer sends player ids — they are the
players' credentials; the requester's own lines are marked `you` instead
(optional `player_id` query). The survivor sort used an inconsistent
comparator (compare(winner, winner) = −1). And if the last human leaves a
championship whose game does not end on its own, it is ranked before the
match is deleted, so no ranking can be lost.

Second review pass: the retention sweep now ranks a stalled championship
before deleting it (the ranking was lost), and reaps a waiting championship
whose start was missed for good (server down past New Year — the sweep only
handles the current year, so it lingered forever). `sweepChampionship` no
longer unlinks a finished championship's `match_id` once retention reaps
the match. The English announcement pads its date (`2026-11-01`).

Championship kicks (user request): nobody holds the kick button in a
championship any more (it went to whoever signed up first) — `creator_id`
is always null there and `POST /kick` answers 403. Instead the timeout
sweep kicks a seat automatically as soon as it has missed 3 turns in a row
(the same `idle_turns` counter the manual kick used). The waiting-room text
tells players about the rule.

Third review pass (client): the Options switch for the championship now
counts as answering the one-time question (before, a "yes" given there was
ignored by the topic sync while the prompt was unanswered) and asks for the
system notification permission when switched on (a "no" in the question
never asked for it). The launch sync uploads the notification choices and
build even when the permission is denied, so such a player is no longer
treated as an old build by the one-off notice. Signing up from the home
banner with a brand-new profile refreshes the whole online section (push
wiring, match list), not just the stale, unconfigured match list.

## 2026-10-04 — Autopilot side no longer starts the war at once (user report)

Online, the "exactly one live side → start at once" rule fired whenever a
side delegated — on its first `warPlan` answer or by toggling to "Computer
führt" later (`WarPrepPlan`) — and the live player missed the war they had
picked times for (with no common slot the announced fallback deadline was
ignored too). Now: `recomputeWarStart` gives a sole live side its own
schedule (the set instant while it still offers it, else its earliest
offer, else null → fallback deadline), and `resolveWarPreparation` with a
turn timer waits for the deadline whenever at least one side is live.
Without a timer (hot-seat, timerless online) a sole live side without a
time still starts at once; a fully delegated war still fast-forwards.
No state change — gameplay rules are unversioned.

Follow-ups the same day (user-approved):
- `StartWarNow` action: the sole live side may start the war at once
  (the waiting rule otherwise idles the match until its time). War panel
  button "Krieg jetzt beginnen" with confirmation.
- Server: a start moved by a now-delegated actor is floored at
  `warStartNotice` (30 min) — a stale "sofort" could otherwise fire within
  one war-round clock; an unchanged start keeps its armed deadline.
  `WAR_START_FIXED` also fires when delegation flips, with dedicated
  wording for "opponent lets the computer command".
- Client: `GameSession.turnDeadline`; the preparation banner shows the
  real start (armed deadline) incl. the fallback and a dedicated
  "{realm} lässt den Computer führen — Beginn: …" line; the time picker
  stops marking a delegated opponent's stale offers; switching to
  "Computer führt" asks first, naming when the war will then begin.

## 2026-09-01 — Capital-race banner fired on a simultaneous seizure (review fix)

The war panel's `losingTheCapitalRace` flag (2026-08-26) keyed off
`capitalOccupier(...) == enemySlot` — but the occupier is the enemy in TWO
mutual-occupation states: the enemy armed first (`heldCapitalSlot`), which
is what the banner text claims ("… und war zuerst dort"), AND a
simultaneous seizure the enemy merely leads on war score. In the second
state the banner was wrong twice over: nobody was there first, and the
player can still take the occupier role by outscoring the enemy before the
round ends (that round end would only ARM the enemy, not lose the war).
Now keyed off `war.heldCapitalSlot == enemySlot`; the simultaneous case
keeps the generic `capitalLostBanner`. Display only — no rules change.

## 2026-09-01 — Stammbaum: the dynasty as a family tree (feature)

The Dynastie sheet only ever listed the house as flat `ListTile`s, so the
one thing that matters about a dynasty — who descends from whom, who is
married in, who inherits — had to be pieced together from subtitles. New
`client/lib/widgets/family_tree.dart`: a full-screen modal drawing the
house as a generational tree inside an `InteractiveViewer` (drag to pan,
pinch to zoom 0.15×–3×, "fit" button for the whole tree). Reachable from
Dynastie → "Stammbaum" and from the header of every dynasty overview,
including foreign houses — dynasty composition is public information
(`PROJECT_REQUIREMENTS.md`, hidden-information table).

**Reconstructing the tree.** The engine stores only the downward link
(`Person.childrenIds`) and only LIVING people (`handleDeath` removes the
person and every child link), so the tree is exactly the house as it
stands today. `buildFamilyTree` inverts the child links into a child →
parents index, pairs each married member with their spouse into ONE box,
and hangs children under it. Three engine quirks drive the details:

- a couple's children are double-linked onto BOTH parents (deliberate, for
  this display — see `_chooseHeirByPriority`'s note), so the child sets are
  unioned and deduplicated;
- a §14.1 commoner spouse joins the member's OWN dynasty, so both partners
  are members: the partner born into the line anchors the box (parent in
  the house → ruler → lower id), the other is absorbed as their spouse;
- with the common ancestor dead a house has several roots, so the layout is
  a forest — a two-pass tidy layout (measure subtree widths, then place
  each parent centred over its children) laid out left to right.

A defensive cycle check keeps a malformed save from hanging the recursion.

**Presumptive heir.** `presumptiveHeir(state, slot)` (new, in
`rules/dynasty.dart`) answers "who inherits if the ruler died now" by
running the §15.4 chain itself instead of the client re-implementing it.
It is a display query, not a rules path: `_chooseHeirByPriority` now skips
the subject explicitly (a no-op on the death path, where they are already
removed — but the query asks while the ruler lives) and takes a nullable
RNG, so with no RNG the random last resort reports "no heir" rather than
inventing one. Tests: `presumptive_heir_2026_09_01_test.dart` (first son,
gender-equal succession, spouse fallback, no random fallback) and
`client/test/family_tree_test.dart` (the four tree shapes above plus the
modal's crown/heir badges and its pan/zoom).

## 2026-09-01 — Bare AI land, unspent Züge, picked march targets (user reports)

Four items from a played round:

**1. AI realms owned unbuilt "Ebene".** The AI build loop's last resort was
a bare `ClaimTile` — free, one Zug, no building — so any AI with a fed
population and less than 1,000 T (no Dorf, no Hafen, no Burg) spent every
remaining Zug claiming empty land. A 200-year probe peaked at **176**
owned-but-bare land tiles (year 1009); the player only ever claims land
THROUGH a build (`claimOnBuild`, §4 deviation), so the bare tiles were an
AI-only artifact. `_pickBuildAction` now expands the same way the player
does: every claim rides on a Kornfeld/Weide build (Ebene → Kornfeld 100 T,
Berg → Weide 150 T), the Dorf/Burg/Palast branches may claim their spot on
the build too (`findBuildSpot`), and a leftover bare tile of the realm's own
is cultivated before new land is taken. The probe now reports 0 bare tiles
in every year. Being BROKE no longer raises the §20.4 war flag either — only a
real lack of room does (`_isBoxedIn`), so a poor AI does not talk itself into
an invasion. Regression: `ai_test.dart` "no AI realm ever owns an unbuilt
land tile" (+ "a settled AI still founds villages and raises castles", which
guards the claim-on-build path for towns).

**2. Where the troop and growth numbers come from** (question, no change):
the recruit slider caps at `min(troopCapacity − armySize, treasury ÷ 5,
levyLeft)` — quarters come from the towns (a Dorf starts at 25 and grows by
`Δpopulation ÷ 4`), the levy limit is 10 % of the population per year
(min. 100). Population growth is already per TOWN: `Δ = town.pop × g / 82`
with `g` rolled from the food surplus, so villages are exactly what carries
growth — but the food ceiling (90 % of the expected yield) caps it, so a new
village only pays off once fields feed it.

**3. Ending the turn with build moves left** now asks first
(`game.movesLeftQuestion` + "Weiter bauen" / "Zug beenden"): unspent Züge
expire with the round, and the mis-tap cost a whole year of building.

**4. Attack stance with a picked march target.** `Troop.stanceTargetX/Y`
(additive JSON, null = the enemy royal seat as before) steers the autopilot
for a unit set to attack; `SetTroopStance` carries the tile (land only,
in bounds; "hold position" clears it). Set it from the war panel
("Marschziel: … · Auf Karte wählen") or the troop menu — both arm the
controller's tile pick, which consumes the next map tap even during a war.

App version → **0.2.8** (gameplay changed; the new action field needs every
online seat on the same build), with matching "What's new" entries.

## 2026-08-26 — Wer zuerst auf dem Sitz steht, gewinnt (user report)

User report: *"Bei einem online Krieg habe ich den Hauptsitz vom Gegner
eingenommen. In der Runde danach hat der Gegner (der Angreifer) meinen Sitz
eingenommen. Danach habe ich den Krieg verloren."* Correct per the old code,
but the wrong rule.

`capitalOccupier` (`rules/war.dart`) resolved a MUTUAL occupation — both
sides standing on each other's royal seat — by war score, and only an exact
score tie stayed with the side that had already armed its capture
(`heldCapitalSlot`, the 2026-07-20 stability fix). So a defender who seized
the seat first and held it through the response round still lost it: the
attacker marched onto their seat in return, outscored them (both get the
+3,000 capital bonus, so battles won / other held tiles decided), took over
the occupier role — and the defender's armed capture was silently dropped.
First-come counted for nothing, and there is no draw on this path
(`warDraw` only exists in the winter arbitration).

**New rule (option A, user's pick):** the side that armed FIRST keeps the
capture as long as it still stands on the seat. A counter-occupation cannot
steal it — only dislodging the occupier from the seat stops the capture.
Both still standing at the round end therefore seals the FIRST occupier's
victory. Only a genuinely simultaneous seizure (nobody armed yet) still goes
on war score, an exact tie to the attacker. The tie-break stays stable
across rounds, which `endWarRound`'s two-round seal needs.

- `holdsEnemyCapital(state, war, slot)` extracted from `capitalOccupier`'s
  local closure and exported — the war panel needs to tell a mutual
  occupation from a one-sided one.
- War panel: when the enemy armed first and the player also holds the enemy
  seat, the red banner is now `war.capitalRaceLostBanner` ("… und war zuerst
  dort. Deine eigene Besetzung rettet dich nicht") instead of the generic
  "retake the field" line, which read as if the standoff were symmetrical.
  The `capitalSeizedBody`/`capitalLostBody` round-report popups say the same
  in one clause.
- Tests: counter-occupation by the higher-scoring side does not steal the
  capture; a simultaneous seizure still goes on score (war_test.dart, group
  "ruler capture must be HELD through a full round").

Gameplay rules are not versioned — running online matches play the new rule
from their next round end.

## 2026-08-24 — Two war-popup bugs (user report)

User report: *"Das Krieg popup 'zu den Waffen' taucht bei mir manchmal immer
noch jeden Zug (zumindest als Verteidiger) auf"* and *"ich hab in einem Krieg
ein Mal in der ersten Runde vor dem 'zu den Waffen' Popup auch das Popup
gesehen, dass der Krieg wegen hereinbrechendem Winter beendet werden musste.
Danach ging der Krieg normal los."* Two independent client bugs.

**The briefing re-fired every war round — online.** `takeWarBriefing`
(`state/game_controller.dart`) guarded the one-time "Krieg !" defender
briefing with an in-memory marker on the controller. That holds for hot-seat,
where one controller outlives the whole game — but ONLINE every turn, and so
every war round, is a fresh `GameScreen`/`GameController` (`_play()` pushes a
new screen per turn), and the marker was empty again each time. The briefing
is an OPENING briefing, so it is now anchored in the war state as well: it is
owed only while `war.round == 0` and this side has given no war input yet
(`war.actedSlots`, kept by the server; empty in local play, where the marker
still does the job).

**A foreign war's winter end popped inside your own war.** At a war turn's
start `showRecapAndDecisions` (`widgets/decisions.dart`) renders the whole
recap as the round report — and half the report's event types
(`winterEndsWar`, `warDraw`, `warWon`, `peaceAgreed`, `realmOverrun`) are
PUBLIC, i.e. emitted by every realm's war. An AI-vs-AI war fast-forwarded
into its 20th round while the player was away therefore popped "Der Krieg
musste wegen des hereinbrechenden Winters beendet werden" at the start of the
player's own, still running war. The round report is now filtered to the
player's own war (`roundReportEvents`): by event slot, by `participants`, or
— for the world-level war-end events — by the two sides named in the tally
`summary`. `winterEndsWar` names nobody at all, and a war-end of the player's
OWN war can never reach this branch (the war would have left its rounds
phase), so an unattributable one is by definition somebody else's. Foreign
war news stays in the event feed / recap card, where it belongs.

Tests: `client/test/game_controller_test.dart` (briefing owed once, and only
in round 1 — proven across freshly built controllers) and the new
`client/test/war_round_report_test.dart`.

## 2026-08-24 — War movement: one route planner for both sides (user request)

User report, two halves: *"ich möchte in der Lage sein bei der Bewegung von
Truppen ein Feld auszuwählen was außerhalb der Reichweite liegt — dann soll
die Truppe automatisch so weit laufen wie möglich mit den vorhandenen Zügen
und die beste/kürzeste Route wählen"* and *"die KI-Truppen sind nicht schlau
genug um die Häfen zu benutzen und finden oft auch nicht den besten Weg"*.
Both came from the same place: routing was spread over three half-planners
(the engine's per-step BFS, a client-side sea-route convenience, the AI's own
BFS-plus-greedy loop) and none of them knew what the others did.

**The bug behind "outside the range does nothing".** `applyWarMarch` walked
its steps and then rethrew the out-of-moves `ActionException` whenever it had
collected no events — and a plain step emits none. `applyAction` works on a
copy, so the throw discarded the entire advance: ordering a unit to a tile
further than the round's Züge left it standing where it was, with "Diese
Truppe kann in dieser Runde nicht weiter ziehen!". A march now reports
progress as `WarMarchOutcome.moved` (did the unit change tile) instead of
inferring it from the event list, and only a march that could not move AT ALL
is rejected.

**`WarField` — one search, every answer** (`rules/movement.dart`). A
single-source Dijkstra over the war-march land graph that answers "can I get
there", "how far", "which way do I step" and "what is the whole path". Its
cost is not a plain step count: tiles in `avoid` cost `warPathAvoidPenalty`
(4) extra, which leaves the route the same length while steering it around an
enemy stack that is not the destination — a unit sent to a far tile no longer
blunders into an unordered battle when an equally short way around exists.
`warPathStep` is now a thin convenience over it.

**Approach by walking, not by air.** `closestReachableTile` (the retarget for
a click no path reaches) ranked candidates by Manhattan distance, which names
the wrong shore of a bay and, when every reachable tile is further from the
click by air than the unit already is, gives up entirely — the order was
refused even though a road around existed. It now measures with a second
field rooted at the click (ownership ignored, so a third realm's fields still
show which way it lies); air distance only breaks ties between tiles with no
land connection at all.

**`warSeaEmbark` — harbors as roads.** One sea flood from the destination
finds every usable port at once (mirroring `canNavalTransport` exactly), and
among their coast tiles picks the one with the shortest MARCH.
`WorldMap.navalEmbarkTile` compared as the crow flies and could name a port
on the far side of a mountain-locked coast.

**`marchWarUnit` — THE movement brain** (`actions/apply_military.dart`),
shared by the player's `WarMarch` and the AI's `runAiWarMovement`. It plans
the route, takes a ship when the sea is genuinely faster (no land route at
all, or the land walk both exceeds this round's Züge and is more than
`warSeaRouteAdvantage` = 5 steps longer than the walk to the port — a voyage
spends the whole round, so it must save a full round of marching), walks as
far as the Züge reach, and stops without complaint. Ordering a LAND unit onto
open water is refused up front rather than half-walked to a random shore
(boarding stays the single step onto an adjacent Hafen).

**Consequences.** The client's `_marchToward` is a plain forward of the tap
(~120 lines of duplicated sea routing deleted) — the routing lived in the
client, which is exactly why the AI never used a harbor. The AI's own loop is
gone too; it calls `marchWarUnit` per unit, so AI armies now cross water,
route around battles they were not sent to fight, and — in `_warTarget` — pick
the intruder they can actually MARCH to instead of the one that is nearest by
air across a bay. Tests: `war_movement_2026_08_24_test.dart`.

## 2026-08-24 — Missed war starts: more time, better notice, fewer notifications (user request)

User report: "es gibt noch oft Probleme bei der Vereinbarung von Terminen beim
Krieg — oft verpasst eine Seite den Start und wird dann von der KI
übernommen." The clock was only half the story: the reaction window was short
AND the player was told too little, too late.

**1. Double clock for the opening move.** `_commit` now arms twice
`settings.war_round_timeout` for a side that has not yet acted in this war
(`war.actedSlots`), the normal clock for every later round. That is exactly
the round the no-show rule hands over on, and the one players missed: the
duel starts at an appointment made hours earlier, so the window has to cover
"notice the war has begun", not "make your next move". At most once per side,
so a live duel keeps its pace.

**2. The waiting side is told the appointment is set — nobody else.**
`WAR_START_FIXED` used to go to BOTH combatants. The one whose own submission
fixed the appointment reads the matched time in the confirmation dialog the
moment they tap "confirm", so the push was noise. `_commit` takes an
`actorSlot` (the submitting realm; null on the sweep path, where both sides
are told) and skips it. Keyed on who SUBMITTED rather than on the role: the
attacker usually answers first and is usually the one waiting, but either
side may be.

**3. Who moves first is visible before the war starts.** New
`warFirstActingSlot(state)` (rules/war.dart) exposes what `beginWarRounds`
will pick — the first live side in `warRoundOrder`, i.e. the attacker unless
they delegated. The preparation panel's status line appends it to the agreed
start ("Beginn: 20:00 — du ziehst zuerst") and the warPlan confirmation
dialog does the same, so a player who booked a slot knows whether they have
to be at the device on the dot. It follows every plan revision.

**4. The 15-minute reminder** (`WAR_START_SOON`, `_sendWarStartReminders`)
already shipped with the duel scheduling and is unchanged — only ever sent
for an AGREED start, never the fallback, and never for "sofort" (whose start
already lies in the past, so the reminder window cannot open).

**5. Optional notifications are now switchable (Options ▸
Benachrichtigungen).** More notice is only welcome if the player can turn it
down. Every kind is a `PushKind` string shared with the client
(`push_kinds.dart`); `PushKind.optional` — `war_started`, `war_start_fixed`,
`war_start_soon` — gets one switch each, all ON by default. `your_turn`,
`your_decision` and `match_expiring` are deliberately NOT switchable: muting
them means losing turns, or a whole match, without ever being told. Stored as
an opt-OUT list so a kind added later starts out on; local mirror in
`SettingsService`, authoritative copy on the player record, uploaded by
`OnlineService.syncPushPrefs` on every toggle and again on launch with the
FCM token (a failed upload snackbars — the switch has not taken effect until
the server knows). The gate lives in ONE place, `MatchService._pushTarget`,
and `updatePlayer` refuses to store anything outside `PushKind.optional`, so
no client build can mute an essential push.

## 2026-08-24 — Beliebtheit as the counter-weight to size (user request)

User report: "gegen ein großes Reich anzukommen ist schwierig — wer nicht in
den ersten Kriegsrunden 1–2 Länder einnimmt, holt das größte Reich nie mehr
ein." Two structural causes, both fixed here; the user explicitly scoped the
change to these two and asked for the rest of the ideas to be left alone.

**1. The Züge budget rode on realm size.** `rollMovementPoints` was
`christianEquivalentClass(titleClass) + random(6)`, and the title comes from
the §16.2 prestige score (population + treasury + buildings) — an unbounded,
size-correlated input. A Kaiser expanded at 8–13 tiles a turn while a Ritter
crawled at 1–6, so the biggest realm also grew the fastest. It now reads
`max(movementPointsMinimum, popularity ~/ movementPopularityDivisor) +
random(6)` (1 and 20), title-blind. Popularity is bounded 0–100, so the
ceiling is one every realm can reach. Same roll still feeds the per-unit war
round allowance (`_rollWarMoves` — "the owner's normal movement roll").
`movementClassEquivalent` had no other caller and is gone; the title keeps
§19.2 bankruptcy limits, §17 elections and prestige.

**2. Beliebtheit was a pure risk meter.** It could kill a realm (§19.1
strife, the 2026-08-08 peasant revolt) but being loved bought nothing beyond
`10 × popularity` in a prestige score whose thresholds run to 100,000. New
`moraleFactor(state, slot, defending:)` multiplies a unit's effective
strength in `resolveCombat` by `1 + (popularity − 50)/50 × bonus` —
`combatAttackPopularityBonus` 0.12 for the mover, `combatDefencePopularityBonus`
0.20 for the unit holding the tile (defending your own people is worth more).
Bonus ONLY above 50, never a malus: an unpopular realm losing battles it then
cannot pay for is the same runaway pointed downward. Side A of `resolveCombat`
is the mover at every call site, which is what makes the attack/defence split
work without a new parameter.

**Balance measured, not guessed.** New dev tool
`packages/game_core/tool/balance_sim.dart` runs N seeded all-AI worlds
(1000–1200) and reports the runaway metrics: top realm's land share, land
gini, top/median ratio, whether the year-1100 leader is still #1 at the end,
whether a bottom-half realm closed to 80 % of the top, plus wars/battles/
conquests so a "fix" cannot pass by simply freezing the map. It also prints
the old title-based vs new popularity-based Züge average side by side — the
calibration that keeps the WORLD's expansion tempo roughly where it was.

That calibration mattered: the first cut (`base 1 + pop ~/ 20`, i.e. an
addend rather than a floor) nearly doubled the average budget on schwer
(2.6 → 4.5) and made the runaway WORSE — everyone expanded faster, so the
leader consolidated sooner. With the floor form (avg 3.5) the metrics move
the right way; a morale sweep over 0/0, .06/.10, .12/.20, .20/.32, .30/.45
settled on .12/.20 (bigger bonuses stop helping — they mostly reward
whoever is popular already, which on schwer is the leader). Züge alone
(morale 0/0) is NOT enough: on schwer it is worse than the baseline. Only
the two together move the numbers.

Confirmed over 40 seeds, 1000–1200, baseline → new:

| | mittel | schwer |
|---|---|---|
| top realm's land share | 61.1 % → 55.6 % | 82.9 % → 80.9 % |
| living realms | 7.0 → 7.9 | 2.1 → 2.0 |
| year-1100 leader still #1 | 20 % → 18 % | 66 % → **51 %** |
| a bottom-half realm closed to 80 % | 35 % → **45 %** | 5 % → **15 %** |
| wars / conquests | 1266/17850 → 1109/16316 | 5245/82605 → 5199/80332 |
| games decided (of 40) | 6 → 5 | 22 → 28 |

`movementPopularityDivisor` 20 vs 25 was the last call. 25 keeps schwer's
tempo exactly at the old level (Züge base 2.76 → 2.73) and with it the old
count of decided games (23), but it compresses the popularity term to 2…4
and gives back nearly all of the mittel gain (top share 60.8 %, laggard
35 % — i.e. the baseline). 20 keeps the full 1…5 spread and wins on the two
metrics the user actually reported (leader persistence, catch-up) at BOTH
difficulties; the schwer side effect is that more games reach a conclusion
at all, and more often for a realm that came from behind. Mittel is the
default difficulty, so 20 it is.

Also updated: the tutorial's "Deine Werte" text (Züge now follow the mood,
not the title), "Mein Reich" and the turn report show the morale bonus
(`moraleBonus` in `turn_report.dart`, the same `moraleFactor` the engine
fights with), README tool list. Three probabilistic AI positive-control
tests (`balance_2026_08_08_test.dart`, `ai_difficulty_test.dart`) went from
200 to 3000 seeds: the AI's spontaneous war roll only hits ~1 seed in 60, so
any change that shifts the RNG stream could flake them — this one did.

## 2026-08-24 — Reclaiming a no-show-delegated war side mid-war (user request)

A player who misses an online war's start entirely has their side handed to
the stance autopilot for the rest of the war (`war.autoSlots`, the no-show
rule, 2026-08-08). Until now that handover was one-way: `WarPrepPlan`
explicitly rejects any revision once `WarPhase.rounds` has begun, so there
was no way back once the rounds were running — the reported case being
"missed the opening moves, the AI has been fighting for me ever since, I want
my troops back."

New action `ResumeWarCommand` (`packages/game_core/lib/src/actions/
military_actions.dart`) reverses exactly the no-show handover, for one side,
at any time — the one direction allowed mid-war (a live side still cannot
delegate itself back through this action, only `WarPrepPlan` during
preparation does that). It just removes the slot from `war.autoSlots`;
`warSideIsHuman`/`warActingSlot` pick it up again immediately, including the
round already in progress, since the no-show sweep never actually moves
`war.actingSlot` away from the delegated side — it only routes the AWAIT
around it. Accepted OUT OF TURN by the server like `WarPrepPlan`/
`SetTroopStance` (`backend/lib/src/match_service.dart`), since a delegated
side is never the awaited player while it stays in `autoSlots`.

Client: `GameController.warAutoSlot` (mirrors `warPrepSlot`) finds the
seated/viewing player's own delegated slot during the rounds phase;
`MapViewerScreen` now also mounts `WarPanel` in that case (previously only
during preparation), where a new "Kontrolle übernehmen" banner+button
replaces the (otherwise empty) round controls.

## 2026-08-13 — v0.2.6 review round (fixes)

Review of the whole v0.2.6 branch against `main`. Five findings, all fixed;
regression tests in `packages/game_core/test/bugfix_2026_08_13_review_test.dart`
and `backend/test/match_service_test.dart`.

**Landless giver stayed alive (engine, unwinnable match).** "Felder
übertragen" was not wired into `checkLandLoss`, whose contract lists every
cause of land loss. The capital gate protects nothing once the seat tile is
already in foreign hands, so a realm could give away its last field and live
on as a landless ruler — which blocks `checkWinCondition` forever (exactly
the "zombie realm" the function exists to prevent). `_transferTile` now runs
`checkLandLoss` and, like `_transferRealm`, surfaces a resulting `gameWon`.

**Tax rate stranded in AI hands (engine).** The AI script never sets a tax
rate, so any slot that reached AI control carrying a human's rate kept it
forever: 200 % bled 10 popularity a year with nobody able to lower it, 0 %
collected no taxes at all. Reachable through inheritance, "Reich
übertragen", strife and the merchant/bankruptcy founder. An AI turn now
normalizes the rate to `taxRateDefault`, and `foundReplacementDynasty`
resets it with the rest of the new house's clean start.

**Lazy `List.cast` defeated the war-plan sanitizer (server).**
`MatchService._sanitizeWarPlanTimes` guarded `raw.cast<int>()` with a
try/catch, but a cast view only throws where it is WALKED — outside the
guard, deep in the engine (a 500 instead of a rejected value). The filter
now tests each element (`is int`); `WarPrepPlan.fromJson` casts eagerly so a
malformed typed payload is the 400 it is; the engine's `warPlan` answer
filters its free-form `choice['slots']` the same way.

**Unbounded hand-back retry (client).** `_handBackToLobby`'s `while (true)`
re-fired every 200 ms for the rest of the session if the pop could never
succeed. Bounded to `_handBackAttempts` tries (~1 min).

**Unreachable "skip" on a troop gift (client).** The `troopTransfer` map
pick was armed non-cancellable, so the documented "skip → station at the
capital" branch could not be reached — and since a tile pick also blocks
"Zug beenden", the recipient was stuck until they tapped their own land.
Now cancellable. The troop-transfer target list also greys out realms at
war (mirroring the engine gate) instead of toasting after the tap.

## 2026-08-13 — War preparation: frozen map after the war date, panel slimmed (user report)

Two reports from the online duel flow.

**Frozen map (fix).** After the attacker picked the war start times, the
map stayed under the full-screen action spinner forever. The play screen
hands back to the match view when the turn moves on (`awaitingRemote`),
but the controller listener did that with a ONE-SHOT
`Navigator.maybePop()` and then `return`ed — skipping its own `setState`.
Answering the `warPlan` makes the DEFENDER the awaited seat, and the
"Kriegsbeginn" confirmation dialog is pushed in the same moment:
`maybePop` sees a different top route when it resolves, drops the pop
("something happened in the meantime"), and the guard was already spent —
so the screen neither popped nor ever repainted, leaving the last frame
(painted while the submission was in flight, spinner on top) on screen.
`_GameScreenState._handBackToLobby` now pops only while the screen is the
top-most route and retries every 200 ms until its route left the
navigator; the repaint always runs. Regression test:
`client/test/online_hand_back_test.dart`.

**Preparation panel (UI).** The window stacked three explanatory
paragraphs above its controls — too much text over the map. It now reads
like the round panel: header line (both realms, ⓘ, collapse), ONE
color-coded status banner (agreed start / waiting for X / no common
time / choose your plan), then the controls — command mode + "Zeiten
anpassen" in one row, and the troop-stance list whose toggle is now
labelled with the picked unit. The full explanation moved into the ⓘ
dialog (`war.prepHelpBody`). Long unit names ellipsize inside their chip
instead of overflowing. Test: `client/test/war_prep_panel_test.dart`.

## 2026-08-13 — Tax & balance-nudge popularity fix (user report)

A test game with one realm at 150 % tax and another at 100 % showed the
150 % realm's popularity rising FASTER — the opposite of what the rate is
meant to do. Root cause: the tax effect was correct but tiny (−2/turn at
150 %), while two other per-turn drivers dwarfed it: the §8.4 food step
(±8) and the §8.4 balance nudge, which was +1…3 for a realm producing
both grain and livestock but −1…3 for one producing only a single good. A
fresh start whose cross landed on all-plains was all Kornfeld and drained
−1…3 every turn forever — a hidden, terrain-luck handicap that could
outweigh any tax rate.

**Engine.** Resentment now steps −1 per 10 points above 100 %
(`taxPopularityHighStep` 20 → 10), so the 200 % extreme drops −10/turn
instead of −5: a maximum-tax realm can no longer ride the food step back
to a high mood. The balance nudge is skipped while a realm produces only
one good (either harvest is 0) — a ratio of two goods is undefined when
one side is absent, so no more permanent drain on single-crop realms.
Low-tax goodwill is unchanged.

## 2026-08-13 — "Felder übertragen" multi-select (user request)

Transferring tiles no longer asks per tile. Pick the target realm, then
tap own tiles to toggle them in/out of a batch; the map highlights the
selection and the top banner confirms with "Abbrechen" / "Felder
übertragen" (disabled while empty). Confirm applies one engine
`TransferTile` per selected tile (each still locally undoable).

**Client.** New `GameController` transfer-selection state
(`transferSelection`, `transferTargetSlot`, start/toggle/cancel) rides on
the existing tile-pick plumbing; `_endTilePick` now tears both down so
undo / end-turn / cancel can't leave a half-armed selection. The map
highlights the batch; the per-tile `transferTileConfirm*` strings are
gone, replaced by `transferTilePickHint` (plural) + `transferTileHintCount`.

## 2026-08-13 — "Felder übertragen": dashed contour instead of blue overlay (user request)

The transfer multi-select no longer paints picked tiles with a translucent
blue fill. It now draws a dashed white-on-dark contour around the OUTER
boundary of the selection (`MapGame.outlineSelection`, drawn by a new
`_renderOutlineSelection` pass) — collinear boundary edges are merged into
single dashed segments, so adjacent selected fields share one continuous
border with no interior lines between them, matching the build box frame.
The blue `dragSelectColor = 0xFF1E88E5` override in `game_screen.dart` is
gone.

## 2026-08-13 — "Felder übertragen": long-press + drag box select (user request)

The transfer multi-select now supports the same quick box select as field
cultivation: long-press a tile and drag to select every transferable own
tile inside the box (replacing the selection, one notify per resize). A
new `_DragMode.transfer` joins the shared box-select plumbing; `_reselectBox`
bulk-writes `controller.transferSelection` via a new
`GameController.setTransferSelection`, gated by `_transferSelectable` (own,
not the capital, no troops/ships — the engine's `TransferTile` gates). The
box frame drops on release (the dashed white contour stays); taps still
toggle single tiles, so the two input paths coexist. Hint reworded to
mention both gestures.

## 2026-08-13 — Tax tuning follow-up (user request)

Two tweaks to the §7.1 tax rate:

**Engine.** High taxes now breed resentment a little faster: resentment
steps in −1 popularity per 20 points above 100 % (new
`taxPopularityHighStep`) instead of per 25, so the 200 % extreme drops
−5/turn instead of −4. Low-tax goodwill is unchanged (+1 per 25 below
100 %, still withheld at war / war-weary).

**Client.** The tax sheet's info caption above the slider is gone (user
request) — only the header names the rate. The now-dead `menus.taxesDetail*`
strings were removed alongside `_taxDetail`.

## 2026-08-13 — Review round on v0.2.6 (branch vs. main)

Bug hunt over everything v0.2.6 added (war-start plan revision, win
conditions, "Truppe übertragen", tax rate, "Felder übertragen", release
notes). Fixed:

**Engine.** A unit handed to an AI/free realm VANISHED: `applyTransferTroop`
removed it from the sender at once but delivered it through a
`troopTransfer` pending decision — decisions exist for human dynasties
only (the turn pipeline drops every one addressed to an AI, and no AI
driver answers them). A non-human recipient now takes delivery at its
capital in the same action. — The recipient of a garrison-counted unit
never QUARTERED it, so `Realm.armySize` (derived from the units) drifted
permanently away from the per-town `garrison` fields it must mirror;
both delivery paths now go through `quarterTransferredTroop`, which
quarters the men and cuts what the recipient cannot house (§8.3, like
`normalizeTowns`). — The mid-war gate only looked at the SENDER, so a
bystander could funnel fresh units into a running duel; it now covers
both sides, like `TransferRealm`/`TransferTile`. — A `WarPrepPlan` left
a still-open `warPlan` prompt pending, so the preparation deadline
force-delegated a side that had just declared itself live;
`setWarPrepPlan` consumes the prompt. — Delegating discarded the side's
proposed times, so a plain Auto→Live toggle in the war panel (which
sends no `slots`) destroyed the appointment the two had agreed on; the
offer is kept and `recomputeWarStart` keeps ignoring it while delegated.

**Backend.** Withdrawing an appointment that lay beyond the window's
fallback armed a deadline HOURS in the past — the next sweep started the
duel at once, ambushing the side that had not revised; a stale deadline
now buys one war round's grace ("sofort", the current hour, stays
immediate). — The old-build fallback reconstruction keyed on the
POST-action appointment, so the very commit that withdrew an agreement
persisted the abandoned instant as the window's fallback and no later
revision could undo it; it keys on the previous state now. — Proposed
start times are range-checked at the API boundary (now − 2 h … now +
48 h): an absurd epoch made `DateTime.fromMillisecondsSinceEpoch` throw
in `_commit` and every later sweep of that match with it.

**Client.** The received-troop dialog listed only the first 100 owned
tiles as a coordinate list (a mid-game realm owns far more) and was
inescapable when the list was empty — it now uses the same map pick as
the seat relocation. — The "Was ist neu?" modal greeted FRESH installs
with release notes for changes they had never seen; a first launch (no
settings file AND no saves) is marked seen silently. — `WarPrepPlan`
submissions had no error handling, so a window closing under the
player's finger threw out of an async callback; they toast like every
other action. — The tax caption promised "+N Beliebtheit pro Jahr" at
rates below 100 even while at war, where the engine withholds the
goodwill entirely. — The per-turn tax popularity swing was written into
the `turnUpkeep` payload but never rendered; the turn report shows it. —
Janitscharen are greyed out in the transfer entry (§18.4, the engine
rejects them) and the tax slider's header carries its percent sign.

## 2026-08-13 — "What's new" release-notes modal (user request)

After an app update the home screen shows a "Was ist neu?" modal with
the release notes of the running version, once per version. The
last-seen version is stored in `settings.json` (`SettingsService
.lastSeenWhatsNewVersion` / `markWhatsNewSeen`) and the version is
marked seen only after the dialog closes, so a crash while it is open
re-shows it next launch.

**Mechanic:** `client/lib/release_notes.dart` holds a catalog of
`ReleaseNote` entries (newest first); each maps a version to a list of
`tr()` keys whose text lives in
`client/lib/l10n/parts/whatsnew_strings.dart` (de/en). The home screen
checks on launch whether `releaseNotesFor(appVersion)` exists and the
stored last-seen version differs, then shows `widgets/whats_new_dialog.dart`
and records the version. Releasing a new version therefore means: bump
`appVersion`, append a `ReleaseNote` + its `whatsnew.<version>.<i>` keys in
the same change (a test guards that the running version always has notes).
Old entries are never re-shown — only the latest one is ever displayed.

## 2026-08-13 — Adjustable tax rate (user request)

New Handel-menu control to raise and lower taxes (§7.1). The default is
the current value — 100% reproduces the original formula `[pop, 2×pop)`,
so existing games (and foreign realms, whose rate is hidden) behave
exactly as before.

**Mechanic:** a new additive `Realm.taxRate` (percent, clamped
0–200, UI steps in 10; never below 0). Each upkeep the tax yield scales
linearly with the rate and the people react to the burden:
`(100 − rate) ~/ 25` popularity per turn — higher taxes collect more but
cost popularity, lower taxes collect less and buy goodwill. The goodwill
from low taxes is withheld entirely while the realm is at war or
war-weary (`recentWars > 0`), so a war's popularity cost can never be
bought back with low taxes (the mood still sinks).

The rate change itself is a quiet, free, repeatable `SetTaxRate` action
(no event — like `AdjustGuards`) that governs the NEXT upkeep, since taxes
are collected at turn start. AI realms never change the rate, so the
full-AI smoke tests stay green. Tests in `tax_rate_test.dart`.

## 2026-08-09 — Online war scheduling becomes revisable (user request, v0.2.6)

The war-start plan used to be a ONE-SHOT answer: whatever a player ticked
in the `warPlan` dialog stood until the duel began. Three consequences, all
reported as annoyances — you could not switch to manual control after
delegating in a hurry, two players whose offered hours missed each other
had no way to converge (they simply waited out the fallback deadline), and
the time picker showed nothing about the opponent, so widening the offer
was guesswork.

**New `WarPrepPlan` action** (game_core) — same payload as the decision
answer (`auto`, `slots`), re-submittable as often as wanted while
`WarPhase.preparation` runs, by either combatant and OUT OF TURN (server:
next to the existing `SetTroopStance` allowance; client: also through the
read-only map viewer). `setWarPrepPlan` + `recomputeWarStart`
(rules/war.dart) are now the single place where both the decision answer
and the revision record a plan.

**Two guards against the obvious abuse/foot-guns:**
- an AGREED instant is never cleared by a LATER delegation, and
  `resolveWarPreparation` keeps waiting for it instead of applying the
  one-live-side early start — otherwise delegating after the appointment
  was fixed would start the duel "now" and the live opponent, who planned
  for the slot, would miss their own war;
- withdrawing an agreement falls back to `match.war_prep_fallback_deadline`
  (the window's FIXED declaration deadline, new additive match field), not
  to a fresh full turn timer — a pair could otherwise postpone forever.

**Transparency:** new `ActiveWar.planAnsweredSlots` (additive; derived for
old saves from `autoSlots`/`planSlots`) plus the existing `planSlots` are
now explicitly kept for the two COMBATANTS in `visibleStateFor` and
cleared for bystanders. The time picker flags the hours the opponent
accepted (and says when they have not chosen yet); the war panel names why
there is no appointment — "X hat noch nicht gewählt" vs. "noch kein
gemeinsamer Termin". The panel's old static "Wahl getroffen" line became a
live/autopilot segmented button plus "Zeiten anpassen".

`_commit` re-arms `turn_deadline` on every change of the agreed instant and
re-sends `WAR_START_FIXED` to both sides then (only on a real change, so
fiddling spams nobody).

## 2026-08-08 — Review round on the v0.2.5 branch + player-readable server rejections

Findings of a full branch review (main…v0.2.5), all fixed the same day:

**1. The AI recovery grace shielded aggressors.** It keyed on
`lastWarYear`, which `startWar` stamps on BOTH sides — so declaring a
cheap war every other year bought permanent immunity from (non-desperate)
AI attack. New `Realm.lastDefendedYear` (additive JSON field), stamped on
the ATTACKED side only; `_pickWarTarget` now keys its grace on that. A
realm that chose its wars is fair game; the weariness decay still counts
defended years via `lastWarYear`, unchanged.

**2. `foundReplacementDynasty` half-reset war history.** It cleared
`recentWars`/`peaceYears` but kept `lastWarYear`, `lastDefendedYear` and
the truce map — now all cleared: a new house answers for none of the old
one's wars. (The pretender COUP keeps the realm's truces: same realm,
same wars, only the ruler changed.)

**3. Android misread "host unreachable" as "server refuses".** The
errno mapping in `api_client.dart` lacked Linux EHOSTUNREACH (113) —
Android players with no route to the host were told the server was down.

**4. `ApiError.isOffline` overpromised.** Its doc claimed "the request
never reached the server, retrying is safe" — untrue for timeouts and
proxied 5xx. Re-documented as a display classification that must never
gate an automatic re-submit.

**5. Home screen could pin a stale error.** The generic catch in
`_reloadOnlineMatches` left the previous `ApiError` on screen; it now
clears it.

**6. Server rejections in plain language (user request).** The API sent
raw developer English ("not your turn", "match is full") which the client
shows verbatim. `ApiException` now carries a key into a new de/en catalog
(`backend/lib/src/api_messages.dart`) of non-technical messages ("Du bist
gerade nicht am Zug. Sobald du an der Reihe bist, bekommst du eine
Benachrichtigung."); the API layer formats it per request from the
`Accept-Language` header the app now sends on every call (no global
locale state → no cross-request races; no header → German, like ≤0.2.4
clients). Engine rule rejections (already localized via `messageLocale`)
pass through the catalog untouched. The 426 update-required text moved
into the catalog (was hardcoded German). Client side, a rejection's tile
heading is now "Meldung vom Server" instead of "Serverfehler (403)".

Also verified during the review (no change needed): the `_commit`
deadlock guard cannot misfire during war preparation — a no-timer match
starts a fully-answered duel in-request (`waitWhenAllManual` is false
without a turn timer), and every other prep state carries a deadline or
an awaited player.

## 2026-08-08 — War balance: freed defender, post-war truce, war weariness that bites, peasant revolts, world-scaled plague

User report from a hot-seat round: attacked five years running, never able
to act; games decided around year 1020, so the Reformation, the Ottomans
and the plague never happen and "the intrigue and the historical texture —
what made this game special — are gone; it feels like any other strategy
game". The report was right on all three counts, and the causes were all
in the code:

**1. Being attacked burned your own war for the year.** `startWar` set
`warThisYear` on BOTH sides, and the flag only resets at the year
rollover — so a defender could not declare war on anyone for the rest of
the year, although they never chose that war. §11.1 ("Sie haben dieses
Jahr schon einmal Krieg geführt !") reads as a cap on what a ruler
STARTS, and every other cost of war here is already aggressor-only
(popularity penalty, `recentWars`). Now only the attacker spends the
year's war. The weariness decay in `_startRound` keyed off that same flag,
so it now reads `lastWarYear` instead — "war-free" still means the realm
saw no war at all, defending included, exactly as before.

**2. Nothing stopped the same victim being farmed.** New `truceYears` = 1:
every war teardown (ruler capture, white peace, winter draw, settled
claim — all four now go through the single `_clearWar`) writes a
symmetric `Realm.truceUntilYear` entry, and `declareWarBlocker` bars the
pair until it expires (new `truceActive` message; the client's war-target
list greys the neighbour with that reason instead of failing after the
confirmation dialog). Because the AI picks the WEAKEST neighbour, a
beaten-down realm was also every OTHER neighbour's preferred target — so
`_pickWarTarget` additionally skips realms with `lastWarYear >= year - 1`
(new field, set on both combatants) unless the AI is boxed in (§20.4).

**3. War cost nothing at home** — the heart of the report ("in the old
game, playing expansively gave me constant revolutions; here I never had
one, not even Luca who warred every single turn"). Two causes:

  - The −5 × (`recentWars` + 1) declaration penalty was healed away almost
    at once: the §8.4 food satisfaction pulls a well-fed realm back toward
    100 by up to 8 points a turn. Now weariness also CAPS recovery —
    `warWearinessCeiling` = `100 − 10 × recentWars`, floor 30 — applied to
    the food target (so a realm above it drifts down in the same bounded
    steps, no jarring clamp) and to the balance nudge. And it decays only
    every SECOND war-free year (`wearinessDecayYears`, counted in the new
    `Realm.peaceYears`), instead of every one.
  - §19.1's coup needs a rival BRANCH (dynasty > 3 members), so a young or
    thinned house could sit at popularity 5 forever with no consequence at
    all. New fallback: a **peasant revolt** (`_peasantRevolt`) — 20 % of
    the army deserts, the biggest town loses 10 % of its people, 10 % of a
    positive treasury is looted, then the mood vents to 30 (above the
    strife line, so it recurs while the cause persists instead of
    spiralling per turn). It never changes who rules. Public
    `peasantRevolt` event with a popup for the realm it hits. A pretender
    who does take over — and any replacement house — starts with
    `recentWars` cleared, or the inherited ceiling would drag the fresh
    ruler straight back under the line.

  Measured (10 seeds × 100 years, slot 1 declaring war every year it may,
  everyone else on the normal script): the warmonger sees a revolt or coup
  every ~2–4 years and averages popularity 42–49; every other realm
  averages 85 and is essentially never touched. Peaceful play is
  unaffected — the cost lands only on the ruler who chose it.

**4. The plague could not fire on a small map.** §18.2's flat 150/250
person thresholds assume a full 30-realm world; a Klein world of 12
realms never holds that many people. `diseaseThreshold` is now
`max(60, 5 × living realms)` (upper bound 5/3 × that, as before) — 30
realms still yield the original 150/250.

**Tried and reverted the same day:** lowering the settlement claim cap
from 50–80 % to 25–45 % (with a 2,000 whole-realm threshold) to slow
conquest down. The user's call, and the right one: the pace of a game
belongs to the INTERNAL cost of warring, not to making won wars pay less.
`warClaimShareMin`/`Max`/`smallRealmValue` survive as named constants at
their original values.

Tests: `balance_2026_08_08_test.dart` (AI recovery grace with positive
control, the weariness ceiling and its decay, the peasant revolt incl. the
coup-instead control and the negative-treasury guard, scaled outbreak
thresholds); the truce and the freed defender slot in `war_test.dart`. No
schema bump (all three new fields are additive with defaults);
`appVersion` deliberately untouched.

## 2026-08-08 — Online war fixes (stuck duel, delegated autopilot), connection errors, map focus

Four user reports from a live online game.

**1. A duel neither player attended blocked the match for ~20 days, and a
fully delegated war froze it forever.** The no-show rule (`_sweepMatch`)
was gated on `_warIsHumanVsHuman`, which turns false as soon as ONE side
has been handed to the autopilot — so only the FIRST absentee was ever
delegated. The second one kept the full turn clock for every remaining
round: 20 rounds × 24 h, with the whole match blocked behind it (a running
war blocks every normal turn). The gate is now `_warIsHumanDuel` (both
combatants are human SEATS, regardless of delegation). Worse, once BOTH
sides sit on the autopilot the war awaits nobody, so `_commit` armed no
deadline at all and the match was dead for good — the sweep only ever
looks at expired deadlines. New in game_core: `warIsUnattended` +
`fastForwardUnattendedWar` (the former private `_fastForwardAiWar`, now
also covering a war delegated while still in preparation); the match
service runs the guard in `_resumeAfterWarIfOver`, `_commit` refuses to
leave an active war without a deadline (1-minute retry), `sweepExpired`
isolates per-match failures (one unsweepable match used to abort the
whole run, silently stopping every other match's clock) and the new
`_sweepFrozenMatches` pass revives matches that already entered the frozen
state on an older build — **the running game repairs itself on the next
sweep after deploying this.**

**2. "Krieg startet um 20:00" shown at 20:40.** Not wrong, just unreadable:
the first offered slot is "sofort" = the top of the answering side's
CURRENT hour, so an agreement on it is in the past by construction (the
server fires it on its next sweep, within a minute). `formatWarStartTime`
now returns "jeden Moment" / "any moment now" for an instant that has
passed — war panel, match screen, lobby and home-screen lists all read
from it.

**3. "Die KI hat den Krieg für mich geführt und gewonnen — trotzdem keine
Gebietsänderung."** Root cause: `Troop.stance` defaults to *hold position*
and the stance is exactly what governs a side fought by the autopilot. An
ATTACKER who handed the war to the computer without setting a single unit
left its whole army standing at home for all 20 rounds — zero battles,
zero ground held, a guaranteed `warDraw` at winter (verified: every seed
ended 0/0). `startWar` now issues starting ORDERS — the aggressor's units
on *attack*, the defender's on *hold position*; both sides still re-order
every unit individually during the preparation window. (The two other
no-territory endings are by design and unchanged: a mutual `peaceAgreed`
is a white peace at status quo ante, and a points win whose loser holds no
tile bordering the winner pays the whole claim out in cash.)
**Rules change — needs an `appVersion` bump before deploying** (not
bumped here).

**4. Connection errors.** `ApiClient` classified every transport failure
into one hardcoded German `Server nicht erreichbar: SocketException …`.
Now: an `ApiFailure` enum (offline / unknownHost / refused / timeout / tls
/ badResponse / server), a 20 s end-to-end request timeout (a reachable
but dead host left the UI spinning forever), localized de/en messages that
name the likely cause AND what to do, and a shared `ConnectionErrorTile`
(offline heading + retry button) in the lobby, the match screen and — new
— the home screen, where a failed refresh used to be swallowed and read
exactly like "you have no online games".

**5. Map follows the war list.** Picking an army from the war panel's chip
list (preparation window and the round details sheet) now centers the map
on it (`MapGame.focusOnTile`, `GameController.selectWarUnit(focusMap:)`,
wired in the game screen and the read-only map viewer). Zooms in to 1.2 if
further out, never zooms out. Taps on the MAP deliberately do not move the
camera — the unit is already under the finger.

463 core + 48 client + 68 backend tests green.

## 2026-07-29 — Matchmaking rooms: server-hosted lobbies without a room code

Joining an online game required knowing somebody's room code (or finding a
player-hosted public game). The server now permanently hosts three open
matches — **Blitz** (klein, 4 seats, 12 h/turn, 5 min war), **Standard**
(mittel, 6 seats, 24 h/10 min) and **Kaiserreich** (gross, 10 seats,
24 h/10 min) — configuration and names chosen by the user. Details in
ARCHITECTURE.md "Matchmaking rooms"; the shape of the decision:

- **Exactly one open room per template.** With a small player base, several
  open rooms of the same kind are the classic matchmaking death: every one
  sits at 1/4 and none ever fills. A started room is replaced immediately
  (`ensureTemplateMatches`), so the lobby always shows exactly one of each.
- **Start guarantee instead of a seat requirement.** Full ⇒ start; otherwise
  the room starts 24 h after the 3rd/4th/6th player joined, with the empty
  seats staying AI. Without it the 10-seat room would never start.
- **No host.** A room has no creator: nobody starts it by hand, and leaving
  frees only the seat (an ordinary waiting match still dies with its
  creator). The first seat inherits the kick right once the game runs.
- **Open point (raised, deliberately not implemented):** the fallback timer
  only arms at the 3rd/4th/6th player, so a room that never gets past 2
  players never starts on its own. The 7-day waiting retention is the only
  release valve — it deletes such a room and `ensureTemplateMatches` opens a
  fresh one. A second, longer fallback (e.g. "≥2 players ⇒ start after 48 h")
  would close it properly.

## 2026-07-29 — Review of the public-rooms commit (e507ba1): two server fixes

Requested review of "Add advanced game settings, public/private online
rooms, idle-player kick" against the current tree. Two real flaws, both
server-side; kick flow, idle-turn bookkeeping, succession option and the
client lobby held up.

1. **Public discovery list advertised full rooms.** `publicMatches()`
   returned every waiting public match regardless of seats; a tap on a
   full room could only produce joinMatch's "match is full" error. New
   `seatCapFor(settings)` (= min(realmCount, 16), the exact joinMatch
   cap, now shared) filters full rooms out of the list; they reappear
   when a seat frees up.
2. **Unvalidated wire settings could 500 — and permanently block — a
   match start.** The commit forwarded `reformation_year` /
   `ottoman_year` / `war_start_year` from the request body into
   `GameSetup`, which THROWS below `minEventYear` — an out-of-range
   value (doctored client; the app validates client-side) made every
   `POST /start` a 500 with no way out. `_start` now floors the years
   like `realmCountFor` floors the realm count. Same boundary hardening
   for the timers: `turn_timeout_hours` / `war_round_timeout` ≤ 0 would
   arm every deadline already expired (the sweep then auto-plays the
   whole match); `MatchSettings.fromJson` floors them to 1 h / 60 s.

No gameplay/rule change (degenerate inputs only) ⇒ no appVersion bump.
Noted, deliberately unfixed: a kicked player's open match screen shows
the raw 403 "player is not part of this match" instead of a friendly
"you were removed" (same for leave from another device); the kick
button repeats on each row of a multi-realm seat; the client mirrors
the kick threshold 3 as a literal.

## 2026-07-28 — HUD split: realm identity over the map, actions in the row

User report: "Anno 1400 — Mecklenburg" in the bottom status row was cut
off on nearly every phone, and undo/leave sat awkwardly between the
text and "Zug beenden". Root cause: four elements shared ~360 dp, and
the same information existed twice (year in the floating vitals chip
AND the status row) with three entry points to "Mein Reich".

Layout chosen (of four proposed): realm identity and numbers move out
of the status row and float over the map, where a widget sizes itself
and therefore cannot truncate. First attempt put both in ONE card top
right — rejected same day: a 13-character realm name dragged the whole
column of numbers out to its width. Final split into two overlays:
`_realmChip` top LEFT (color dot + name; the name grows against free
map, capped at 45 % of the screen as a never-reached safety net) and
`_resourceChip` top RIGHT (year, Taler, Züge, Beliebtheit — its width
is set by 4-digit numbers, never by text). The vitals card is no
longer hidden during a war; it drops to the year alone
(`vitals: false`), since the docked war panel owns the numbers but the
year must stay on screen. `_statusRow` keeps only actions: leave-game
left, undo and end turn grouped right. New key `game.anno` =
"Anno {year}" (de/en); `game.annoRealm` remains for the "Mein Reich"
dialog title. Tutorial step `tut.statsBody` rewritten for the new
positions. Test `game_hud_test.dart` boots the screen at 360 × 740
with the long realm name "Mecklenburg" and asserts
`didExceedMaxLines == false` for name and year (verified to fail when
the name box is narrowed) plus that the two overlays do not meet —
conservatively, since the test font is 1 em per glyph and makes every
label ~1.8× its real width.

## 2026-07-28 — Espionage mission ladder: daggers are a gamble, guards shield

Follow-up to the per-round assassination cap below. Measured odds (Monte
Carlo over the real rolls, full 30-agent squad): Militärspionage 90 %,
Attentat 68 % on an open court and still 52 % against 50 Leibwachen —
i.e. killing a ruler was nearly as safe as counting his tents, and the
5,000 T bodyguard bought 16 points. New: 53 % / 36 %.

Rework (`rules/espionage.dart`, all rolls moved onto one 0–99 scale):
an explicit three-rung ladder documented at the top of the file.
Wirtschaftsspionage (market/tax gossip) stays near-certain with a full
squad; Militärspionage keeps its curve exactly (`30 + 4 × survivors`,
capped at `militaryIntelMaxChance = 90` — the old `nextInt(50) <
min(45, 15 + 2s)` doubled); the Attentat drops to `6 + 2 × survivors`,
capped by `assassinationCeiling(guardLevel)` =
`assassinationMaxChance (60) − guardLevel ~/ 5`. Resulting rates with a
full squad: 53 % unguarded, 42 % at 15 guards, 36 % at the guard cap;
20 agents 36 %/27 %, a 5-agent plot ~11 %. (First cut on the same day
was harsher — 45 % ceiling, −½ point per guard, i.e. 39 %/17 %; raised
on user feedback: a full squad must stay a real threat even against a
maxed Leibwache, ~35 % there.) Guards keep most of their weight where
it is natural — catching agents on the way in. The AI is unaffected in
code (it sends 3–20 agents rarely). The confirm dialog now states the
gamble up front (`menus.assassinRisk`, de/en) — poor odds, the target's
Leibwache lowers them further, a caught agent names the sponsor
publicly. Test: `war_test.dart` "mission ladder: spying beats daggers,
guards shield the ruler" pins the order and the bands; deviation row in
PROJECT_REQUIREMENTS.md.

## 2026-07-28 — One assassination per target realm per round

User report: a player could send assassins at the SAME realm several
times in one turn, which sidestepped the 30-agent mission cap
(`maxAgentsPerMission`) entirely — `queueAssassination` merged repeated
orders from the same sponsor into one order, so 3 × 30 agents resolved
as a single 90-agent squad.

Fix (`[DESIGNED]`, §13.3): new additive per-turn flag
`Realm.assassinatedThisTurnSlots` (cleared in `_beginTurn` with the
other per-turn flags). `applyOrderAssassination` refuses a second order
against a realm already targeted this turn (`assassinsAlreadySent`,
de/en) BEFORE charging the treasury; different targets in the same turn
and different sponsors against the same target stay allowed. The
espionage menu greys the already-targeted realms out
(`menus.assassinAlready`). The AI dispatches at most one squad per turn
anyway, so it is unaffected. `queueAssassination`'s merge branch is now
only a safety net. Test: `war_test.dart` "only one assassination per
target realm per round" (rejected order is free, next turn allowed
again).

## 2026-07-28 — Ottoman invasion reworked: Janissaries serve no new master

User report: a player "suddenly had a troop of 1,000 men at level 50 he
never created" (in a game with the Ottoman year set to 2040). Root
cause: the §18.4 Ottoman invasion spawned "Die Janitscharen" (1,000
men, quality 50) in the invaded realm — and that army reached human
hands either directly (the event fell back to a human realm when no AI
realm with towns existed) or years later, because troops travel with
realms through inheritance (`dynastyExtinct` windfall, §15.4 spouse
path) and merge/transfer. The feed line ("Eine riesige Reiterhorde
dringt in das Reich ein!") named neither the realm nor the troop, so
the army looked like corruption. It was also badly out of balance:
never scaled with the Kartengröße worlds, and unbeatable in the field
under the quality-beats-mass combat model.

Rework (`_maybeOttomanInvasion`; deviation row in
PROJECT_REQUIREMENTS.md): only an **AI** realm converts — no AI
candidate → the event is skipped (Islam still unlocks via the §15.2
year gates). The guard still garrisons the renamed capital but is
scaled (2× the living realms' average standing army, clamped 200–1,000)
at quality 10 (`TroopQuality.janitscharenGuard`; the legacy
`janitscharen = 50` stays for combat math and old saves). New additive
`Troop.janissary` flag + `disbandJanissaries` (rules/troops.dart): the
guard disbands with full garrison/marker bookkeeping and a public
`janissariesDisbanded` event whenever its realm passes to another house
— hooks in cross-dynasty succession and windfall inheritance
(`handleDeath`), ruler-aliasing extinction, `foundReplacementDynasty`
and `mergeRealms` (covers "Reich übertragen"); war annexation already
clears the loser's troops. `canMergeTroops` refuses to mix the flag
away. Old saves' original 1,000-man troop deliberately stays unflagged
— whoever holds it keeps it; only new spawns are loyalty-bound.
`ev.ottomanInvasion` now names the realm and the guard's size. Tests:
scaled-spawn assertions, never-hits-a-human, and four loyalty tests
(merge / replacement / windfall disband, same-house succession keeps)
in `events_test.dart`; 457 core + 41 client + 56 backend tests green.

## 2026-07-27 — Server match retention (daily `sweepStale`)

Stale matches lived forever: a finished match was only deleted once
EVERY seat dismissed it, abandoned waiting lobbies never expired, and a
timer-less active match whose humans all went silent sat in the store
indefinitely (matches WITH a timer keep advancing via the minute sweep;
a game whose humans are all dead ends as `humansDefeated` → `finished`,
so it was already covered by the finished path). New daily retention
sweep (`MatchService.sweepStale`, also run at server start), keyed off
`updated_at`: finished deleted after 30 days (the result stays in the
players' lists that long), waiting after 7 days, silent active matches
warned with a `MATCH_EXPIRING` push at 351 days and deleted ≥ 14 days
after the warning and ≥ 365 days after the last activity — any activity
clears the pending warning (additive `expiry_warned_at` on the match
record dedups the push). `GameStore.allMatches` exposed for the scan.
Constants in `match_service.dart`; ARCHITECTURE.md "Retention". 5 new
service tests, 56 backend tests green.

## 2026-07-27 — Review round on the 0.2.3 changes (3 fixes)

Bug hunt over the four features below found three follow-up flaws:

- **Foreign realms lost their chosen color in every filtered view.**
  `_redactRealm` (`visibility/visible_state.dart`) rebuilds a foreign
  realm field-by-field and dropped `colorArgb` — and BOTH the local
  hot-seat map and the server's match view render through
  `visibleStateFor`, so every OTHER player's picked color silently fell
  back to the slot default (only your own realm showed its color). Fix:
  the redaction keeps `colorArgb` — it is public display identity like
  the title, not hidden information. Test in `visibility_test.dart`.
- **Local drag-annex of the loser's last tile froze the game.** The new
  `_finishIfLoserLandless` ends the war inside `SettlementAnnexMany`, but
  the client's `_annexSelection` (war_panel) still assumed the settlement
  stays open: it never resumed the paused AI advance (`endWarRound`) nor
  showed the treaty report/decisions — the same parked-turn symptom the
  engine fix cured online (the server resumes in `_resumeAfterWarIfOver`;
  the local session has no such hook). Fix: `_annexSelection` mirrors
  `_takeAllLand`'s war-over tail when `activeWar` is null after the annex.
- **A lone-army AI could declare an unwinnable war.** With the home guard
  now pinning even a realm's ONLY unit to the seat, an AI attacker with
  one army would start a war in which its single unit never marches — the
  human defender farms plunder/occupation score unopposed for 21 rounds.
  Fix: the §20.8 declaration additionally requires ≥ 2 units (guard +
  field army); tests incl. a positive control in `ai_difficulty_test.dart`.

## 2026-07-27 — War end on full annexation, AI home guard, realm colors, death causes (app 0.2.3)

Four user reports/requests in one round:

- **Bug: online war vs AI never ended after annexing everything.** A
  settlement-phase annex (`SettlementAnnex`/`SettlementAnnexMany` — the
  drag-and-drop path) transferred tiles but never checked whether the
  loser was landless, so `state.activeWar` stayed open and the server's
  `_resumeAfterWarIfOver` never fired — the parked AI turn waited forever.
  Fix: `_finishIfLoserLandless` in `apply_military.dart` auto-runs
  `finishSettlement` the moment the loser's tile count hits zero (which
  vacates the realm via `checkLandLoss`/`realmOverrun`). Both annex
  actions now take `rng` for the seat repair inside `finishSettlement`.
- **AI war movement: the home guard mans the seat.** `runAiWarMovement`
  previously (a) skipped the guard reservation for one-unit realms — the
  lone army marched out and the player could win by walking onto the empty
  Hauptsitz — and (b) never moved a displaced guard back. Now every AI
  side reserves the unit nearest the capital (a lone unit IS the guard)
  and that guard actively marches onto the seat tile and holds it.
  Exception: once the enemy has no troops left the guard is released for
  the v7 counter-march (a troopless enemy cannot take the seat).
- **Realm colors are player-choosable at setup** (local + online). New
  additive state field `Realm.colorArgb` (null = the old slot-derived
  HSL default; no schema bump), threaded `HumanPlayerSetup.color` →
  `newGame`. Client: swatch picker in the shared `EmpireCard`
  (`RealmPalette.setupChoices`, 12 curated colors + "Automatisch"),
  `RealmPalette.colorFor(slot, state:)` override, all map/badge/avatar
  call sites pass the state. Online: `'color'` in the per-seat
  `setupJson`, stored on `MatchPlayer`; `openSlots` returns
  `taken_colors` so joiners see claimed swatches greyed out; a duplicate
  pick in a race silently falls back to the default (never a 400).
- **Age-appropriate death causes.** The §15.1 natural-death event always
  said `cause: 'age'` ("Altersschwäche") — even for a child. New
  `naturalDeathCause(age, rng)` in `rules/dynasty.dart`: under 16 a
  childhood disease (Pocken/Masern/Ruhr/Fieber), under 50 an adult cause
  (Pest/Typhus/Schwindsucht/Blutvergiftung/Jagdunfall), from 50 on
  'age' — still mixed 1:3 with adult causes. Client `_diseaseNamesEn`
  extended for the new stored-German cause strings.

## 2026-07-24 — Box select replaces paint select (user request, app 0.2.2)

Reworked both map multi-selects (field cultivation, settlement annexation)
from "toggle a mode, then paint tiles under the finger" to a long-press box:

- **Long-press activates.** Holding an eligible tile (~0.3 s, Flame's
  `onLongTapDown`) anchors the selection box — field mode enters itself on
  the press (the bottom-left "Felder" toggle button is gone, and with it
  `game.fieldModeShort`); annex mode was already armed by the settlement
  phase. Haptic tick on anchor; the accompanying tap-up is swallowed so no
  tile sheet opens on release.
- **Drag sizes a box.** While an anchor is set, a one-finger drag moves the
  opposite corner (`MapGame.boxAnchor`/`boxCorner`, clamped to the map);
  the selection is recomputed as every eligible tile inside the rectangle.
  Two-finger pinch still zooms/pans; without an anchor one-finger drags pan
  normally again (annex mode no longer hijacks the pan). A later
  long-press re-anchors a fresh box; taps still fine-tune single tiles.
- **Dashed frame.** The dragged box is outlined with a dashed line
  (`_drawDashedRect` — Canvas has no native dash); selected tiles keep the
  translucent fill. After a committed annex turns the anchor into own land,
  the frame is dropped (`_syncDragMode`).
- Plumbing: `MapGame.onLongPressTile`/`onBoxDrag` replace `onDragPaint` +
  `dragSelectMode`; `GameController.setSettlementSelection` bulk-replaces
  the annex selection with one notify per resize. Hint strings reworded.
- **Anchor anywhere (same day).** The field-mode long-press no longer
  requires a buildable tile: a box can be started on ANY tile (a far
  corner, a built tile) and dragged across the realm — only buildable
  tiles inside select, and releasing a box that reaches none simply drops
  the selection instead of opening the sheet. `_fieldSelectable` removed
  (its logic lives in `_fieldTilesInBox`). Gesture-level widget tests in
  `map_box_select_test.dart` (MapGame hooks + full GameScreen flow to the
  opened sheet, incl. the empty-release drop).
- **Simplified to the normal build sheet (same day).** The custom docked
  Kornfeld/Weide panel is gone: releasing the finger after sizing the box
  (or right after the anchoring long-press) opens the SAME bottom sheet as
  a single-tile tap (`showFieldBatchSheet` in tile_sheet.dart) with
  "Kornfeld ×N — N·100 T" rows from the engine plan; dismissing keeps the
  selection for resizing. Any tap on the map while the selection stands
  exits field mode (no more per-tile tap toggling). New
  `MapGame.onBoxDragEnd` (fires on scale-end of a box drag or the
  swallowed tap-up of a no-drag long-press — never on pinch end); strings
  `fieldSelectHint`/`fieldSelectCount`/`fieldBuildOption`/`fieldBuildNone`
  replaced by `fieldSheetTitle`.
- **Claim chains reach into free land (bugfix, same day).** The box only
  offered unowned tiles DIRECTLY bordering own territory, although the
  engine claims each built border tile — a batch can walk outward. New
  engine planner `planFieldCultivation(state, slot, selected, building)`
  (apply_action.dart, tested): dry-runs the batch as a border-outward wave
  per `_tryBuildField` (terrain per type, claim chains, budget) and returns
  the exact build order; the client selects box tiles connected through
  the selection (wave), shows plan-length button counts, and dispatches
  the plan — so "baut N" is precisely what builds, and a Kornfeld chain
  broken by a Berg mid-way is priced honestly. Tap fine-tune may also add
  a free tile adjacent to the selection (chain-reachable).

## 2026-07-24 — War march approaches unreachable clicks (app 0.2.2)

Tapping a march target no land path can reach (an island, third-realm
land, a pocket walled off by water) no longer toasts "impassable" — the
unit now marches as far as possible toward the click. `[DESIGNED, user
request]`

- Engine: new `closestReachableTile(map, x, y, tx, ty, allowedOwners)` in
  `rules/movement.dart` — BFS over the same passable land graph as
  `warPathStep`, returns the reachable tile nearest (Manhattan) the
  target, ties to the fewest steps, null when the start is already
  optimal. `applyWarMarch` retargets an unreachable LAND click to it and
  throws `impassable` only when there is nowhere nearer to go. Water
  clicks and units at sea keep the manual-steering fallback unchanged.
  Tests in `war_march_approach_2026_07_24_test.dart`.
- Client: `_marchToward` (game_screen.dart) used to try the march first
  and fall back to the harbor sea-route on failure; since the march no
  longer fails, the sea-route convenience is now decided BEFORE marching
  (via `warPathStep` reachability). Priority for an unreachable click:
  ship via a connecting harbor (directly, or march-to-embark first),
  otherwise march as close as possible. Behavior for reachable targets is
  unchanged. No new action, no version bump (ships with 0.2.2).

## 2026-07-24 — Drag-select war annexation (app 0.2.2)

Extends the field drag-select to the post-war claim settlement: instead of
tapping enemy tiles one at a time, the winner drags across the loser's land
to select a region (amber highlight, tap fine-tunes single tiles), then a
new **"Annektieren"** button in the war panel takes it. The button label
shows exactly how many tiles will be annexed and their total value; the map
drag paint and the panel button share one selection set on the controller.

- Engine: `planSettlementAnnexSelection(state, selectedIndices)` in
  `rules/war.dart` — a pure DRY-RUN of the `annexAffordableTiles` border
  wave restricted to the selected tiles. Returns the tiles in a valid annex
  ORDER (each borders winner land at its turn), affordable within
  `remainingClaim`; selected tiles unreachable from the border (only via
  non-selected tiles) or unaffordable are left out. The client dispatches
  the plan as the existing atomic `SettlementAnnexMany` — since the plan is
  pre-validated and ordered, the batch always succeeds; best-effort behavior
  falls out of the pre-filtering. No new action, no version bump. Tests in
  `settlement_annex_selection_test.dart`.
- Client: `MapGame`'s drag-select was generalized (`fieldSelectMode` →
  `dragSelectMode`, `selectedFields` → `dragSelection`, `onFieldPaint` →
  `onDragPaint`, plus a per-mode `dragSelectColor`) so fields and annex reuse
  the same gesture + highlight. `game_screen.dart` tracks the active mode
  (`_DragMode { none, field, annex }`); annex mode is armed automatically
  while the winner's settlement is open (`_syncDragMode`) and taps toggle
  tiles instead of annexing immediately. The "Annektieren" button, hint and
  live count live in `war_panel.dart`'s `_settlement`; the selection set is
  on `GameController`. Strings in `war_strings.dart` (de/en). "Auto-Annexion"
  and "Fertig" are unchanged.

## 2026-07-24 — Drag-select field cultivation (app 0.2.2)

New UX for laying down Kornfelder/Weiden in bulk instead of tapping tile by
tile. A "Felder" toggle (bottom-left over the map) arms a drag-select mode:
a one-finger drag paints eligible fields (own/claimable empty land, Ebene or
Berg) into a highlighted selection — two-finger pinch still zooms/pans so far
tiles stay reachable, and a tap fine-tunes single tiles. A bottom panel then
offers **Kornfeld** and **Weide**, each labelled with exactly how many of the
selected tiles it would build (bounded by terrain, treasury and remaining
Züge); the rest are left free. So selecting a mix and choosing Kornfeld skips
every Berg tile, and an over-budget selection builds only what the treasury
and moves cover.

- Engine: new best-effort batch action `BuildFields(slot, building, tiles)`
  (`player_action.dart` + `_buildFields`/`_tryBuildField` in
  `apply_action.dart`). Per tile it re-checks the single-[Build] rules
  (ownership/claim-on-build, empty, terrain, 1 Zug + Taler) and silently
  skips what fails; throws only when nothing at all could be built. One
  action = one online round-trip and one undo step. Precedent:
  `SettlementAnnexMany`. Tests in `build_fields_test.dart`.
- Client: `MapGame.fieldSelectMode` guards `onScaleUpdate` so a one-finger
  drag reports painted tiles via `onFieldPaint` (screen owns the selection
  set, rendered as a translucent green highlight in `_MapLayer`);
  `game_screen.dart` holds the mode, eligibility, panel and dispatch. Hidden
  during war/handoff/tile-pick/off-turn/tutorial; auto-exits if a war starts
  mid-selection. Strings in `game_strings.dart` (de/en). No version bump —
  ships within the in-progress 0.2.2; a new action is additive to the action
  decoder (actions aren't persisted, and online seats already match on
  `appVersion`).

## 2026-07-24 — User bug reports: map bias + a queen's lost lineage (app 0.2.2)

Three reports from a playtester:

- **AI start positions clustered on the left of small maps.** `generateMap`
  spawned every land patch from an origin in `[0, width-10) × [0, height-10)`
  and patches only grow right/down, so all land — and therefore every §5
  starting cross — was pinned to the top-left; on the smaller grids the fixed
  10-tile margin left a whole strip of the right/bottom permanently water.
  Fix: centre the spawn window (offset `+2`/`+1`) on `mittel`/`klein`; `gross`
  is left byte-identical (offset 0) to preserve the RNG-exact original world.
  The RNG draw order is unchanged (the offset is added AFTER `nextInt`).
  `map_generator.dart`; regression test asserts land is not lopsided
  left-vs-right on every size.
- **A human queen could not name or see her children, and killing her foreign
  husband defeated her.** Root cause = the §14.2 patrilineal model: a human
  female ruler married to a foreign (AI) king had her children attached to HIS
  dynasty, so the `childName` prompt routed to his (AI) slot (never surfacing),
  the children never appeared in her Dynastie sheet, and her own line was left
  heirless — so her realm eventually passed to the AI husband (surfacing to her
  as an immediate defeat after the assassination). **Fix, gated on the
  gender-equal succession match setting (default on):** under gender-equal a
  ruling queen keeps her OWN line —
  - `_birth`: a child spanning a human + non-human house joins the HUMAN
    parent's dynasty; the naming decision routes to her slot.
  - `marry`: a human wife marrying a foreign (non-human) husband no longer
    surrenders her existing children to his house.
  - `_chooseHeirByPriority`: a married woman's children born into HER dynasty
    now inherit her realm; the husband's-line children (double-linked for the
    family display) still don't, so her widower keeps §15.4 rank 3 ahead of the
    patrilineal son (report 2026-07-10 preserved). With the setting OFF the
    behaviour collapses exactly to the faithful patrilineal rules (and the
    `bugfix_v24` defeat-reason test is unchanged). Killing the foreign husband
    now hands his realm to their child under HER control (or to the queen
    herself as spouse) instead of eliminating her.
  `dynasty.dart`; `bugfix_2026_07_24_queen_line_test.dart`.

## 2026-07-24 — Online duel scheduling refinements (user request, app 0.2.2)

Four changes to the human-vs-human war preparation window:

- **"Sofort" is now the current hour, not a timeless sentinel.** The old `0`
  sentinel ("start as soon as both answered") let the defender start the duel
  at any future moment by simply delaying their answer. "Sofort" is now a
  concrete instant = the top of the answering side's current UTC hour, so two
  sides only agree on it when both answer within the same hour; a late answer
  starts nothing. Removed the `scheduledStartMs == 0` special-case in
  `resolveWarPreparation` — a both-live agreement (incl. sofort, a past
  instant) always waits for the server deadline, which the sweep fires at
  once when it lies in the past. Touches `apply_action` (comment),
  `ai_turn.resolveWarPreparation`, `war.dart` docs, client `_askWarStartSlots`
  + `dec.warStartNow` string.
- **Auto start = full turn time.** When no proposals overlapped, the fallback
  duel start (= the preparation window) now runs the FULL turn timer instead
  of half of it (`_commit` in `match_service.dart`).
- **Troops selectable on the map during preparation.** `_onTileTap`
  (`game_screen.dart`) now selects an own army on tap during the prep window
  (mirroring the WarPanel chips) so its stance can be set straight from the
  map; non-troop taps still open the normal tile sheet.
- **Appointment notifications.** The `WAR_START_FIXED` push now fires on the
  second answer regardless of a turn timer (start ⇒ now without one) and is
  worded per role (the waiting attacker is told the defender has chosen); the
  second answerer (usually the defender) also gets an in-app confirmation of
  the matched appointment (`dec.warStartConfirmed` / `dec.warStartSaved`).
- **Review fix: no stale "fixed" push from the deadline sweep.** Widening the
  `WAR_START_FIXED` gate from `prep` to `activeWar != null` also matched the
  prep-deadline sweep of a no-show (the force also consumes the unanswered
  warPlan): both sides would get "der Krieg beginnt nach Ablauf der Frist" at
  the very moment the war had already started. The push is now gated on
  `prep || no turn timer` — the sweep path always has a timer and has left
  preparation, so only genuine answer-driven commits notify (regression test
  in `match_service_test.dart`).

## 2026-07-21 — Grey out taken countries when joining online (user request)

- Joining an online match and picking an already-used country showed a
  server error only after the fact. The country dropdown now greys out
  taken realms up front. New best-effort lookup `GET /matches/:id/openslots`
  (`MatchService.openSlots`, open to anyone — reveals only which realms are
  free) returns `{status, realm_count, taken_slots}`.
- Client: `OnlineSetupScreen` fetches it — for a public join by the known
  match id on open, for a by-code join once the 5-letter code is complete
  (guarded against stale responses). `EmpireCard` gains `takenSlots`
  (greyed, unselectable, "(belegt)"/"(taken)" via `game.landTaken`); a
  pre-selected pick that turns out taken/out-of-range falls back to
  "Zufällig". Joiners' list is now also capped at the match's real realm
  count once known (was the full 1–30). The join call still validates
  authoritatively; on any lookup failure the plain full list is kept.

## 2026-07-21 — Map sizes + configurable realm count (user request)

- New advanced setup option "Kartengröße" (local + online host): Groß =
  original 80×44 (default), Mittel 64×36, Klein 48×28; realm count
  selectable per size (Groß 10–30/30, Mittel 8–24/20, Klein 6–16/12 as
  min–max/default). `MapSize` enum in `game_core` holds the geometry,
  generator scaling (land patches/lakes by area) and realm ranges.
- Engine: `WorldMap` carries instance `width`/`height` (additive JSON,
  default 80×44 for old saves — no schema bump); `GameState.realmCount`
  is derived from the realms list; every former `World.realmCount` user
  (turn rotation, action target validation, backend view/action checks)
  now reads the state. `World.realmCount` (30) remains as the slot-table
  maximum. On Groß the generator and start placement are RNG-identical
  to before.
- Client: `MapSizePicker` (segments + realm slider) in the shared
  AdvancedOptionsCard; shrinking the count resets out-of-range country
  picks to "Zufällig" and caps players at min(16, realms); map camera/
  tap bounds read the state's map size. Online: `map_size`/`realm_count`
  in match settings (additive; server normalizes unknown sizes to gross
  and clamps the count — never a 500), seat/join validation against the
  match's realm count. Kurfürsten stay at 7 seats (vacant below 7
  eligible rulers, as §17.2 already allows).
- 419 core + 43 backend + 37 client tests green (new: per-size generator
  invariants, small-world setup/roundtrip, backend clamp + join
  rejection).

## 2026-07-21 — Combat: last-stand casualties + overkill cap (user-designed)

- Simulation finding (76k engine battles): unit SIZE dominated too hard —
  a 100-man unit falling to a 500 stack took only ~17.5 men along (trade
  5.7:1), a 500 doomstack cleared five 100-man units for ~88 men (Ø
  412/500 left), and any ≥ 1.67× win wiped the loser in 27% of clashes.
  Splitting an army was near-pure waste; small units died without hurting.
- Two correctives in `resolveCombat` (war.dart), casualty conversion only
  — WHO WINS is untouched (5/3 fortune determinism, fort break-evens at
  exactly 1.15×/1.25×, RSP odds, anti-chaff all verified unchanged):
  1. LAST STAND: the winner's 10–25% casualty share scales with
     `min(2, √(winnerEff/loserEff))` — the outmatched side sells itself
     dearly. 100 vs 500 now trades ~34 (2.9:1); the doomstack pays ~166
     men for five 100-man units (Ø 334/500 left).
  2. OVERKILL CAP: below 2× reach the loser routs at 80% losses instead
     of dying to the last man (167 vs 100 wipes: 27% → ~6%); at ≥ 2×
     reach the full wipe applies as before. The < 5-men-remnant wipe
     stays, so chaff still dies outright.
- Rejected alternatives (simulated): higher flat winner share (bloodies
  equal fights too), `men^0.9` sublinear strength (breaks the documented
  5/3 determinism AND weakens small units further).
- `combat_balance_test.dart`: chaff bound 5 → 7 (last stand doubles the
  chaff's reach, still strength-bounded), two new tests pin both
  mechanics. Sim scripts kept out of the repo (scratchpad). 409 tests
  green. Tutorial has no combat-math text — nothing to update there.

## 2026-07-21 — "Reich übertragen": voluntary handover to a foreign ruler (user request)

- New `TransferRealm` action (Handel sheet): give the whole realm to a
  FOREIGN ruler. Engine (`realm_merge.dart`): `transferRealm` reuses the
  §6.2 merge bookkeeping (`mergeRealms` grew an `emitEvent` flag) — tiles,
  towns, troops, ships, treasury, pending voyages and the dynasty's court
  move, the seat is vacated and stops being a human seat; on top the
  abdicating ruler forfeits the Kaiser crown and any Kurfürst seat unless
  they still rule another realm (aliasing). `transferableSlots` = every
  differently-controlled realm with a ruler and ≥ 1 tile — deliberately NO
  adjacency gate (political act, not territorial). Same no-mid-war gate as
  the merge; refusal message `cannotTransferRealm` (de/en).
- Client: Handel-menu entry → target picker → explicit confirm dialog
  (irreversible — the seat is gone); new public `realmTransferred` event
  (feed line, headline, popup when a human realm changes hands via the
  `human` payload flag). Deviations table updated in
  PROJECT_REQUIREMENTS.md; engine covered by `transfer_realm_test.dart`.
  Tutorial untouched — the trade step only opens the Handel menu.

## 2026-07-21 — War panel replaces the category bar; live language switch on home (user requests)

- **Category bar hidden during a war** (`game_screen.dart`): while
  `activeWar != null` the normal bottom menu is not rendered — the docked
  war panel IS the bottom menu. Nothing is lost: the info menu stays
  reachable via the realm name in the status row, "Zug beenden" was
  already disabled mid-war, and the engine rejects the war-relevant menu
  actions anyway. This also retires the old dimmed/"locked" look during
  hot-seat war pauses (bar simply hidden).
- **War panel recolored** (`war_panel.dart`): the round panel wore
  `errorContainer` red; now that it stands in for the category bar it
  uses that bar's `surfaceContainerHighest`, tiles use `onSurface`, and
  the emphasized "Runde beenden" tile is `primary` (matching the regular
  "Zug beenden" button) instead of `error`.
- **Home screen didn't switch language live** (`main.dart`): `home:
  const HomeScreen()` — the const instance is canonicalized, so the
  locale-triggered `ValueListenableBuilder` rebuild saw an identical
  widget and skipped the subtree; the main menu stayed in the old
  language until a navigation or restart. Dropped the `const` so the
  rebuild reaches the home screen (state is preserved — no remount).

## 2026-07-20 — v0.2.0 review round (war rework + l10n follow-up)

`appVersion` → 0.2.0. Fixes from the diff review of the war/combat rework
and the bilingual layer:

- **Capital tie-break could never seal** (`war.dart capitalOccupier`): the
  both-occupy score tie-break keyed off the alternating `warRoundOrder`, so
  the reported occupier flipped every round and `endWarRound`'s two-round
  seal never fired. Tie-break is now stable — real score difference decides,
  an exact tie stays on the already-armed `heldCapitalSlot` (else attacker).
- **Troopless side could win winter arbitration**: `warScore` regained its
  `troops.isEmpty → 0` guard, so banked battle bonuses can't win a war for a
  side whose army was annihilated.
- **AI never conceded lost wars**: the `_aiWantsPeace` "decided" gate was a
  stale `>= 1000` from before the score rework; replaced with the named
  `warDecidedScore = 500`, calibrated to the new tile-value scale.
- **Enemy-harbor squatting scored +700**: `warScore` now counts only held
  LAND, so a unit parked on an enemy Hafen water tile scores nothing.
- **Round handover after upgrade**: handover keys off a new persisted
  `ActiveWar.roundHandedOver` flag (additive) instead of recomputing the
  opener from `warRoundOrder`, so it stays in step with `actingSlot`. New
  pure predicate `willHandOverRound` drives the war-panel button label
  (was hardcoded attacker-first → inverted on odd rounds).
- **Plunder button vs engine**: new shared `warPlunderBlocker` gate used by
  both `applyWarPlunder` and the war panel (tile-scoped: strongest unspent
  unit meeting `minPlunderStrength`).
- **War report mislabeled survived-loser battles**: reads the payload's
  `attackerWon` (added `war.attackPrevailed`/`defenderPrevailed`, dropped
  `war.defendersHold`).
- **Devastation survived demolish+rebuild**: `_demolish` clears
  `devastatedUntil`.
- **Enemy troop strength leaked in `visibleStateFor`**: war opponents now
  receive class/name/position only (`_battlefieldTroop`); men and quality
  are zeroed — hidden in the domain model, not just the UI.
- **Online errors always German**: the server sets `messageLocale` per turn
  submission from the client's `locale`, so rejections render in the
  submitting seat's language.
- l10n/cleanup: map troop glyphs derive initials from `troopClassName`
  (`troopClassInitial`); death-cause/disease names moved to `labels.dart`;
  shared `formatTemplate` for `tr()`+`coreMessage`; `_bordersTerritory`
  folded into `WorldMap.bordersSlot`; concurrent settings/push init.

## 2026-07-20 — Full English translation + language option

The app is now fully bilingual (user request). Mechanics: the string
table in `client/lib/l10n/strings.dart` gained `{param}` placeholder
substitution and merges per-area part files
(`l10n/parts/{menus,events,war,game,online,setup,misc,tutorial}_strings.dart`
— key prefixes `menus.`, `ev.`, `war.`, `game.`, `online.`, `setup.`,
`dec.`, `tut.`); every hardcoded German literal in screens/widgets/
tutorial was converted to `tr()` keys. `l10n/labels.dart` localizes
building/troop names and adds `realmName(slot)` (English exonyms for
`countryNames` — Bayern→Bavaria …) and `worldLabel()`. Engine messages
(`ActionException`, war-block reason strings) moved to a de/en catalog in
`game_core/src/l10n/messages.dart` (`coreMessage(key)`, global
`messageLocale` set by the client — presentation only, rules stay
deterministic); strings stored IN STATE (unit/person/town names,
'Söldner', 'Bogenschützen') stay language-neutral by design. Language
selection: new Options sub-menu (gear icon, home screen top-right) with
Device language / Deutsch / English, persisted via the new
`SettingsService` (`settings.json`, documents dir); the default follows
the device language — German devices get German, all others English.
Server wire format unchanged (`error: message` — online actions are
validated locally first, so players see localized errors).

## 2026-07-19 — War panel docked at the bottom, menu-style actions

The red war panel no longer floats over the map (top-center max-width
card): it is docked full-width between the map and the status row, an
extension of the bottom menu block — in the game screen and, for the
preparation window, in the online off-turn map viewer; the preparation
and settlement cards dock the same way. Contents reworked (user request):
the unintuitive ℹ info icon became an explicit „Truppen" action opening
the roster/enemy-army sheet; the four actions (Truppen, Plündern,
Frieden, Runde beenden) are equal-width icon+label tiles in the
category-bar style with "Runde beenden" as the filled primary tile; the
prose war hints became color-coded status banners (Königssitz gehalten /
verloren, Gegner wünscht Frieden, eigener Friedenswunsch) with a standing
objective line ("Erobere den gegnerischen Königssitz und halte ihn eine
volle Runde …") as the fallback so the win condition is always on screen.

## 2026-07-19 — Fix: pinch-zoom ignored horizontal pinches (two thumbs)

`MapGame.onScaleUpdate` used `info.scale.global.y` (= Flutter's
`verticalScale`), so a mostly-horizontal pinch — typical when zooming
with two thumbs — barely changed the zoom. Now uses `info.raw.scale`
(pointer-distance based, direction-independent). The focal-point delta
is also applied during a pinch, so pan-while-zooming works.

## 2026-07-19 — War balancing: displayed strength IS the combat factor

User-designed rework of `resolveCombat` (war.dart): the unit STRENGTH the
client displays (men × §10.1 per-man power) is the one base factor for who
wins AND for casualties — the 2026-07-14 √(men-ratio) superiority damping,
the floored power quantization and the raw/rawEff split are removed.
Casualties are what the OPPONENT's effective strength cuts down (converted
via the casualty side's per-man power): loser 35–65% of the winner's reach
(remnant < 5 wiped), winner 10–25% of the loser's reach, always survives.
Battle events now carry `attackerWon` (additive payload field).

Modifiers on top of strength (replacing the old tile-defense table — Berg/
Dorf/Markt/Stadt/Hafen grant NO defense anymore, and the Infanterie-wall/
Kavallerie-charge roles are gone):
- Fortification: +15% on a Burg tile, +25% on a Palast.
- Artillerie besieges: a fortified enemy keeps only HALF its fortification
  bonus, and the guns fire ×1.1 at it.
- Schere-Stein-Papier ×1.15: Infanterie > Kavallerie > Artillerie >
  Infanterie (≈ 64% win rate between equal-strength units).

Also: at war, troops may enter and use the ENEMY's harbors — embark step
(`warStepBlocker`), naval transport (`canNavalTransport`/`navalEmbarkTile`
grew a `harborOwners` parameter) and the client's sea-route routing all
accept both war sides' ports. Tutorial "Militär" step updated. Tests:
combat_balance_test rewritten to the new rules, naval_transport_test
covers enemy-harbor embark; 392 core + 45 backend + 37 client green.

## 2026-07-19 — War balancing round 2: fairness & fun (user-picked 3/4/5/6/7)

Second user-designed round on top of the strength rework (assessment
points 3–7; tests in `war_balance_2026_07_19_test.dart` plus adjusted
HvH tests; 401 core + 45 backend + 37 client green):

1. **Occupation-based war score** (`warScore`): Σ `Building.value` over
   DISTINCT occupied enemy tiles + `warScoreBattleBonus` (250) per won
   battle + 3,000 capital bonus. The strength multiplier is gone (it was
   quadratic in army size — double reward for the bigger army). New
   additive `ActiveWar.attacker/defenderBattlesWon` tally, credited in
   `resolveCombat`, shown in the war summary payload.
2. **Alternating round initiative** (`warRoundOrder`): attacker opens
   even rounds, defender odd ones — drives `_firstHumanSide`, the HvH
   `handWarRoundOver` (the round OPENER hands over), the AI move order in
   `endWarRoundWithAi` and the both-occupy-capitals tie-break.
3. **Gattung visible at war** (client): class letters (I/K/A) on the map
   troop badges (`_drawTroopClassGlyph`; drawn for every army whose unit
   list the visible state carries) and a class breakdown in the war
   details' enemy line. Men/quality stay espionage-only — the engine
   already shipped both sides' troop lists to combatants.
4. **Plunder scales with strength** (`plunderTile` now takes the acting
   unit): `minPlunderStrength` 1, loot ≤ strength × 10, kills/quarters ≤
   strength × 5; `applyWarPlunder` picks the STRONGEST unspent unit on
   the tile. Kills chaff-spam plundering.
5. **Fields devastated, not erased**: plunder keeps owner + building and
   stamps `WorldMap.devastatedUntil` (additive map layer) = year + 3; the
   §8.1 yield and the growth ceiling skip fallow fields
   (`runFoodAndPopulation`). Plunder can no longer strand a realm
   landless mid-war. Map darkens devastated tiles; Feldinfo and the
   plunder report show the recovery year ('recoversIn' payload).

## 2026-07-19 — Auto-Annexion for partial claims (user request)

Hand-tapping every tile of a big late-game claim was a chore: the old
"Ganzes Land übernehmen" button was greyed out unless the claim covered
the loser's ENTIRE territory. Now the settlement's auto button is always
available to the winner — labeled "Ganzes Land übernehmen" when the claim
covers everything, "Auto-Annexion" otherwise — and runs the same
`SettlementTakeAll` (annex + finish, rest in Taler).
`annexAffordableTiles` was reworked from repeated map-index scans to a
breadth-first WAVE from the winner's border (seeds in reading order, each
annexed tile extends the wave), so a partial claim buys one compact,
connected area instead of scan-order scatter; an unaffordable tile stops
the wave locally (tiles behind it can't border winner land anyway). The
AI auto-settle shares the new order. Tests: wave order + blocked-wave in
`war_balance_2026_07_19_test.dart`; 403 core + 45 backend + 37 client
green.

## 2026-07-14 — Root-cause cleanup round (workarounds → structural fixes)

Full-codebase audit for symptom-patches, then four refactor clusters. No
rule/price/UI change intended (no appVersion bump); two real bug fixes
fell out. Tests: 387 core + 45 backend + 37 client green;
`cleanup_2026_07_14_test.dart` pins the two behavior fixes.

1. **One source of truth for costs, previews and legality.** The engine
   now exports what the client and the AI used to re-implement:
   `rules/costs.dart` (relocate/demolish/ship-investment/religion prices
   + `religionAvailable`), troop cost/preview helpers in `rules/troops.dart`
   (`recruitCost`/`soeldnerCost`/`reinforceCost`/`drillCost`/`retrainCost`,
   `previewTroopStrength`, `canMergeTroops`), `marriageEligible`
   (dynasty.dart), `warDeclarationBlocker`/`declareWarBlocker`
   (apply_military.dart, now exported) and `maxAgentsPerMission`.
   `menus.dart`/`tile_sheet.dart`/`war_panel.dart` lost ~15 hand-copied
   formulas and gate ladders; `apply_military` is exported from the barrel.
2. **AI: no shadow validation, no catch-and-ignore.** All nine
   `on ActionException`-swallow blocks in `ai_turn.dart` are gone; the AI
   picks only engine-legal actions via the shared predicates
   (`declareWarBlocker`, `bordersSlot(Land)`, cost helpers) — a rejection
   now surfaces as a real bug instead of a silent skip. **Bugfix found
   underneath:** `_warFor`'s acting-side check keyed on the raw dynasty
   status, so every autopilot `WarMove` of a DELEGATED human side
   (war.autoSlots) threw "Dein Gegner ist gerade am Zug !" and was
   swallowed — delegated sides never moved. The check now keys on
   `warSideIsHuman`. The peacetime reposition also reserves the home
   guard up front instead of moving it out and marching it back.
3. **`Realm.armySize` is DERIVED** (Σ men of garrison-counted units) —
   the third hand-synced army copy is gone, along with every
   `armySize = max(0, …)` repair write (population, events, war, merge,
   visibility). `toJson` still writes the value for older readers;
   `fromJson` ignores it. `_damageTown` now trims a rounding-created
   garrison>capacity overhang at the site; the map/town desync tolerances
   in the earthquake and plunder paths became `assert`s on the shared
   `Realm.townAt` (debug/tests fail loudly, release still skips).
   `normalizeTowns` stays: capacity following population at ¼ rate is a
   §8.3 rule, not drift repair.
4. **Legacy repairs removed; land loss vacates at the cause.** The
   per-round `ensureRealmSeat` in `endWarRound` ("belt and braces" for
   pre-2026-07-09 saves) and the empty-unit prunes at war start/end are
   gone — startWar establishes the seat invariant and nothing mid-war can
   break it. `_rehomeStrandedTroops` folded into the war teardown
   (`_returnTroops`), which now also runs `checkLandLoss` for BOTH sides —
   fixing a latent zombie: a side plundered to landlessness whose war
   ended in PEACE was only vacated by the next round sweep.
   `vacateLandlessRealms` is deleted; earthquake and bankruptcy call
   `checkLandLoss` (now idempotent) inline. The pipeline's stale
   decision/assassination-order sweep is deliberately KEPT: seats flip to
   AI on many paths (engine + server kick), and the round sweep is the one
   mechanism that cannot miss one.
5. **Deduplication.** `WorldMap.neighborsOf`/`bordersSlot`/`bordersSlotLand`
   replace ~15 copies of the 4-neighbor literal (incl. the drift-prone
   settlement-annex border check and tile_sheet's private copy);
   `baseTitleClass`/`christianEquivalentClass` (titles.dart) replace the
   6× inlined female-form/Muslim-class mappings (movement roll and
   bankruptcy limits share one mapping now); `Building.isSeat`/`isTown`
   replace the Stadt/Burg/Palast triples across engine and client;
   `removePersonFromWorld` (dynasty.dart) is the shared person-removal
   cleanup for `handleDeath` and `foundReplacementDynasty`; the client's
   three diverged building-name tables and inline troop-class lists moved
   to `client/lib/l10n/labels.dart` (the copies had already drifted:
   '' vs 'Feld' for a bare tile).

Follow-up round (same day, Vincent approved all four): 390 core + 45
backend + 37 client tests green.

6. **"Kaiser ohne Reich", the real root fix**: a provisional heir
   (unresolved heirChoice) is office-INELIGIBLE — `rulesOnlyProvisionally`
   (offices.dart), derived from the pending decision itself, filters the
   Kurfürst refill and both election candidate pools (a person also ruling
   a realm OUTSIDE the pending choice stays eligible). The same-day
   4-guard compensation (`transferProvisionalHonors`, `_retitleOffice`,
   chronicle rewriting, the heirChoice hook) is deleted; the election
   tally's realm-less-winner interregnum guard STAYS (it covers
   mid-election conquest depositions, which no ineligibility window can).
   Side effect: a provisionally-ruling Muslim placeholder also doesn't
   vote in a Sultan election (Sultan electors = the candidate pool).
7. **Decisions resolve validate-then-commit**: `_resolveDecision` consumes
   the decision AFTER its case ran — a rejection (bribe over-spend,
   voteless electorVote) now structurally leaves the decision pending
   instead of relying on the removal being rolled back with the discarded
   state copy; stale answers stay explicit no-ops. The warPlan
   all-answered check excludes the in-flight decision.
8. **Stable unit ids + engine war march**: additive `Troop.id` (assigned
   from the new `GameState.nextUnitId`; older saves get ids once on load),
   war snapshots carry `unitId` and pair by id (name matching only for
   legacy snapshots), the AI peace home-test follows. New `WarMarch`
   action: the engine walks the whole §11.2 march — BFS land path
   (routes around lakes now, where the old client walker jammed on
   shores), straight-line manual sea legs, per-step combat — tracking the
   unit by object identity; per-step passability lives once in
   `warStepBlocker` (shared with WarMove). The client's 120-line
   `_marchToward` step loop with its name+expected-position identity
   tracking shrinks to a WarMarch dispatch plus the harbor-hop
   convenience. NOTE: a new wire action → online seats need matching
   builds; ship with an appVersion bump (Vincent's call, not bumped here).
9. **Client**: the "Krieg !" defender briefing keys on an explicit
   once-per-war marker (`GameController.takeWarBriefing`) instead of
   inferring freshness from recap contents; the resume-time
   parked-on-AI-slot heal is documented as the guarded one-time save
   migration it (already) is.

## 2026-07-14 — Troop-balance round: training vs. mass, per-turn levy limit, chronic-famine fix (user reports)

Three user reports in one balancing round (rules only, no schema change —
`recruitedThisTurn` is an additive per-turn field).
(1) **Combat: mass dampened, training and class in full** ("größere
Armeen machen unverhältnismäßig viel Schaden"): the casualty superiority
in `resolveCombat` is now `√(men ratio) × per-man-power ratio` instead of
the raw strength ratio — an equal-quality force needs ~18× the men for a
guaranteed annihilation (was ~4.3×), while a drilled unit routs an
untrained mob of its own size; a 2× force bloodies (35–65 %) instead of
erasing. New tactical class roles, applied to win-eff AND casualty reach:
Infanterie +1 defense on any defended tile (holds walls), Kavallerie ×1.2
when both sides stand on open ground (charge), Artillerie halves the
enemy's tile defense (siege). Win decision (5/3 fortune band) unchanged.
(2) **Per-turn levy limit** (report: late-game AI raised armies
"impossibly fast" — it was legal, not cheating: no per-turn cap +
capacity compounding + the Schwer AI refilling to 80 % capacity from a
huge treasury): regulars are now capped at 10 % of the population per
year (min. 100; `levyLimit` in rules/troops.dart), enforced in
`RecruitTroops`/`ReinforceTroop` for humans and AI alike; Söldner stay
uncapped (10× price). The AI plans within the cap (`_levyLeft`), the
recruit/reinforce sheets clamp their sliders and show the remaining levy.
(3) **Chronic famine fix** (report: constant troop losses to
Nahrungsmangel although the player kept building fields): the [DESIGNED]
growth-to-food-ceiling coupling capped growth at THIS turn's ±25 %-noisy
rolled yield, pinning population to the top of the noise band — every low
roll dipped below break-even and deserted troops, and new fields only
moved the same trap upward. Growth now plateaus at 90 % of the EXPECTED
yield (mean rolls 27/Kornfeld, 24.5/Weide × efficiency, both derived
from the named roll constants) and never past the on-hand stock — so
the ~10 % average margin accumulates as a real harvest stock that
absorbs bad rolls and an empty-store realm can't grow into next year's
famine; stores cap at 2 × population (spoilage) so the buffer is no
grain-gold printer. The §8.1 labour efficiency is continuous now (was
rounded to e ∈ {1, 2}) — building one more field or recruiting can no
longer HALVE total output at the rounding boundary. Famine desertion
itself (25 %-cap, 100-man home guard) is unchanged and now only fires on
real shortages (lost fields, oversized army, sold-off stores). Tests:
`combat_balance_test.dart` (training/class group), new
`balance_2026_07_14_test.dart` (levy + food plateau/cliff);
tutorial Militär step updated.

Same day, second user report — **"Kaiser ohne Reich"**: a human ruler's
death installs the priority heir as PROVISIONAL ruler at once while the
heirChoice decision is non-blocking; a round rollover inside that window
runs the office phase, so the placeholder (carrying the deceased's König
title) could take a Kurfürst seat or win the Kaiser election. When the
player then chose a different heir, the realms were re-crowned but the
office stayed with the now realm-less placeholder forever (elections only
re-trigger on a VACANT office). Fix, two layers: (1) the heirChoice
resolution now calls `transferProvisionalHonors` (offices.dart) — seat and
crown follow the realm to the chosen heir (open chronicle record rewritten,
same accession year), or fall vacant when the heir is §17.2-ineligible
(record dropped as never legitimate); only when a realm actually changed
hands, so conquest keeps the war path's consequences. (2) The election
tally refuses to crown a winner who rules no realm (mid-election heir
override or deposition) — `interregnum` event, throne stays vacant, fresh
election next world phase. Tests:
`bugfix_2026_07_14_kaiser_ohne_reich_test.dart`.

## 2026-07-13 — War takeover via annexation, per-troop war prep, realm-loss popups (user feedback, 0.1.18)

Four user requests in one rules/UX round; appVersion 0.1.17 → 0.1.18.
(1) **Key points are strongholds only**: `occupiesAllKeyPoints` now
requires every **Stadt/Burg/Palast** tile (plus the seat) — Dörfer,
Märkte and **Häfen** no longer count toward the total-occupation
takeover. (2) **Total conquest = points-based annexation, no aliasing**:
when a resolved ruler capture finds all strongholds occupied, the
loser's ENTIRE territory is transferred tile by tile into the WINNER's
realm (§11.4 `transferTile`, per-tile `tileConquered` spam discarded;
leftover treasury/harvest follow, debt never), then `checkLandLoss`
vacates the landless loser slot (`realmOverrun` popup for the table,
`humanLossReason = 'rulerCaptured'`). The 2026-07-10 §19 pointer
overwrite — winner "inherits" and steers the loser slot as a second
realm — is gone; players found it confusing. Coercion (§12) still runs;
the Kurfürst strip is already covered by `checkLandLoss`. Mid-turn
sole-ruler wins surface via the shared `_surfaceMidTurnWin` (also used
by the settlement path). (3) **Realm-loss notifications**: an online
player lost their home realm to a §19.1 popularity coup and "never got
told why". Every involuntary loss of a human seat now announces itself:
`internalStrife`/`bankruptcy` carry a `human` payload flag,
`islamicSuccessionCrisis` too, and an inheritance away from a human
emits the new public `seatLost` event (`dynasty.dart
_noteSeatLostEvent`). The client shows them as prominent "Reich
verloren !" drama popups (victim and table), headline recap rows and
explicit feed lines; the online waiting screen's out-of-turn drama set
includes them. (4) **War preparation: per-troop stances over the
visible map**: the `warPlan` dialog's all-troops bulk stance choice is
removed (engine + dialog); instead each unit is set individually
(Halten/Angreifen, `SetTroopStance`) during the whole preparation
window. The war panel's preparation card now lists the own units as
selectable chips with the stance toggle and stays available after this
side answered (keyed to the new `GameController.warPrepSlot`, not the
acting side). Online, the DEFENDER does this from "Reich & Karte
ansehen": the read-only viewer renders the war panel during a
preparation involving the seat, `SetTroopStance` (and own-slot
decisions) are exempt from the read-only guard, and the server accepts
`SetTroopStance` OUT OF TURN while the war is in preparation for a
participant realm (`match_service._submit` carve-out, mirrors the
decision path) — the lobby button relabels to "Kriegsvorbereitung:
Truppen aufstellen". Tests: war/bugfix_v13 fixtures give the loser a
second unoccupied Burg where the settlement path is under test;
conquest tests assert annexation + vacated slot; new backend test for
the out-of-turn stance window; strife/seatLost payload tests. 369 core
+ 41 backend tests green (Flutter client suite not runnable on this
machine — no Flutter SDK).

## 2026-07-10 — Menu & game-setup restructure (user feedback)

(1) Home screen action order is now play-first: Neues Spiel (filled),
Online (tonal), Tutorial (outlined) — both ways to play sit together,
learning last; the empty state still points newcomers at the tutorial.
(2) "Erweiterte Optionen" extracted into a shared
`widgets/advanced_options.dart` card (collapsed ExpansionTile with icon +
subtitle) used by BOTH the local and the online setup, so labels,
helper texts ("Original: …") and switch explanations stay identical.
On the local setup it moved below the player list; the start button is
pinned in a bottom bar so 16-player setups don't scroll past it.
(3) Online match creation/joining no longer happens in an AlertDialog:
new full-screen `online_setup_screen.dart` mirroring the local setup
design (sections "Partie" / "Dein Reich" / Erweiterte Optionen, pinned
primary button). Modes: host, join-by-code (room-code field on the same
screen — the separate code dialog is gone), join-public. `_MatchSetup`
moved there as public `MatchSetup`; the lobby keeps all API calls. The
online screen now also validates event years (≥ `minEventYear`) like the
local setup, and picking a Land pre-fills its historical first village.
Follow-up round: (4) a "Weiterspielen" resume button on the home screen
was tried and reverted on user feedback — do not reintroduce.
(5) Language toggle removed for now
(German-only; the `en` string table stays for later). (6) Home header
shows the round app icon (`assets/icon/icon_small.png`, newly declared
in pubspec assets) instead of the generic castle glyph. (7) Lobby:
"Neue Partie" (filled) and "Beitreten per Code" (tonal) are stacked
full-width buttons at the top — the FAB and the text button in the
"Angemeldet als" row are gone. (8) Local setup gained the online
screen's "Zufällig" Land option: `_PlayerDraft.countrySlot` is nullable,
random slots are drawn from the unpicked ones at start, and an empty
Dorf falls back to the drawn realm's historical first village (the only
place an empty Dorf is allowed — the backend still requires one).
Review round (multi-agent, all findings fixed): (a) the random-country
draw moved INTO game_core — `HumanPlayerSetup.countrySlot` is nullable
and `newGame` draws free slots from the injected RNG (empty `dorfName`
→ `cityNames[slot-1]`), so a seed reproduces the draw; covered in
`new_game_test.dart`. (b) New shared `widgets/empire_card.dart` replaces
the duplicated player/empire cards; its Dorf pre-fill is conservative —
only text that is empty or a historical village name (a previous
auto-fill) is overwritten or cleared, so a typed Dorf survives switching
Land in either direction (was: online kept a stale auto-fill on
"Zufällig", local wiped typed names); widget-tested. (c) Year validation
(`validateEventYears`) shared in `advanced_options.dart`; the default
years live in game_core (`defaultReformationYear` etc.). (d) `MatchSetup`
moved to `services/match_setup.dart` with `setupJson()`+`settingsJson()`
so every wire key has one home. (e) Lobby create/join buttons pinned in a
bottom bar (the scroll-away regression from replacing the FAB). (f) Home
icon decoded at display size (`cacheWidth`), ExpansionTile borders
removed via `shape` instead of a Theme dividerColor override, smoke-test
temp dir cleaned up via addTearDown.

## 2026-07-10 — AI difficulty levels (Leicht/Mittel/Schwer)

Per-game setup option `AiDifficulty` (local setup screen and online host
dialog → `MatchSettings.aiDifficulty` → `GameSetup` →
`GameState.aiDifficulty`, additive JSON field, old saves → `mittel`).
The levels only tune the §20 AI script via a declarative table
(`ai/ai_tuning.dart`) — no resource cheats, and `mittel` reproduces the
pre-difficulty behaviour exactly. Leicht: sells at any price, food check
only on acute shortage, halved random levies, Burg/Palast at 1/40, no
assassinations, war impulse 1/40. Schwer: food buffer (×1.2), sells near
top prices, Burg/Palast checked at 1/5, planned recruiting toward 80 %
troop capacity spending at most half the treasury (war chest), Kavallerie
from 3,000 T, drills regulars to quality 5 (a quarter of the treasury per
turn, cheapest unit first, AFTER reinforcing so dilution is already in),
assassinates at 1/15 targeting the strongest bordering rival with up to
30 agents — budgeted BEFORE the turn's spending, because after the
planned economy runs the 12×250 T reserve gate almost never held — and
declares war only on the weakest neighbour with a ≥ 1.3× army-strength
edge. Tests: `ai_difficulty_test.dart` (plumbing, leicht-never/schwer-do
probes over 80 seeds, planned-army/kavallerie/drill, no war without the
edge), `match_service_test.dart` (settings flow, unknown value → mittel).

Review round (same day, 8-angle pass): planned recruiting now SPLITS the
army over up to three units capped near a third of the target (one lump
unit could never leave a war home guard) with UNIQUE names via
`_newTroopName` (war snapshots pair units by name — a refounded duplicate
name would swap units after a war); the Kavallerie surcharge is only paid
for units ≥ 10 men; the leicht first-unit levy is floored at 1 man
(`(rng(1)+1) ~/ 2 == 0` had left a troopless realm at free capacity 1
permanently unarmed); a boxed-in schwer realm wars to break out even
without the 1.3× edge (§20.4 escape valve, `desperate` pick — still the
weakest neighbour); `warChance`/`assassinMaxAgents` are guarded so a bad
tuning row can't throw (`nextInt(0)`, `clamp` min > max); the backend
normalizes `ai_difficulty` at the boundary (views must not echo a string
the game doesn't play); AiTuning defaults = mittel with the two derivable
bools dropped (`capacityTarget`/`warStrengthAdvantage` > 0 gate their
strategies, 0 = off convention); the mittel test also pins
`assassinateEarly` (turn/RNG order); `sim_report` takes the difficulty as
an argument; shared `AiDifficultyPicker` widget replaces the duplicated
setup/online pickers. Docs clarified: "no cheats" means no resource boni —
the AI script plays on the unfiltered state, as its war movement always
did.

## 2026-07-10 — User-report round: Reformation faith choice, widower inheritance, per-person proposals, whole-realm ruler capture, per-army plunder, year in the HUD

Six tester reports, five fixes plus one verification
(tests: `user_reports_2026_07_10_test.dart`, `actions_test.dart`,
`war_test.dart`; deviations table updated):

1. **Faith choice at the Reformation** (off-by-one): the Reformation/
   Ottoman events fire in the round where `year == eventYear`, but the
   `ChangeReligion` gates (and the menu) required `year > eventYear` — in
   the announcement round no faith option existed at all. Gates are now
   inclusive of the event year (`apply_action.dart`, `menus.dart`; the
   §15.2 new-dynasty roll in `events.dart` matches).
2. **Widower inheritance** (§14.2/§15.4): `_birth` double-links children
   on BOTH parents' lists, so a married woman's death crowned her son
   (rank 1) over her widower (rank 3). Per §14.2 the couple's children
   hang on the HUSBAND — `_chooseHeirByPriority` now ignores a married
   woman's children links (filtering at heir choice, not at birth, also
   fixes running games whose saves carry the double links; the links stay
   for the family UI).
3. **Marriage proposals per person** (modern UX rule refined): the
   one-royal-proposal-per-turn cap was one bool per REALM; now
   `Realm.proposedThisTurnIds` tracks proposers, so every marriageable
   member may propose once per turn. The legacy JSON bool is ignored on
   load. Client pickers filter spent proposers.
4. **Total occupation takes the whole realm** (user rule, refined after
   a first cut that keyed on the capital alone): when the ruler capture
   resolves (capital held through a full round) AND the captor occupies
   EVERY key point of the loser at that moment — all tiles with a
   Dorf/Markt/Stadt/Burg/Palast/Hafen, seat included, i.e. several
   armies at work (`occupiesAllKeyPoints`) — the loser slot's ruler
   pointer is overwritten (§19 aliasing: land, towns, treasury, troops
   change hands at once; control follows the captor, defeat reason
   `rulerCaptured`). A capture holding ONLY the capital keeps the
   pre-existing capped claim settlement (incl. the v13 capital-tile
   floor). A rump state whose only key point is its seat falls whole
   with that one tile.
5. **Plunder per army** (§11.5): the per-SIDE war flags became
   `Troop.plunderedThisRound` (additive field; old flags ignored on
   load) — each army plunders once per war round, reset at war start and
   every round advance. War-panel gating follows the selected unit.
6. **Year visibility** (verified, then improved): the year was already in
   the bottom status row, but that line ellipsizes on narrow screens —
   the top-right resource chip now leads with "Jahr (Kalender)"; tutorial
   step "Deine Werte" updated.

## 2026-07-09 — Seat invariant: a realm with land always has a valid seat, wars always winnable (user bug report)

An enemy realm without a remaining Stadt/Burg/Palast could carry a STALE
seat (`capitalX/Y` on a tile it no longer owned): `reseatLostCapitals`
skipped realms with no seat-eligible tile, ran only at year start, and a
human's `relocateCapital` prompt could stay unresolved. Both the
capital-occupation victory (`capitalOccupier`) and the map's seat flag
require an OWNED capital tile — so the flag vanished and the war became
unwinnable. Fixes (`rules/events.dart`, `rules/war.dart`):

1. **Fallback seat**: a realm whose last Stadt/Burg/Palast is gone
   re-seats automatically (even a human — there is nothing to choose)
   onto its highest-value owned tile of ANY kind. Only a landless realm
   keeps a stale seat (elimination handles it). Per-realm logic extracted
   into `ensureRealmSeat`. A later move from such a makeshift seat onto a
   proper Stadt/Burg/Palast is free (like a lost-seat re-seat).
2. **War repair**: `startWar` and every `endWarRound` force-repair both
   sides' seats (superseding any open relocate prompt), so a war always
   has two flagged, capturable seats.
3. **Settlement repair**: `finishSettlement` re-seats the loser
   immediately (AI auto, human prompted) instead of at the next year
   start — the annexed-capital case no longer leaves a stale flag or a
   stale seat for a follow-up war the same year. `finishSettlement` /
   `applySettlementTakeAll` / `applySettlementFinish` now take `rng`.

Enemy capitals are public in `visibleStateFor`, so the client flag
(`map_game.dart` `paintCapital`) renders correctly with no client change.
Tests in `seat_invariant_test.dart` (fallback, war/settlement repair).

## 2026-07-08 — Combat balancing: mass matters, casualties scale with the opponent (user feedback)

Small units regularly beat and out-damaged big ones: both sides' combat
losses were flat shares of their OWN size (loser 35–65%, winner 10–25%),
so a 10-man unit stripped 10–25% off ANY army it touched (splitting into
chaff multiplied damage output), and the [0.5, 1.5) fortune band meant
only a ≥ 3× effective advantage guaranteed the win. Reworked
`resolveCombat` (`rules/war.dart`), keeping the §10.1 power values, tile
defense and decided-encounter shape:

1. **Fortune band narrowed** to [0.75, 1.25): a ≥ 5/3× effective
   advantage now wins EVERY clash.
2. **Loser casualties** stay 35–65% of own men but grow with the winner's
   defense-free superiority (≥ ~4.3× = total rout) — capped at what the
   winner's effective strength can cut down, so an upset winner bloodies
   a bigger army instead of shredding a third of it.
3. **Winner casualties** are Lanchester-flavored: 10–25% of the LOSER's
   effective strength measured in winner-quality men — crushing chaff is
   near-bloodless, a loser can never out-kill the force beating it, and
   quality (Janitscharen) keeps its full per-man weight.
4. Casualty math runs on unfloored per-man power (the floored §10.1
   `power` still decides the winner) — 19 vs 48 men is 2.5× superiority,
   not the quantized 4×. Superiority for the rout scaling is
   DEFENSE-FREE: walls decide who wins and extend the winner's reach,
   but an equal attacker repelled from a Burg is bloodied, not
   annihilated.

Equal forces on open ground still trade ~50/50 wins and fall after 2–5
engagements. Regression tests in `combat_balance_test.dart` (chaff,
guaranteed wins, upset caps, elite quality, equal-fight bleed); the
bugfix_v21 home-guard test now clears the march path (it pins guard
behavior, not combat survival). 341 core + 43 backend + 33 client tests
green. Ships as appVersion 0.1.15 (client build +11).

## 2026-07-08 — Online duel scheduling (user-designed)

The both-live war start online was a fixed "half the turn timer" — with a
24 h timer the duel always began after 12 h, whether or not both players
could attend. Now (see ARCHITECTURE.md "Duel scheduling" for mechanics):

1. **Slot proposals in `warPlan`**: a live side ticks start times that
   suit them — "sofort" (sentinel 0) plus the next full hours (UTC-hour
   aligned so proposals can match; local-time display), hourly over the
   turn-timer window, capped at 24. Engine stores them in
   `ActiveWar.planSlots`; the earliest common proposal becomes
   `scheduledStartMs` once all sides answered.
2. **Start rules**: both "sofort" → rounds start with the second answer;
   agreed hour → `_commit` arms `turn_deadline` at exactly that instant
   (deliberately allowed to lie LATER than the fallback — consensual; also
   works in matches without a turn timer); no overlap / no answer → the
   old half-turn fallback, unchanged (the feature is strictly additive).
3. **Pushes**: `WAR_START_FIXED` to both sides when the second answer
   lands (agreed vs fallback wording); one `WAR_START_SOON` reminder
   ~15 min before an AGREED start (`match.warReminderFor` dedups).
4. **No-show rule**: interactive war-round input marks `war.actedSlots`
   (server); a duelist whose round clock expires while they never acted
   in the war at all is autopiloted (`autoSlots`) for the rest of the war
   — after the current round's classic fallback, so handover semantics
   stay intact; only in live human-vs-human duels.
5. State fields are additive JSON (`planSlots`/`scheduledStartMs`/
   `actedSlots`, `war_reminder_for` on the match record) — no schema
   bump. Tests: `game_core/test/war_scheduling_test.dart` + five
   scheduling/no-show/reminder tests in `match_service_test.dart`.
6. **War-aware waiting texts** (follow-up, same day): the generic
   "Warten auf Mitspieler …" (shown whenever an active match awaited
   nobody — i.e. exactly while a both-live duel waits for its start) is
   replaced everywhere: match screen & lists say "⚔️ Krieg vereinbart —
   Beginn: <Zeit>" / "⚔️ Krieg steht bevor — Beginn nach Ablauf der
   Frist" (deadline label flips to "Kriegsbeginn"), spectators of a
   running duel see "X kämpft gegen Y …" instead of "ist am Zug", and
   the true no-war fallback reads "Die Partie läuft …". The list
   endpoint (`matchesForPlayer`) now carries `war_preparing` +
   `war_scheduled_at`; the `onlineWaitingForOthers` l10n key was
   replaced by `onlineInProgress`/`onlineWarScheduledPrefix`/
   `onlineWarPending`.

## 2026-07-07 — Review of the 0.1.13 changes + codebase sweep (pre-release fixes)

Full review of everything since 0.1.12 plus a whole-codebase bug sweep;
all fixes ship with the still-unreleased 0.1.13. Engine:

1. **Dual office (Kaiser + Sultan)**: converting to Islam keeps the
   Kaiser crown, so one ruler can also win the Sultanswahl and hold both
   offices. `CollectTribute` collected only the Kaiser pot (the Sultan
   pot was stranded forever, and the AI's turn-start collection threw
   when the Kaiser pot happened to be empty while the Sultan pot was
   filled — crash of the turn pipeline). Now every entitled pot is
   emptied (one event per office); `closeChronicleIfOfficeHolder`
   likewise vacates/chronicles BOTH offices on death (a dead `sultanId`
   would have blocked every future Sultanswahl). Dynastie menu shows
   both pots. Tests in `bugfix_v29_test.dart`.
2. **MergeTroops bookkeeping corruption**: eligibility compared only
   class + quality — a twice-drilled regular (quality 3, quartered)
   could merge with a Söldner (quality 3, unquartered), permanently
   corrupting `armySize`/garrison quarters/wages. `garrisonCounted`
   must match now (engine + menu filter).
3. **fromJson list aliasing**: `cast<int>()` without `toList()` returns
   a write-through view — and `toJson` emits the live lists, so the
   `GameState.fromJson(state.toJson())` clone pattern shared
   `kurfuerstenIds`, `memberIds`, `childrenIds` and the war's
   `movesLeft` with the source state (mutations leaked back). All four
   sites copy now (same fix `WorldMap.fromJson` already had).
4. **Kurfürst strip on conversion**: `_changeReligion` and the Ottoman
   invasion removed `realm.rulerId`'s seat unconditionally — wrong for a
   cross-dynasty ruler (§15.4) whose own house did not convert; seat
   eligibility keys on the HOME dynasty. Only the converting house's
   members lose seats now (matches `applyConvertOrDie`).

Backend: (1) the war-preparation deadline was re-armed (half turn timer
from *now*) on EVERY commit during the preparation — each warPlan answer
pushed a both-live duel's "fair start" further out; the window is armed
once, at the declaration. (2) `registerPlayer` re-registration (the
client's rename upsert) overwrote the stored record and silently wiped
the FCM push token + createdAt; it now merges with the existing record.
(3) One corrupt/legacy match file made `_allMatches` throw — 500ing every
lobby list AND halting the minute-sweep (no timeouts processed anywhere);
unreadable files are skipped with a log line. (4) Wrong field TYPES in
request bodies (settings/setup) returned 500 instead of 400.

Client: (1) `OnlineGameSession._submit` now converts ALL `ApiError`s
(incl. transport / status 0) to `ActionException`, so every in-game handler
shows the message — an offline "Zug beenden" used to be a silent no-op
(button additionally wrapped with a toast; previously the Future was
discarded uncaught). (2) Out-of-turn decision prompts on the match
screen: a server rejection was uncaught → the answer vanished and the
identical dialog re-popped every 10 s poll; now toasted + re-fetched, and
no prompting while `update_required`. (3) "Sitz verlegen" error toast
used the dead sheet context (rejections after the sheet closed vanished).
(4) War march identity: destruction was detected by index + name, but
names repeat — a same-named unit sliding into the index inherited the
march; the expected position is tracked per step now.

331 core + 38 backend + 33 client tests green, analyzers clean.

## 2026-07-07 — Off-turn read-only realm view (online) — ships with the unreleased 0.1.13

Feature request: while another seat's turn runs in an online match, the
player wants to study their own realm(s) and use the game menu (Dynastien,
Kaiserchronik, …) — without being able to act. A player can hold several
realms (control follows the ruler, §15.4), so all of them must be viewable.

1. **Engine**: hidden information is now per PLAYER, not per realm slot.
   New public `humanControlledSlots(state, viewerSlot)`;
   `visibleStateFor` keeps every realm of the same human player
   unredacted (realm data, troops/markers, owner events, pending
   decisions, assassination orders, recap baselines, war
   snapshots/participation). Previously the player's OTHER realms were
   redacted like foreign ones — even on their own turn. No schema change,
   no version bump (0.1.13 is still unreleased; server and client filter
   must ship together — an old server would ship the second realm
   redacted).
2. **Client**: `GameController.readOnly(session, viewSlot:)` — fixed view
   slot, no handoff, every dispatch a silent no-op (the server 403s
   off-turn actions anyway). `MapViewerScreen` grew from a bare map into
   the read-only viewer: status row ("Nur ansehen" + who is at the turn),
   realm switcher for multi-realm seats, and the familiar 5-tab menu bar
   with only Info enabled (Handel/Militär/Spionage/Dynastie locked at
   0.4 opacity, same pattern as the war-pause lock). Lobby button renamed
   "Karte ansehen" → "Reich & Karte ansehen".
3. **Menus**: "(du)" in the Dynastien ranking and the full-numbers branch
   of `_realmInfoLine` now apply to ALL owned realms
   (`controller.ownedSlots`), not just the current seat slot.

Tutorial untouched (no menu renames). Tests: multi-realm visibility cases
in `visibility_test.dart`; game_core 329, backend 38, client 33 green.

## 2026-07-07 — Online recap was silently empty (Kaiserwahl report) — appVersion 0.1.13 (still unreleased)

User report (online game): no info after the Kaiserwahl — the outcome was
only discoverable via the dynasty screen. Root cause was general, not
election-specific: the server sets the recap baseline as an absolute
position in the MASTER event log (`prunedEventCount + index`), but
`visibleStateFor` REMOVED hidden events (foreign `turnUpkeep` etc.) from
the middle of the list. In the client's filtered copy every later index
shifted down, so `recapFor` skipped too many events — after a few game
years the online turn-start recap (and the war round report, and the
defender's "Krieg !" briefing trigger) was permanently empty. Hot-seat was
unaffected (recap runs on the master log).

Fix (`bugfix_v29_test.dart`, visibility/backend/client tests):

1. **Engine**: `visibleStateFor` now redacts hidden events IN PLACE — an
   opaque `redacted` placeholder (slot 0, owner-visibility, no payload)
   keeps the master indices, so baselines and the online drama-popup
   position tracking stay valid. Idempotent; no schema change.
2. **Client**: `gameOver`/`gameEndEvent` scan past trailing placeholders
   instead of testing only `events.last`.
3. **Coronation popup for everyone**: `crowned` is now popup-worthy for
   all players ("Ein neuer Kaiser !" naming winner + realm; the winner
   keeps "Du bist Kaiser !") — at turn start and, online, out-of-turn in
   the waiting lobby. Previously observers only got a recap headline
   (which the position bug then swallowed).

## 2026-07-06 — User feedback round 3: manual crown pot, marriage-consent fix, settlement batching — appVersion 0.1.13 (still unreleased)

Third batch, folded into the SAME unreleased 0.1.13 (version bumps only on
Vincent's call). Regression tests in `bugfix_v28_test.dart` /
`turn_pipeline_test.dart`:

1. **Manual "Staatskasse plündern" (overrides round 2's decision)**: per
   Vincent's request the crown pot is no longer auto-collected in the
   economy upkeep — new `CollectTribute` action (free, office holder
   only), a "Staatskasse plündern" entry in the Dynastie sheet, a
   turn-report reminder line while the pot waits, and a public
   `tributeCollected` event. AI office holders collect at turn start
   (§20.3 step 3), so pots never rot on an AI throne.
2. **Online marriage consent "accepted but rejected"**: the §14.3 annual
   loop also auto-proposed/married HUMAN dynasty members, so between a
   proposal and the target's answer either side could marry elsewhere —
   the acceptance then failed the re-check and read as a rejection. New
   `awaitingMarriageConsent` guard: persons on either side of a pending
   consent are off the market (annual loop, candidate pool, new
   proposals, commoner marriage — engine + menu filters). An accepted
   consent that still decayed (e.g. religion change) now reports
   `reason: invalid` ("nicht mehr möglich") instead of "abgelehnt".
3. **Settlement without per-tile loading (online)**: new atomic
   `SettlementAnnexMany` engine action; `OnlineGameSession` applies each
   settlement tap optimistically to the local state (same pure-engine
   validation the server runs), buffers the picks and flushes them as ONE
   batch with the settlement finish / next submission. Poll refreshes are
   skipped while taps are unflushed; a rejected batch resyncs before
   rethrowing.
4. **Sponsor popup for successful assassinations**: new owner-visible
   `assassinationSucceeded` event (the public `assassination` stays
   anonymous) with a drama popup "Attentat erfolgreich !".
5. **"(Beta)" dropped** from the online menu entry (DE + EN).
6. **War-start PREPARATION window (supersedes round 2's defender-only
   reaction window — Vincent's design)**: human-vs-human wars begin in
   `WarPhase.preparation`; BOTH sides answer a `warPlan` decision (live
   control vs stance autopilot, optional bulk stance). Start rules in
   `resolveWarPreparation`: both auto → immediate fast-forward
   (`_fastForwardAiWar`, now `warSideIsHuman`-aware); exactly one live →
   start once both answered; both live → hot-seat starts immediately,
   online waits for the deadline (HALF the turn timer, armed in `_commit`
   even when nobody is awaited, forced by `_sweepMatch`) so nobody misses
   the duel start. Unanswered sides default to the autopilot. Client: the
   attacker answers right after declaring (menus), a "Kriegsvorbereitung"
   card replaces the war panel, map taps stay normal during preparation.
   The old `warDefense` handlers remain as no-op legacy for dev saves.

## 2026-07-06 — User feedback round 2: war weariness, war reports, war-start reaction window, options — appVersion 0.1.13

Second batch of player feedback, regression-tested in `bugfix_v28_test.dart`:

1. **Escalating war-declaration penalty** (`[DESIGNED]`, deviations table):
   the traced original has NO direct war popularity cost (§8.4 — wars hurt
   only via food), and our flat −5 with the 25 floor meant war could never
   cause revolt (floor above the §19.1 line) and cost LESS at low
   popularity. Now: −5 × (recentWars + 1) per declaration, new
   `Realm.recentWars` counter (additive JSON) decaying one step per
   war-free year, floored at the new `warPopularityFloor` (10, below the
   strife line). Levies/conversions keep the 25 floor
   (`militarismPopularityCost` gained a `floor` param). The AI war guard
   scales with the same weariness (`popularity >= 50 + 5·recentWars`) so
   serial-warring AIs don't talk themselves into strife; the 200-year
   30-AI smoke test stays green.
2. **War loss overview**: `ActiveWar` carries a cumulative tally (men lost
   / battles / plunder loot / tiles taken per side, additive JSON) fed by
   `resolveCombat`/`transferTile`/`plunderTile`; war-ending events
   (`warWon`, `warDraw`, `peaceAgreed`) embed it as `summary` before the
   war state is cleared, rendered as a "Kriegsbilanz" block in the war
   report. Reports with >1 battle additionally lead with a "Verluste
   gesamt" line (own vs enemy men, client-side sum).
3. **War-start reaction window (online) + delegation**: a human attacked
   by a HUMAN gets a `warDefense` decision — fight themself or hand this
   one war to the stance autopilot (`ActiveWar.autoSlots`, new
   `warSideIsHuman` used by all war-input plumbing). While the choice is
   open the server keeps the FULL turn clock; the 10-min war clock starts
   only after they opt in. Defaults (timeout/empty) keep human control.
   Hot-seat: delegating hands the seat back to the attacker (handoff
   blocker raised in `GameController.resolveDecision`).
4. **Setup option "Namensvorschläge für Kinder"**: new
   `GameState.suggestChildNames` (additive, default true) threaded like
   `genderEqualSuccession` (setup screen, online host settings
   `suggest_child_names`, backend `MatchSettings`); consumed only by the
   naming dialog's prefill.
5. **Discord link** on the About screen (button next to GitHub).

Checked against the original and initially NOT changed: the Kaiser/Sultan
tribute pot auto-collect (§7.2/§17.5). SUPERSEDED in round 3 (same day):
Vincent remembers a manual plunder button in the original and wants the
strategic choice — see the round-3 entry above (`CollectTribute`).

320 core + 32 client + 37 backend tests green.

## 2026-07-06 — User bug reports: inheritance/marriage, decision routing, UI — appVersion 0.1.13

Five fixes from player reports, regression-tested in `bugfix_v27_test.dart`:

1. **Marriage after cross-dynasty inheritance (§14.1/§15.4)**: the marriage
   validations (`_proposeMarriage`, `_marryCommoner`) required
   `proposer.dynasty == realm.slot`, so a ruler who inherited a realm via
   the spouse path (e.g. a widow after a successful assassination) could
   never marry from that slot — "Diese Person gehört nicht zu deiner
   Dynastie !". New `memberOfRulingHouse` (rules/dynasty.dart) accepts the
   slot's own dynasty AND the ruler's home dynasty; the client marriage
   pickers and the misc-menu "Dynastie" sheet follow the ruler's house too.
2. **Title re-gendering on ruler change (§16.1)**: `titleClass` was never
   recalculated when a realm changed hands, so an inherited realm kept the
   predecessor's gendered form. New `regenderTitle` (rules/titles.dart)
   keeps the realm's rank but aligns the ±12 female form with the new
   ruler's gender; called on succession, windfall/replacement inheritance,
   the heir-choice re-crown and internal strife.
3. **Pending decisions follow the player across slots**: decisions
   (heir choice, baby naming, marriage consent, …) surfaced only when the
   deciding slot's own turn came around; a player controlling several
   slots (turns run in slot order) ruled inherited realms for whole turns
   before hearing their ruler died — or met the newborn in the dynasty
   sheet before any notice. `promptDecisionsFor` now also prompts
   decisions of other slots with the same `humanPlayer`, and
   `visibleStateFor` retains them (the server already accepted
   out-of-turn `ResolveDecision` for any controlled slot). The heir-choice
   dialog title now doubles as the death notice ("X ist gestorben !").
4. **Marriage-consent dialog names the proposer's land + age** (deviations
   table): marriage is the main peaceful inheritance path, so the target
   must know which realm they are tying their line to before accepting.
5. **Stuck "So viel steht dir nicht zu !" snackbar**: every error snackbar
   (game screen `_toast`, menus, tile sheet, war panel) queued with the
   4s default, so repeated taps in the war-settlement phase stacked
   minutes of snackbars that read as a stuck banner. All sites now
   `hideCurrentSnackBar()` first (replace, not queue).

313 core + 32 client + 37 backend tests green.

## 2026-07-02 — Full-codebase review: engine/online/UI fixes — appVersion 0.1.11

Four-subsystem code review (rules engine, client UI incl. small screens,
online stack, state/persistence); all confirmed findings fixed in the same
(unreleased) 0.1.11. Also resolved the `fixes`→`dev` merge (both sides'
PROJECT_REQUIREMENTS rows and HISTORY entries kept) and its one semantic
conflict: `bugfix_v24_defeat_reason_test` exercises the §15.4 male-priority
fallthrough, so it now opts out of the new default-on gender-equal option.

Engine (`game_core`):
- **AI double-act guard.** New additive `GameState.aiTurnActed`: a save
  written between an AI's action phase and its turn completing (the
  war-interrupt window) no longer re-runs that phase on resume — no second
  assassination roll / double spend. Set in `advanceUntilHuman`, cleared by
  `completeTurn`; old saves default false.
- **Mutual peace beats winter.** A peace both sides agreed to on the 20th
  round is the negotiated white peace, not winter score arbitration
  (`endWarRound` order swapped).
- **Claim floor no longer inflates marginal wins.** The
  cheapest-bordering-tile floor applies only when the anti-swallow cap cut
  an EARNED claim below it — a score-50 winter win can no longer claim (or
  cash in) a 5,000 T lone border Stadt.
- **`gameWon` deduped structurally** (`events.any` instead of
  `events.last`) — a build event between settlement victory and end of turn
  no longer produces a second victory popup.
- **Plunder tolerates a building/town desync** (no `firstWhere` crash;
  mirrors the earthquake path). — **`clampName` never splits a surrogate
  pair** at the 30-unit cap. — **Founder gender clamped to {0,1}** in
  `newGame`. — **§14.3 marriage loop fires at age > 14** (was ≥ 14; the
  ≥ 14 gate belongs to §14.1 candidates). — Drill doc corrected (repeatable
  per turn like the original); stale "Phase 5" AI-war-movement comments
  replaced with a real driver warning (`endWarRoundFor` is the entry point).

Online (backend + client services):
- **Seat renumbering on lobby leave.** A mid-list leave from a waiting match
  renumbers `turnOrder` contiguously — previously the seat behind the gap
  could NEVER take a turn after start (`playerByTurnOrder` mismatch), and a
  later join could duplicate a number. Regression test added.
- **Match seed no longer sent to clients** (view + public list omit it;
  create-request seeds are ignored). The seed made the map and every early
  random roll precomputable — `visibleStateFor` zeroes `rngSeed` for exactly
  this reason. Persistence still stores it.
- **Off-turn realm submissions rejected.** A seat holding several realms
  (inheritance/conquest) could act for realm B during realm A's turn and
  double B's once-per-turn actions; `_submit` now requires
  `action.slot == _awaitedSlot(state)`.
- One corrupt match document no longer 500s the whole lobby list; the 20 s
  lobby poll got an overlap guard.

Client (state/persistence + UI):
- **"Neues Spiel" no longer silently overwrites a same-named save** (the
  field is pre-filled "Partie 1"!) — confirm dialog via `SaveService.exists`.
- **Undo cancels an armed tile pick** (stale unit index could move the wrong
  troop); **decision resolutions clear the undo stack** (randomized outcomes
  must not stay undoable).
- Small screens: the tile action sheet and the Handel/Spionage/Sonstiges
  menus are scrollable `ListView`s (bottom entries were unreachable on
  ~640 dp phones); war-briefing dialog scrolls; status-row year+realm is one
  ellipsizing text; online "Sichtbarkeit" row scales down; tutorial header
  ellipsizes; defeat/victory screen padded + scrollable.
- Lifecycle: war-panel settlement round-ends catch `ActionException` like
  the header button; `_toast` and the session-load path guard `mounted` (+
  error fallback instead of an eternal spinner); setup-screen controllers
  disposed; the map's previous `ui.Picture` disposed on rebuild; online
  handoff uses `tr('onlineYourTurn')`.
- Removed the stale Flutter-template `widget_test.dart` (broke
  `flutter test`); `build/**` excluded from analysis.

Known, deliberately not fixed: save-slot names that differ only by case
collide on macOS's case-insensitive FS (debug target only); raw
`applyAction(WarEndRound)` still skips AI war movement (documented — tests
encode it; real drivers use `endWarRoundFor`).

## 2026-07-02 — Small-screen dialogs + longer names — appVersion 0.1.11

Follow-up UI report (same release). Client + one engine constant; no schema
change, no gameplay-outcome change.

- **Bribery dialog broke on small screens.** Each elector was a fixed
  `Row(name | 160px slider | 56px amount)` — a long name plus a six-digit gift
  overflowed narrow phones, and the confirm button disabled itself once the
  running total passed the treasury (a dead-end feeling). Redesigned: name +
  live amount on one row, a full-width slider beneath, a running
  "Ausgegeben / Verbleibend" budget line, and each slider capped at the unspent
  remainder so the total can never exceed the treasury — the confirm button is
  always enabled. `decisions.dart`.
- **Other small-screen overflows.** The recruit sheet's class picker
  (`Infanterie +0 / Kavallerie +500 / Artillerie +1000`) overflowed as a fixed
  three-segment control — labels shortened to the class names (the surcharge is
  already in the live cost line) and wrapped in a `FittedBox`; the sheet is now
  scrollable so the keyboard can't push it off-screen. The war panel's
  auto-war stance toggle row is likewise wrapped in a scale-down `FittedBox`.
  `menus.dart`, `war_panel.dart`.
- **Longer names, and no reset when the limit is hit.** Introduced a single
  shared cap `maxNameLength = 30` (was a hard-coded 20 in a couple of spots)
  with `clampName()` in `game_core`; the engine now clamps every stored name
  (towns, troops, children, founders) to it, and all client name fields set
  `maxLength: maxNameLength` so input simply stops at the cap instead of ever
  resetting to a default. `constants.dart`, `apply_military.dart`,
  `apply_action.dart`, `new_game.dart`, `menus.dart`, `tile_sheet.dart`,
  `decisions.dart`, `setup_screen.dart`.

## 2026-07-02 — Famine death-spiral made fair & legible — appVersion 0.1.11

Offline bug report: a large, steadily-growing realm suddenly starved "out of
nowhere", lost ~30 % of its population and thousands of troops per turn to
desertion, then was conquered by an AI **without a fought battle** and finally
overrun. Root cause was one cascade — food production scales only with fields
(≈ 50/field, capped at efficiency 2.0) while population auto-grows up to
+10 %/turn, so once `population > ~50 × fields` the surplus fell off a cliff to
the −30 clamp and famine (§8.2, faithfully ported) erased a third of the realm
in a single turn. The desertion then emptied the army, and an AI attacker
walked onto the undefended capital (`endWarRound`'s troopless-loser instant
capture), forcing a `reseatLostCapitals` "Sitz verloren". The AI dodges all
this because it aggressively over-builds fields (`Kornfeld ≈ pop/9`); a human
got no such help and almost no warning. Balance/UX fix (rules change → new
appVersion, client `0.1.11+7`), no schema change. The guaranteed home guard is
the sole defence against the no-fight conquest — no war-side special-casing:
a starving realm now always keeps troops, so the AI has to fight to reach the
capital.

- **Growth coupled to the food ceiling (the root fix).** Population grew up to
  +10 %/turn (thousands of people at scale) while the player can build only a
  handful of fields per turn (each feeding ~50), so a large realm's population
  inevitably OUTGREW what even a fully-fielded territory could feed — a lingering
  harvest stock kept the surplus positive past the real ceiling, so it
  overshot and then crashed "out of nowhere". Positive growth §8.2 is now capped
  so the population never climbs past what THIS turn's harvest can feed
  (`g = 0` once `population ≥ grainYield + livestockYield`): it plateaus at the
  food ceiling instead of overshooting. More fields/land raise the ceiling;
  famine is left to real causes (a plundered/quaked field, or selling the
  harvest your people needed). Famine shrink (`g < 0`) is untouched.
- **Famine floored (`famineGrowthFloor = −10`).** Growth §8.2 is clamped on the
  famine side so a starving realm shrinks gradually (≈ −12 %/turn worst case)
  instead of losing a third at once — several clearly-warned turns to react,
  recovery stays possible. The surplus percent is still clamped to −30 for the
  §8.4 popularity update, so the mood still reflects a full famine.
- **Desertion capped + home-guard floor (`famineDesertionCapPercent = 25`,
  `famineArmyFloor = 100`).** Famine may thin at most a quarter of the army per
  turn and never below a small remnant, so a starving realm is never left
  utterly defenceless — a war is always fought, never a walkover.
- **"Vorräte reichen für X Leute" was useless.** The number was the leftover
  stock *after* everyone ate (≈ 0 for any hand-to-mouth realm) — alarming and
  non-predictive. The turn report now compares THIS turn's harvest to the
  population ("Deine Felder ernähren nur X von Y Leuten !") and adds an explicit
  early warning to build more fields before a famine hits. `turn_report.dart`.
- Files: `population.dart`, `turn_report.dart`, `versioning.dart`.

## 2026-06-29 — Gender-equal succession option, public rooms, online loading hint, idle kick, advanced game settings — appVersion 0.1.11

Several feature requests. Rules-affecting changes (succession + the
configurable war-start year) → appVersion bump to 0.1.11 (client
`0.1.11+7`); the rest is online orchestration + UI. Schema unchanged (all
new state/settings fields are additive with `fromJson` defaults).

- **Gender-equal succession (per-game option, default ON for new games).**
  New `GameState.genderEqualSuccession` (and `GameSetup` / `MatchSettings`).
  When on, `_chooseHeirByPriority` drops the male-priority steps (the eldest
  child inherits regardless of gender) and the §15.5 Islamic succession
  crisis is skipped, so a female heir never costs a player their realm. Old
  saves migrate to `false` (faithful original behaviour); the setup screens
  default the toggle on. Exposed in the local setup screen ("Erweiterte
  Optionen") and the online host dialog.
- **Public vs. private online rooms.** `MatchSettings.is_public`; new
  `GameStore.publicWaitingMatches` + `MatchService.publicMatches` +
  `GET /matches/public`. The lobby lists open public games (settings, host,
  joined count) with a one-tap join; private games stay code-only.
- **Home-screen online loading hint.** The home screen shows a "loading
  online games" row while the first match fetch is in flight instead of
  silently nothing.
- **Kick idle players → AI.** `match_players.idle_turns` counts consecutive
  timed-out turns (reset on any submission); once it reaches 3 the creator
  may `POST /matches/:id/kick` to hand the realm to the AI. A public
  `playerKicked` event (drama popup + recap) tells everyone. The leave/kick
  AI-conversion logic is shared via `MatchService._dropSeatToAi`.
- **Advanced game settings (grouped).** New `GameState.warStartYear` (and
  `GameSetup` / `MatchSettings`) makes the §11.1 war gate configurable
  (default 1010); `applyDeclareWar`, the AI war check and the Militär menu
  now read `state.warStartYear`. The setup screens gained an "Erweiterte
  Optionen" section that holds Reformation year, Ottoman year, war-start
  year and the succession toggle; the online host dialog adds the war-round
  clock (default 10 min) there too. The `firstWarYear` constant stays 1010
  (still the election gate in `offices.dart` + the default).

## 2026-06-29 — Correct defeat reason + hidden enemy strength + war-panel layout — appVersion 0.1.10

Three offline bug reports. An event-label engine fix plus client UI; no
rules/outcome or schema change. Released as appVersion 0.1.10 (client
`0.1.10+6`).

- **Defeat screen named the wrong cause.** `humansDefeated`'s `reason` was
  derived by scanning the whole *shared* event log backwards for the first
  "control-losing" event type — which could match an unrelated AI-vs-AI
  `rulerCaptured` from an earlier turn. A player whose realm passed to a
  foreign spouse by §15.4 inheritance (a female ruler dies and her
  out-married husband outranks her daughters in the heir priority, so the
  seat flips to his AI house) thus saw "Dein Herrscher wurde im Krieg
  gefangen genommen" with the *inheriting* realm (e.g. Hessen) behind it —
  though no war happened and she still had heirs. The inheritance itself is
  intended (§14.2/§15.4: marriage is the peaceful path to inheriting realms);
  only the message was wrong. Now the cause is recorded at the exact moment
  each human seat falls — `GameState.humanLossReason`, set by
  `noteHumanSeatLost` at every flip site (strife, bankruptcy, islamic
  succession crisis, cross-dynasty inheritance, war overrun, extinction) — so
  the message reflects the player's OWN loss. New `realmInherited` reason with
  its own wording; the buggy log-scan (`_defeatReason`) is gone. Additive
  nullable JSON field (`humanLossReason`), no schema bump. `game_state.dart`,
  `dynasty.dart`, `events.dart`, `war.dart`, `ai_turn.dart`, `game_screen.dart`.
- **Enemy army strength hidden without espionage.** The war panel printed the
  live enemy men count and ⚔-strength to both combatants. Now it shows only
  what the viewer's own (fuzzed, dated) intel reveals — `~N Mann (Stand Anno
  Y)` — or "ihre Stärke bleibt ohne Spionage verborgen". Whether the enemy
  host still stands stays visible (observable on the field), and enemy unit
  positions still render on the map as before. `war_panel.dart`.
- **"Runde beenden" reachable on small screens.** The three war actions sat in
  a `Row(mainAxisSize.min)` that overflowed narrow phones and clipped the
  rightmost button. Now a centered `Wrap`; the unit-chip list is also
  height-capped + scrollable so a large army can't push the actions below the
  map's bottom edge. `war_panel.dart`.

## 2026-06-27 — Online lobby turn-order + off-turn map view (client UI only)

User feedback on the online match screen. No rules/state/server change, so no
`appVersion` bump (the 426 gate only guards rules).

- **Turn-order list sorted correctly, one row per realm.** The lobby listed
  seats in join order and labelled each with its join index ("Zugreihenfolge N").
  But within a game year seats play in **slot order** (realm 1 → 30), not join
  order, so the shown order was wrong. Now: before the start it is just a
  "Spieler" list with no order numbers; after the start there is **one row per
  controlled realm** (a seat holding several after a conquest/inheritance appears
  at each realm's own position), sorted by slot and numbered "Zug 1…N" in that
  play order. The ▶ marker is on the exact awaited realm (`awaited_slot`).
  Eliminated seats get a single trailing "ausgeschieden" row. `online_match_screen.dart`.
- **Off-turn "Karte ansehen".** While another seat is at the turn, a read-only
  `OutlinedButton` opens the new `MapViewerScreen` — the Flame map with pan/zoom,
  no HUD/actions — using the server's already-filtered per-seat state (foreign
  realms stay fuzzed). `MapGame` gained an optional `focusSlot` so the viewer
  centers on the watching seat's own realm. New file: `map_viewer_screen.dart`.

## 2026-06-26 — Outdated-app Play Store link + About scroll fix — appVersion 0.1.8

- **Play Store update link.** The online match's "App-Update erforderlich"
  banner (shown via the server's `update_required` flag) is now a reusable
  `UpdateRequiredBanner` (`client/lib/widgets/update_banner.dart`) that, on
  Android, offers a one-tap link to the Play Store listing
  (`com.pckaiser.app`). iOS hides the link (no published build yet). Covered
  by `client/test/update_banner_test.dart`.
- **About screen overflow fix.** `AboutScreen`'s body was a non-scrollable
  `Column` that overflowed (and failed `app_version_test`) on a short test
  surface / with large font scaling. Wrapped in
  `LayoutBuilder` → `SingleChildScrollView` → `ConstrainedBox`: scrolls when
  tall, stays centered when there is room.

## 2026-06-26 — War-end round (user feedback, rules v15) — appVersion 0.1.8

Four items from a user playtest:

- **Auto-war stance is online-only.** The per-unit "Verhalten im automatischen
  Krieg" stance steers a side fought on autopilot when the online war clock runs
  out. Offline the player moves every unit by hand, so the toggle is now hidden
  in local games (`war_panel.dart`, `menus.dart`, gated on
  `GameController.isOnline`). Engine behavior unchanged — the stance was always
  ignored during live play.
- **Lost-capital re-seating already covers AI** (war conquest, earthquake,
  bankruptcy seizure): `reseatLostCapitals` auto-moves an AI seat onto its
  highest-value Stadt/Burg/Palast at the next round rollover; humans get a
  `relocateCapital` decision. Verified, no change (covered by `bugfix_v15_test`).
- **War claim floor + small realms.** The settlement claim is capped at 50–80 %
  of the loser's remaining territory value (so one war never swallows a realm
  whole). Two fixes: (a) a realm worth **less than a single Burg (5,000)** all
  told is now taken WHOLE — the cap only shields sizeable realms, so a tiny rump
  state can always be finished off; (b) above that, `_cappedClaim` floors to the
  single cheapest loser tile bordering the winner, so a victory can always claim
  at least the remaining part (e.g. a lone Hafen after the Burg was lost) instead
  of the cap falling below the cheapest tile. Generalizes the v13 capital floor.
- **Sole-ruler victory fires immediately + landless-zombie sweep.**
  `checkWinCondition` (moved to `rules/victory.dart`) is now consulted the
  instant a war's settlement overruns the last rival, so a HUMAN winner sees the
  victory popup right after the war instead of only at their next "Zug beenden".
  AI-vs-AI conquests still resolve at the normal end-of-turn check. Separately, a
  user reported owning everything but seeing no popup: a realm stripped of its
  last tile by a NON-war cause (earthquake levelling a town-less rump) was never
  vacated, so its landless ruler counted as a living rival and blocked the win
  forever. `vacateLandlessRealms` now sweeps every round rollover (after world
  events) and vacates any 0-tile realm — war losses are still handled inline.
  Tests in `bugfix_v23_test.dart`.
- Credits: added a link to the original "PCKaiser++" on
  `goodolddays.net` on the About screen.

## 2026-06-25 — AI commoner-marriage fallback so the royal partner pool survives (§14.3) — appVersion 0.1.5

A user reported his heirs could find no one to marry late in the game and asked
whether births were too rare. Investigation (headless dynasty sims under
`packages/game_core/tool/`, 16 seeds × 200 years, all-Catholic best case):

- The marriage logic is correct — engine `findMarriageCandidate` and the client
  candidate list both apply §14.1 exactly (unmarried, opposite gender, age ≥ 14,
  gap < 10, **different dynasty**, same religion). Not a bug.
- Global population GROWS; births are not too rare. The real cause is **dynasty
  consolidation**: female-founded lines merge into their husband's dynasty
  (§15.4 spouse inheritance), and — unlike the original — an AI member who finds
  no royal partner had NO fallback (the 50% phantom birth was removed for
  plausibility, see deviations table), so AI lines that can't marry simply stop
  reproducing and die out. Across a game the 30 dynasties collapse to ~3, and
  since a royal match must be from a *different* dynasty, the late-game pool
  evaporates. Sim: by year 1200 only ~2.8 dynasties survive and a dominant
  dynasty's single 14+ members find a partner only ~39% of the time.
- The human is never truly stuck — "Bürgerlich heiraten" (`MarryCommoner`) is
  always available and always accepted (deviations table). The complaint was the
  empty *royal* list, which is the expected consequence of the AI collapse.

**Fix (chosen with the user over restoring the phantom birth or a flat
birth-rate bump):** give AI dynasties the same commoner-marriage fallback the
player already has. In the §14.3 annual loop, an **AI** member who rolls the
~25% marriage attempt but finds no royal candidate now weds a freshly created
commoner (joins the dynasty, rejoins the birth loop) instead of doing nothing;
the wedding is silent (hidden AI internal state, avoids feed clutter). Human
dynasties are untouched — the player still chooses via the menu so a royal match
can be planned for. Sim with the fix: ~6.8 dynasties survive to 1200 and the
partner-availability rate rises to ~96%, with far more controlled population
growth than a birth-rate increase (which left dynasties dying while the
population exploded to ~786). `marry` gained an `announce` flag and the shared
`createCommonerSpouse` helper now backs both `MarryCommoner` and the AI fallback
(RNG-identical, so the player path is unchanged). Tests in `dynasty_test.dart`.

## 2026-06-25 — Merge needs a shared border IS faithful (original-binary check; §6.2)

A user reported he could not "Reiche zusammenlegen" two of his own realms that
lie next to each other across water (adjacent only through a Hafen). First read
of the traced spec suggested the merge adjacency gate added in `c85b2b1` was a
regression — §6.2 of `ORIGINAL_GAME.md` lists the *only* merge gate as "source
owns ≥ 1 tile". **Disassembly of the original `PCKAISER.OVR` overturned that.**
The merge menu handler (`proc_00F462`) builds its candidate list from the SAME
neighbour helper (`0x75e:0x4a4`) as war declaration (`proc_00A5F1`); both reject
an empty list with a "Nachbarn" message ("Sie haben keine Nachbarn !" /
"…nur unmittelbare Nachbarn angreifen !"). That helper is a pure orthogonal
owner-byte tile scan: a realm is a neighbour iff one of its owned tiles
orthogonally touches one of yours. So the original DID require adjacency to
merge; the §6.2 note only described the merge *implementation* (`proc_00F200`,
which alone gates on ≥ 1 tile), missing the candidate-selection gate. The
adjacency gate in `mergeableSlots` is therefore CORRECT — left in place.

Harbour nuance (the user's actual case): an owned Hafen sits on a water tile the
realm owns, so it counts in the adjacency scan like any owned tile and CAN
bridge a one-tile strait (Hafen tile touching the other realm → neighbours →
mergeable). But a harbour does NOT reach across an open-water gap — the original
has no sea/ship adjacency for merge or war (crossing water is the separate ship
mechanic). So two realms only "near" each other across open sea were
un-mergeable in the original too; the clone matches. If we ever want cross-sea
merging it must be a documented DEVIATION (`PROJECT_REQUIREMENTS.md`), not a
"fix". Net code change: clarified the `mergeableSlots` doc comment only;
behaviour unchanged. Regression test `bugfix_v22_harbor_merge_test.dart` pins
both halves (Hafen-bridge mergeable; open-water gap not). (Original RE evidence:
`~/Downloads/pckaiser/ovr_analysis/` — `proc_00F462`/`proc_00A5F1`, helper
`0x75e:0x4a4`.)

## 2026-06-24 — Merge realms held by your own dynasty across different heirs (§6.2)

`mergeableSlots` gated the Handel "Reiche zusammenlegen" on the **same ruler
person** (plain aliasing, §19). But control follows the *dynasty*, not the one
ruler: when a different heir/branch of your house inherits a neighbouring realm
(peaceful inheritance, §15.4), `alignSlotControl` already hands you control of
it (its `humanPlayer` becomes yours) — yet the realm stayed locked out of the
merge menu because its `rulerId` differed. Fix: for a **human** seat the merge
candidacy is now keyed on the controlling **player** (`dynasty.status == human
&& humanPlayer` match), so any adjacent realm your dynasty holds is mergeable
regardless of which heir rules it; AI/free seats keep plain ruler aliasing
(§20.7 — "one ruler, many slots" — unchanged, so AI balance is untouched). A
different *human* player's realm is still rejected (humanPlayer must match).
Control of an heir-ruled realm was already correct (verified) — only the merge
gate was too strict. (`realm_merge.dart`; `bugfix_v21_heir_merge_test.dart`:
control + merge + cross-player rejection. Ships in the same uncommitted 0.1.4
batch as the war-stance change — no separate bump; no save-format or wire
change, only a wider legal-action set.)

## 2026-06-24 — Online wars vs the AI are fought interactively + per-unit war stance (appVersion 0.1.4)

Online, an AI that attacked a human ran the war on the short **war clock**
(`war_round_timeout`, default 10 min): in async play the timeout sweep played
the defender's side with the AI war logic and the war was over before the
player ever opened the app. Three changes, gated behind the new appVersion:

- **Human-vs-AI wars use the full turn timer.** The match service now picks the
  clock by `_warIsHumanVsHuman`: the short war clock only governs a live
  human-vs-human duel; a human fighting an AI gets the normal turn timer
  ("time like a normal turn") so they can fight every round in the war panel at
  their leisure. `null` turn timer ⇒ no deadline. Server-only change; the
  interactive war UI already existed. (`match_service.dart`; two timeout tests.)
- **Per-unit war stance (`TroopStance`).** New additive `Troop.stance`
  (default `holdPosition`; no schema bump — old units default in) and a
  `SetTroopStance` action (allowed mid-war; it touches neither the troop list
  nor `movesLeft`). It steers only an UNATTENDED (autopiloted) war round: when
  the war clock runs out on an idle human (or they left the match),
  `runAiWarMovement` moves that human's units by stance — *hold position*
  defends the base and marches on the enemy capital only once the enemy has no
  troops left; *attack* advances immediately. A player fighting live still
  moves every unit by hand. Client: a "Verhalten im Krieg" toggle per unit in
  the troop sheet, plus a stance chip/toggle in the war panel.
  (`troop.dart`, `military_actions.dart`, `apply_military.dart`, `ai_turn.dart`,
  `menus.dart`, `war_panel.dart`; tests in `bugfix_v21_test.dart`.)
- **AI keeps a home guard.** `runAiWarMovement` reserves the AI side's unit
  nearest the capital and never marches it out (when it has ≥2 units), and
  peacetime repositioning always leaves one unit on the capital — so an AI base
  is never left wholly undefended. (`ai_turn.dart`.)

## 2026-06-23 — Codebase review: bug fixes, hardening & simplification (appVersion 0.1.3)

A full review pass (parallel subsystem audits + adversarial diff review).
All three suites stayed green throughout; new regression tests added.

Bug fixes:
- **Merge carries trade ships at sea.** `mergeRealms` now also moves the
  source realm's `pendingShipReturns` to the target. The vacated source never
  takes another turn, so its outstanding voyages were never credited — the
  staked Taler were silently lost. (`realm_merge.dart`; test in
  `bugfix_v20_test.dart`.)
- **Conquest can't drive a harvest negative.** `transferTile` now clamps the
  grain/cattle harvest shares with `math.min` (like the treasury share); a
  doubled high-value-capital share could exceed the whole stock. (`war.dart`.)
- **Earthquake tolerates a town/building desync.** The town lookup uses a
  null-tolerant loop instead of `firstWhere`, so a desync no longer throws
  mid-event-phase and leaves the world half-mutated. (`events.dart`.)
- **Backend write serialization.** A per-key async lock (`_locked`) serializes
  every read-modify-write of a match document and the shared players file, so
  a turn submission racing the once-a-minute timeout sweep (or concurrent
  player/token writes) can no longer lose an update. `sweepExpired` re-reads
  and re-validates each match under the lock. (`match_service.dart`; test.)
- **Submission events scoped to all controlled realms.** The turn response
  filters emitted events against every realm the seat controls, not just its
  home slot, so a player on a conquered/inherited realm still receives that
  realm's own battle reports and spy reveals. (`match_service.dart`.)
- **API never bare-500s.** `_guard` now wraps non-`ApiException` errors in the
  standard `{data,error}` envelope, so one corrupt match can't take down the
  whole lobby request. (`api.dart`.)
- **Client double-submit guard.** `applyUndoable`/`applyIrreversible`/
  `applyWarAction`/`resolveDecision` now honour the `_busy` re-entry flag, so a
  rapid double-tap online can't fire two concurrent submissions. (Test.)
- **War-panel crash guards.** "Runde beenden" and `_finishSettlement` now catch
  `ActionException` (like their sibling buttons) — an online rejection / double
  tap shows the message instead of crashing. (`war_panel.dart`.)
- **Online poll re-entrancy.** `_refresh` guards against overlapping fetches so
  a stale view can't clobber a newer one. (`online_match_screen.dart`.)

Simplification / dead code:
- Collapsed the two byte-identical troop-marker rebuilds into
  `GameState.rebuildTroopMarkers()`; inlined the `_requireNotAtWarPeacetime`
  pass-through; deduped the backend `turnOrder→player` lookup into
  `MatchRecord.playerByTurnOrder`; sourced the tile-sheet build prices from
  `Building.cost` instead of hardcoded literals.
- Removed dead code: `townAt`, `WorldMap.shipReachable`, the unused
  `warForCurrentPlayer`/`decisionsForCurrent` getters, the unreachable
  "simultaneous annihilation" combat branch, and the unused `resume`/
  `warDeclared` l10n keys.

## 2026-06-23 — Online war playtest fixes (appVersion 0.1.2)

Reported from a human-vs-human online war: the attacked player saw the
normal status (popularity) popup AND a fresh "Krieg!" popup every single
round; a lost war left a huge NEGATIVE treasury and soft-locked the player
(stuck "loading", then trapped in the Kaiser-election bribe popup with no
confirmable button); and a defenceless seat could stall the war.

- **War turns show a round report, not the status popup.** `showRecapAndDecisions`
  now branches when the seated player is a combatant in an active war: it
  replaces the §21.1 status report + recap card with a single
  `showWarReport` of the opponent's actions since this side last acted
  (battles/plunders/outcome), then prompts any decisions. The routine
  stats popup is suppressed mid-war.
- **War report scoped to the latest round.** The recap baseline now advances
  on every `WarEndRound` (server `match_service.submit`, mirrored locally in
  `GameController.endWarRound` for hot-seat), so the per-round report holds
  only the opponent's response — not every battle of the war, re-shown each
  round.
- **"Krieg!" briefing shows once.** `_maybeShowWarAlert` keyed off a fresh
  `warDeclared` in the defender's recap instead of an instance flag (which
  reset every turn online, since the GameScreen is rebuilt per turn) — so it
  appears once and never repeats.
- **War never drives a treasury negative.** `finishSettlement` caps the claim
  cash to what the loser owns, and `transferTile` clamps a conquered tile's
  treasury share (a doubled capital share could exceed the whole purse).
  "Through war you never lose more money than you have."
- **Bribe prompt is answerable when broke.** Backend `electionBribe` validation
  accepts the empty submission with a non-positive treasury (only over-spend
  is rejected); the dialog enables its confirm button (labelled "Ohne
  Bestechung") and clamps sliders to the affordable amount. This was the
  post-war soft-lock.
- **Defenceless war sides are auto-skipped.** `endWarRoundFor` now auto-resolves
  the round of a troopless awaited human (`_skipTrooplessWarSides`) — an
  attacker hands over, anyone else advances — so an empty army never stalls
  the match waiting on a player who can do nothing.
- Tests: new `bugfix_v19_online_war_test.dart` (treasury clamps + broke bribe),
  updated `war_test.dart` for the auto-skip; full game_core + backend suites
  green.

## 2026-06-23

Playtest feedback batch (single change set).

- **Ruleset versioning removed — the app version replaces it.** Games are no
  longer tagged with a `rulesVersion`; every game always plays the latest
  rules. Dropped `currentRulesVersion`, `adoptLatestRules` and the three
  `state.rulesVersion >= n` gates (human-vs-human wars, the 50–80 % claim-cap
  roll, the round-19 winter war end — all now unconditional). A single
  `appVersion` (in `versioning.dart`, mirrored in each `pubspec.yaml`) is the
  shared build identifier: the client sends it with every online turn, the
  server rejects a mismatched build with HTTP **426**, and the match view
  flags `update_required` so the client blocks the turn before it starts.
  `GET /version` now reports `app_version`. `schemaVersion` (JSON shape) is
  untouched. Old saves carrying a `rulesVersion` field still load (the
  decoder ignores it).
- **Kaiser windfall fixed.** Feudal tribute no longer accrues while the
  throne is VACANT (`economy.dart`): with no Kaiser/Sultan to collect it, the
  5 % skim used to pile up through the kaiserless first decade (and any later
  interregnum) and dump a huge hoard on whoever was crowned next — the boost
  that made a freshly crowned Kaiser instantly, unbeatably rich. Tribute now
  only flows once the office is filled. Regression in `turn_pipeline_test`.
- **Action buttons grey out instead of vanishing.** "Truppe ausbilden" and
  "Truppe umrüsten" (and the war "Ganzes Land übernehmen") stay visible and
  disabled when unavailable rather than disappearing — a vanishing button
  shifted the others under the finger and caused mis-taps. The drill button
  is pinned high in the troop sheet (above the come-and-go merge options) so
  spamming it never moves it, and **disbanding a troop now asks for
  confirmation** — a stray tap can no longer destroy a unit.
- **Multi-realm online play works, and the turn order shows it.** A player can
  come to hold several realms (control follows the ruler). The match view now
  lists every realm a seat plays (`controlled_slots`) and the exact realm
  awaited (`awaited_slot`); the turn-order UI lists all of a player's realms
  and names the right one in "… ist am Zug". Found in the audit and fixed:
  the server filtered the state and validated actions against the seat's HOME
  slot only, so a conquered/inherited realm was redacted and unplayable —
  `view()` now filters for the realm actually being played (`your_slot` /
  `_viewSlot`) and `submit()` accepts an action for ANY realm the seat
  controls; a human-vs-human war round drove the home slot instead of the
  awaited war realm (skipping the defender's half) — now the awaited war slot;
  the recap baseline is keyed on the realm actually played; and an out-of-turn
  decision (e.g. an election vote) on a non-home realm is surfaced off-turn
  instead of stalling until that realm's own turn.

## 2026-06-22

Batch of gameplay/UX fixes from playtest feedback (single change set).

- **Rules v7** (universal/ungated, see versioning.dart changelog):
  - **Earthquakes gated to year ≥ 1010** (was 1005) — the protected first
    decade is now fully disaster-free (`firstEarthquakeYear`).
  - **Religion change popularity** is a smaller, FLOORED hit
    (`religionChangePopularityCost` = 25, never below `militarismPopularityFloor`
    = 25) instead of the opaque flat −70 that could crater a realm in one
    (often accidental) tap. The `religionChanged` event now reports the exact
    loss, and the menu asks for confirmation first.
  - **Food satisfaction (§8.4) reworked** — popularity nudges toward a
    food-driven target with a small, bounded, symmetric step
    (`foodSatisfactionStepCap` = 8) instead of the multiplicative crawl, so a
    slumping realm recovers fairly and the mood never swings >~11/turn.
  - **Control follows the ruler** (`alignSlotControl`): a realm whose ruler
    already plays another slot as a human is played by that human even after
    the home dynasty was couped to AI — you regain a retaken realm when your
    own heir is back on its throne. Regression: `bugfix_v17_heir_control_test`.
  - **Human births announce only after naming** — the public `birth` event is
    deferred to the `childName` decision, so rivals see the CHOSEN name a round
    later (online players were seeing the provisional table name, same round).
    Regression: `bugfix_v18_mp_fixes_test`.
  - **`realmOverrun` / `rulerCaptured`** carry whether a HUMAN player was the
    loser, so the client pops a strong "a player has fallen" event to everyone.
  - **AI scripting** (ungated): the AI redeploys troops in peacetime
    (`_repositionTroops`), occasionally sends assassins at a bordering rival
    (`_maybeAssassinate`), and declares war a little more often (~2× chance).
- **Online enemy troops in war** — `visibleStateFor` now keeps the OPPONENT's
  troop list + army size for a war the viewer fights (it only rebuilt map
  markers before, so the online war panel showed no enemy army). Regression:
  `visibility_test` ("reveals the opponent troop list … during war").
- **Online notification spam fixed** — `MatchService._commit` re-pushed a
  `yourDecision` nudge on EVERY commit while a decision sat open (an election
  vote drew one per AI turn). Now only NEW decisions are pushed, at most one
  per player per commit.
- **Online popups reach parity** — strong events (a coronation of THIS player,
  a player losing their realm/ruler) now pop the moment they happen on the
  waiting screen (`OnlineMatchScreen._maybeShowDrama`, deduped by event
  position), not only at the next own turn; "Du bist Kaiser !" is one of them.
- **Event feed/recap** highlights events of OTHER human players (border + bold
  + person badge) so real rivals' moves stand out from AI bookkeeping.
- **In-game Info menu** shows the running game's app + ruleset + save-format
  version (handy online, where the round may have started on another build).
- **Pre-existing cleanups found in the audit**: removed an unused import in
  `economy.dart`; fixed a raw-type lint in `serialization_test`; synced
  `client/pubspec.yaml` `version:` to the displayed `appVersion` (0.1.1) so the
  `app_version_test` sync guard passes.

## 2026-06-19

- **Rules v6** (universal/ungated, see versioning.dart changelog) —
  **trade ships return next turn**. "Handelsschiffe aussenden" (§9.2) was an
  instant 50/50 gamble that credited the treasury in the same action. Now the
  stake leaves the treasury on departure, the outcome is rolled then (so saves
  stay replayable) but is hidden, and the haul lands at the START of the
  realm's next turn — the new `Realm.pendingShipReturns` voyages resolve in
  `_resolveShipReturns` (turn pipeline begin-turn). Departure fires a
  `shipsSent` event; the return fires `shipsReturned` (now the turn-start
  notice of what the ships brought back, shown in the recap card). Hidden info
  like colony ships (`_redactRealm` omits it). Additive JSON field — no schema
  bump. UI: `_investSheet` detail + tutorial "Handel" step updated. Regression
  test: `turn_pipeline_test.dart` ("trade ships return at the start of the
  next round").
- **`fromJson` list-aliasing fix** (no rules/schema change). `WorldMap.fromJson`
  and `Realm.fromJson` built their index-mutated lists with `cast<int>()`, which
  returns a write-through *view* over the decoded JSON rather than a copy — so a
  loaded map's in-place writes (`map.building[i] = …`, `tileCount[b]++`) could
  leak back into the source document (and vice versa), contradicting `copy()`
  and the "cheap to copy" contract. Latent today (every engine entry point
  copies state first) but a real footgun. Now `.toList()` detaches both.
  Regression test: `serialization_test.dart` ("fromJson detaches index-mutated
  lists"). A full audit of the rest of `game_core` (economy, military/war,
  dynasty/offices/espionage, turn pipeline/events/AI, visibility) surfaced no
  other live logic bugs.
- **Rules v5** (universal/ungated, see versioning.dart changelog) —
  **drilled regular ≠ Söldner**: a regular drilled to quality 3 (common
  after the v4 drill-to-99 change) was misidentified as a mercenary because
  several sites keyed off `quality == 3` instead of `garrisonCounted`. Effects
  fixed: the client hid its **drill/retrain buttons** at quality 3 (the
  reported "can only train to level 3" bug — `menus.dart`), reinforcing it
  cost 50 T/man and skipped the quarters check (`applyReinforceTroop`), §7.4
  wages double-counted its men (`runEconomy`), and the troop list mislabelled
  it "(Söldner)". Regression test: `bugfix_v16_drilled_regular_not_soeldner_test.dart`.
- **Server `/version` endpoint** (`backend/lib/src/api.dart`): reports the
  deployed `game_core` `rules_version`/`schema_version` so a stale online
  deployment (server not rebuilt with `--build` / checkout not pulled) can be
  spotted with one `curl`. README "Run the online server" documents it.
- **War sea movement → usable two ways** (folded into rules v5). The
  `[DESIGNED]` sea transport (not in the original — colony ships only
  colonised, ORIGINAL_GAME.md §9.3) was effectively unusable: own-territory
  only, no combat, and the client only tried it as a march fallback that
  rarely left the unit beside a harbour. Now:
  - **Manual steering** (`applyWarMove`): a unit embarks by stepping onto an
    own Hafen, sails open water tile by tile (1 Zug each, like the colony
    ship) and disembarks on any reachable coast. Only a third realm's tiles
    block. Tapping water/coast tiles steers it.
  - **One-shot transport** (`applyWarNavalTransport`): ships a
    harbour-adjacent unit straight to a sea-connected coast; the client
    auto-routes to the connecting harbour (`WorldMap.navalEmbarkTile`) when a
    sea-separated tile is tapped (`_marchToward`).
  Both target own/enemy/neutral coast and **resolve combat on a contested
  landing** (repelled landing stays at the embark coast). Tests:
  `naval_transport_test.dart`. **TODO:** the AI defends a landing but never
  launches its own (its war pathing still treats water as impassable).

## 2026-06-18

- **Rules v4** (universal/ungated, see versioning.dart changelog):
  - **War march over neutral land**: armies may cross unowned (`niemand`)
    land in war, not only own/enemy territory — `applyWarMove` and the AI
    war pathing (`runAiWarMovement` allowed-owners). Third realms still block.
  - **Lost-capital re-seating** (`reseatLostCapitals`, run each round in
    `_startRound`): a realm whose capital tile is lost (war claim,
    earthquake, bankruptcy seizure) takes a new seat — AI auto-picks the
    highest-value own Stadt/Burg/Palast (random among ties); humans get a
    `relocateCapital` decision (free, prompted at turn start).
  - **"Sitz verlegen" any time**: voluntary relocation costs 5,000 T; a
    forced re-seat after a loss is free. (Was: only allowed when lost.)
  - **`humansDefeated` carries `reason`**: the defeat screen now explains the
    cause (internal strife / bankruptcy / succession crisis / conquest /
    extinction) instead of just "no human dynasty". Mechanics unchanged — the
    player can still be eliminated; only the messaging is clearer.
  - **Bankruptcy grace period**: §19.2 no longer forecloses the moment the
    treasury crosses the debt limit. A realm gets `bankruptcyGraceTurns` (3)
    end-of-turns below the limit — warned each turn (`debtWarning`) — to
    recover before tiles are seized. `Realm.debtTurns` tracks the streak,
    resets on recovery.
- **Drill display bug** (client-only): "Truppe ausbilden" showed/gated the
  cost as `5 × men` while the engine charges `5 × men × quality`, so at
  higher quality the enabled button threw "nicht genügend Taler" — it looked
  like a level-3 cap. Fixed the menu to use the real cost. Engine cap was
  already 99.

## 2026-06-10

- **World size**: 30 realms (original layout), max 16 humans.
- **Single game-logic implementation** in pure Dart (`game_core`), shared by
  client and server; backend is Dart shelf (not Node).
- **War termination traced** from `proc_00E097`: ruler capture / mutual
  peace / winter after ~20 rounds; coercion only on ruler capture (§11/§12).
- **Protect-new-players** scoped to *random* deaths only; assassinations
  resolve normally in years 1000–1009.
- **Micro-gaps traced** from the disassembly: setup years ≥ 1011 (§5); exact
  earthquake town damage (§18.1); weight ≡ popularity, one stat,
  `round(stat × (100+S)/82)` capped ×1.05 + ±[1,3] nudge (§8.4); surplus
  clamp [−30, +15], growth divisor 82 (§8.2); religion change −70 popularity
  (§4); guard cap 50 (§13); per-round town normalization (§8.3). War-round
  movement allowance `[DESIGNED]` = normal movement roll. Intel fuzz ±10%
  adopted as final design.
- **Modern features adopted**: hidden info + intel reports, event feed, undo
  within turn, accessibility baseline, named save slots, host-configurable
  online turn timers.
- **Control follows the ruler**: when a slot's ruler pointer is overwritten
  cross-dynasty (conquest §11.2, inheritance §15.4), the slot adopts the new
  ruler's home-dynasty controller (`alignSlotControl`).
- **Post-review fixes**: Hafen build = unowned coastal water adjacent to own
  land (was impossible); plunder guards ownerless tiles; war-resume no longer
  duplicates events or re-runs the interrupted AI's action phase; bribery
  dialog charges the deciding finalist's treasury.
- **Menu parity vs. original** verified; gaps closed: `MarryCommoner`
  ("Bürgerlich heiraten"), Dynastien-Info, Siedlungs-Info, Statistiken.
  Jenkinsfile removed — Jenkins reserved for the V2 backend.
- **Military/UX round**: troop markers encode owner slot (sword vs. shield
  icons); capital pennant; station picker for new units (`RecruitTroops`/
  `HireSoeldner` x/y); Truppenliste; religion options hidden until available;
  dynasty info shows spouse country.
- **War UX rework**: tap-to-select army, tap target to march; war panel with
  Königssitz, live scores, Plündern; recap shows war *results* only.
  `resume` heals saves parked on an AI slot via `advanceUntilHuman`;
  `runAiTurn` got a human-dynasty guard.
- **Online human-vs-human wars (V2 design)**: wars stay blocking/sequential
  (one global `activeWar`) but war-round inputs run on a short war clock
  (default 10 min); expiry falls back to AI war logic per round; explicit
  delegate-to-AI; WAR_STARTED push. Rejected: parallel war track, WEGO
  plans, plain blocking. Details in ARCHITECTURE.md.
- **Full-codebase review round 1** — fixes: war `movesLeft` drops dead
  units' entries; merge/disband forbidden at war; election-bribe validation
  counts only applied gifts; stale decisions resolve as no-ops; `armySize`
  clamped in town death; event log capped (1,000 + `prunedEventCount`);
  chronicle matches by `personId`; earthquake epicenter covers the map;
  election tie-break uses an explicit shuffle tiebreaker; popularity writes
  clamped 0–100. Design: combat formula reworked (defense reduces losses),
  disease mercy rule, AI bribes capped at half treasury, no war against a
  same-ruler slot, Dorf founding counts as randomized for undo.
- **Home screen redesigned + interactive tutorial** (`client/lib/tutorial/`):
  real fixed-seed game (Brandenburg) with a step overlay; standing rule:
  keep `tutorial_steps.dart` in sync with gameplay/UI changes. Credits page;
  original release year corrected to 1992.
- **Claim settlement traced** (`proc_00CC0B`): winner's war score = claim;
  ≥ 0.4 × loser territory → occupied tiles convert; smaller → winner annexes
  adjacent loser tiles at building value, `F` pays the rest 1:1 in Taler.
- **Update-safe versioning introduced**: `schemaVersion` + migration chain in
  `GameState.fromJson`; `rulesVersion` gates (originally pinned per game —
  superseded 2026-06-11 by the latest-rules policy). Newer saves are listed
  as "App aktualisieren".
- **UX feedback round**: troop-creation sheet-context bug fixed; station
  picker reworked; recruit slider caps at affordability; `MarryCommoner`
  always accepted; Info → "Dynastien" hosts the realm list; map tint
  softened, borders + name captions; leaving via Info → "Spiel verlassen".
- **Full-codebase review round 2**: client *seat* concept
  (`GameController.currentSlot` returns the human war side during a war
  pause; menus locked); human-vs-human wars blocked in V1 (engine + UI);
  **rules v2** (see versioning.dart); unconditional fixes: bankruptcy
  garrison double-cut, Ottoman title ladder, `SellGood` amount 0, vacant spy
  targets, marriage age ≥ 14, total extinction → `gameDraw`, stale
  assassination orders pruned, deep-copied decision payloads; visibility
  clears election bribes/votes and war internals for non-participants.

## 2026-06-11

- **Full-codebase review round 3** — **rules v4** (see versioning.dart) plus
  integrity fixes: `foundReplacementDynasty` fully cleans up vanished
  dynasties (children refs, offices via `closeChronicleIfOfficeHolder`,
  aliased slots pass on per §15.4); unknown decision types resolve as no-op;
  `marriageConsent` re-checks eligibility at resolution; stale decisions for
  AI/vacant slots purged; merged-away dynasties set to AI; war snapshots
  matched consume-based by name (`matchedSnapshots`); troop markers refreshed
  on disband/merge; `recapBaselines` persisted in the state. 15 regression
  tests in `bugfix_v4_test.dart`. Deliberate non-fixes: election self-bribes
  (no-op), sole-surviving-realm win semantics, town plunder minting Taler.
- **Rules v5 war overhaul**: decided encounters (winner/loser casualties),
  white peace, claim settlement on every scored victory, `TrainTroop`
  retrain, `MarryCommoner` decoupled from the proposal gate.
- **Rules v6 colony ship** (`SendShip`): traced from manual + `proc_005D2B`
  (flat 700 T, ship consumed); tap-target UX; `WorldMap.shipReachable` BFS.
- **Rules v7**: AI war defender fights back (intercept + counter-march, BFS
  pathing); war panel rework; `DrillTroop` (traced `proc_00A316`: 5 T/man,
  +1 quality, cap 10).
- **About page & latest-rules policy**: every game plays the LATEST ruleset —
  `adoptLatestRules` upgrades `rulesVersion` at the save-load boundary
  (`SaveService.load`); `GameState.fromJson` stays a faithful decoder; gates
  remain for documentation/testability/re-pinning.
- **Colony-ship discoverability**: "Schiff aussenden" also on the own Hafen
  tile sheet with a tile pick; invalid picks toast the engine reason.
- **UX feedback round**: war-goal crosshair removed (capital flag suffices);
  **rules v8** (no per-turn drill limit); peacetime troop relocation removed
  from the tile sheet (Militär → Truppenliste only).
- **Rules v9 (user decisions)**: manually steered colony ships
  (`BuyShip`/`MoveShip`/`ColonizeShip`, 1 Zug per water tile, colonization
  founds a named Dorf; `SendShip` retired); ruler capture resolves at war
  ROUND END (hold the capital) and opens the claim settlement instead of
  swallowing the realm (claim = war score incl. +3,000 capital bonus).
- **Rules v10 original-fidelity round**: every applicable §12 coercion
  option fires; coerced conversion switches the home realm's title ladder
  and divorces incompatible couples (Reformation/Ottoman divorce too); all
  conversions to Islam strip the whole dynasty's Kurfürst seats;
  earthquake/disease garrison losses cut from units. Unversioned fixes:
  realm merge moves ships + intel; stale abdication can't depose a successor
  Kaiser; AI no longer declares war on its own ruler's aliased slot (was an
  uncaught `ActionException` that killed the AI turn); AI harbor picks honor
  own-LAND adjacency; `Rng.nextInt` no longer overflows into negative
  results for bounds ≥ 2³¹ (late-game treasuries). Regression tests in
  `bugfix_v10_test.dart` / `rng_test.dart`.
- **Docs compacted**: decision log moved here from CHECKLIST.md; the
  PROJECT_REQUIREMENTS deviations table now points to the versioning.dart
  changelog for rules-versioned changes.
- **V2-readiness round (rules v11)**: (1) ruler capture must be held
  through the enemy's FULL response round — occupying the capital at a
  round end only *arms* it (`ActiveWar.heldCapitalSlot`, `capitalHeld`
  event); holding at the next round end resolves it; troopless opponents
  resolve immediately. Fixes the v9 asymmetry where an AI seizing a human
  defender's capital won in the same "Runde beenden" tap. (2) War
  round-end orchestration moved into the engine: `endWarRoundWithAi`
  (ai_turn.dart) is the one "AI sides respond, then the round ends" entry
  point for client AND V2 server; `GameController.endWarRound` lost its
  hand-rolled mutation. (3) `completeTurn` throws on an open war (engine
  backstop for server-side validation; the client already disables the
  button). (4) `tool/sim_report.dart` restored (deleted by the previous
  commit but still referenced by README/CHECKLIST); 200-year sim healthy
  (gameWon ~1095, 47 wars, 23 captures). War panel shows armed/besieged
  states for both sides; tests pin the v9–v10 instant capture and cover
  the v11 arm/confirm/disarm/troopless cases.
- **War-balance & defeat round (rules v12, user feedback)**: (1) the
  settlement claim is capped at HALF the loser's territory settlement
  value — the §11.2 war score grows ~quadratically with army strength, so
  any sizeable army's claim used to dwarf the loser's realm (winner
  annexed everything reachable, the cash remainder bankrupted the loser);
  the last tile is now never affordable, so one war can't erase a realm.
  (2) `realmOverrun` event when a settlement leaves the loser with zero
  tiles — both sides get an explicit "everything won/lost" popup
  (war report + recap headline). (3) `advanceUntilHuman` ends the game
  with a `humansDefeated` event the moment no human seat remains (root
  cause of "lost a war, returned ~200 years later as a rich sole ruler":
  after the last human dynasty fell to strife/extinction, the loop
  silently simulated up to 2,000 AI turns and re-seated the player in
  the surviving AI realm); client shows a defeat screen ("Niederlage!").
  (4) UX: steering a colony ship onto a FREE land tile now colonizes it
  in one flow (sail to the nearest adjacent water tile + found the Dorf,
  voyage + 1 Zug) — engine actions unchanged, pure client chaining; the
  human winner's settlement finish shows a war-report popup
  (claim payout / total loss). Tests in `bugfix_v12_test.dart`.

## 2026-06-12

- **UX & balance round (user feedback, rules v13)**: (1) militarism costs
  popularity `[DESIGNED]` — war declaration −5 (attacker), levies
  (recruit/Söldner) −(1 + men/200), both floored at 25 so the §19.1
  strife revolution (< 20) stays food-driven; the traced original (§8.4)
  only knows food satisfaction + balance nudge + religion −70, armies
  hurt the stat merely indirectly, but players expect levies/wars to
  matter. Tuned on multi-seed 200-year sims: war at −10 (or no floor)
  collapsed AI realms into strife 5–9× as often; −5 + floor + a
  popularity-aware AI (§20.8 only wars at ≥ 50) lands at ~3× with a
  healthy world (102 wars, 67 captures, 7 realms alive in 1200). (2) A
  capture victory's claim is at least the loser's CAPITAL tile settlement
  value (overrides the v12 cap): a quick war against a troopless enemy
  yielded a claim below the Burg's 5,000, so the winner couldn't take the
  seat they conquered. Client: turn-start §21.1 status report popup
  (income, Beliebtheit + tier text, buildable fields — shown before
  decisions/recap); event feed redesigned (year groups newest-first,
  chronological top-down within a year, "Wichtig" default filter, icons);
  recap card now chronological (was newest-first, reading "A gewinnt →
  A erklärt Krieg" backwards); top-right vitals stacked vertically with
  Beliebtheit; status-row year never truncates ("Anno 1…"); the troop
  sheet stays open while drilling (rebuilds via ListenableBuilder); the
  war settlement panel is collapsible so it no longer blocks tapping
  northern map tiles.

- **War/espionage round 2 (user feedback, rules v14)**: (1) conquest never
  transfers DEBT — the §11.4 tile treasury share is skipped while the
  loser's treasury is ≤ 0 (annexing an indebted realm's capital used to
  hand the winner a doubled debt share: "won the war, ended −5,000 T").
  (2) `SettlementTakeAll` ("Ganzes Land übernehmen"): one action runs the
  AI's greedy annex loop for a human winner and finishes the settlement;
  the client offers the button when the claim covers the loser's whole
  territory value. (3) Espionage rebalance `[DESIGNED]`: the defense
  catches at most `min(defenseRoll, random(agents+1))` agents (a high
  guard level could wipe whole missions outright — vs a rich AI's 50
  guards ~70% failed before any roll), and success scales with the
  survivors (military `random(50) < min(45, 15+2s)`, assassination
  `random(50) < min(40, 10+s)`); slider hint "mehr Agenten, bessere
  Chancen". (4) Military intel stores spied unit positions; the client
  draws the spied army as faded ghost badges (snapshot of the spy year,
  hidden where live troops are visible) and the tile sheet shows
  "~N Mann <Klasse> — Stand Anno X". (5) Map-bug fix: realm name labels
  now anchor to OWNED land (capital while owned, else the tile nearest
  the territory centroid; no label without land) — a conquered seat no
  longer shows the dead realm's name on the winner's land. (6) War panel
  slimmed: Kriegspunkte scoreboard and the instruction paragraph removed
  (winter rule lives in the round-counter tooltip). Verified existing
  behavior: assassinating a sole-member royal house passes ALL its slots
  to a random living ruler (`dynastyExtinct`, control follows the
  inheritor); with relatives the §15.4 heir priority applies — pinned in
  `bugfix_v14_test.dart`. Sim healthy (67 wars, 6 strife, 2 realms at
  1200).

- **Polish round (user feedback, same day)**: (1) intel reports written
  out as German text (menus `_intelText`: "Spionage Anno X: Schatzkammer
  ~N T, Korn ~N, …"; Dynastien info shows the newest economy AND military
  report instead of raw `unitCount`/`armySize` key dumps). (2) Movement
  scaling vs original VERIFIED — already faithful: §6.3 roll is
  `titleClassEquivalent + random(6)` and titles rise with the §16.2
  prestige score (population, treasury, Häfen/Burgen/Paläste), so bigger
  realms do get more Züge; tutorial + turn report now say so. (3) Failed
  espionage uses the original §13.3 torture wording ("… gesteht unter
  Folter, aus X geschickt worden zu sein !!!"); with caught agents the
  `missionFailed` event is now participants-visible `[DESIGNED]` — the
  TARGET realm learns the sponsor (recap headline), like failed
  assassinations always did; a wiped mission without catches reads
  "konnten nichts in Erfahrung bringen" (§13.1). (4) Human heir choice on
  a ruler's death VERIFIED — already implemented (provisional §15.4 heir
  + `heirChoice` menu for human dynasties with >1 member, re-crowning on
  resolve); positive end-to-end path now pinned in dynasty_test.

- **Inheritance & coercion-timing round (user feedback, same day)**:
  (1) new public `realmInherited` event, emitted from the GAINING house's
  side on both §15.4 cross-dynasty paths (spouse inheritance; extinction →
  random living ruler) with the inherited slot list — the client shows an
  "Erbschaft !" drama popup at the inheritor's turn start, a recap
  headline and a feed line ("Durch Erbfolge fällt X an …"); previously a
  quiet `succession`/`dynastyExtinct` line from the DEAD realm's side was
  all there was, and players only noticed when seated at the new realm.
  (2) Pending decisions born from a war resolution (coercion: Abdanken /
  Kurfürstensitz aberkennen / Bekehrung, convert-or-die for a losing
  human) are prompted IMMEDIATELY after the war report — new shared
  `promptDecisionsFor` in decisions.dart, called after "Runde beenden"
  (capture resolution), settlement finish, take-all and the mid-march
  capture path; they used to wait for the next turn's start (engine
  `ResolveDecision` never required the active turn, so this is
  client-flow only).

- **Release-1 cut + V2 server (user request)**: (1) GitHub link on the
  About page (url_launcher). (2) Versioning consolidated for the first
  release: ALL `rulesVersion` gates removed from engine and client (the
  latest behavior is the only behavior), `currentRulesVersion` reset to
  **1** as the release-1 baseline (pre-release history stays in this
  file), the retired `SendShip` action and the vestigial
  `Troop.drilledThisTurn` flag deleted, old-version-pinned tests removed
  (226 engine tests remain green; sim byte-identical before/after).
  (3) Final review: 5-seed 200-year sims with periodic JSON round-trips —
  no crashes, no drift; stale version markers stripped from comments.
  (4) **V2 online server implemented** (`backend/`): shelf REST API per
  ARCHITECTURE (players, create/join with founder setup + slot
  assignment, per-requester visibleStateFor filtering, turn submission
  incl. out-of-turn ResolveDecision and the endWarRoundWithAi war-round
  entry point, post-war AI resume, win/finish + winner mapping, turn
  deadlines + timeout sweep with AI/default fallbacks, push hooks as a
  logged stub) on a GameStore interface (in-memory + atomic JSON file
  store; PostgreSQL later), Dockerfile; 13 server tests. Client: device
  UUID identity + ApiClient + online lobby (configure server/name,
  create match with timer + share ID, join by ID, list with "Du bist am
  Zug", 20 s polling). Remaining V2 milestone: the in-match play screen —
  async action round-trips (client cannot roll dice; rngSeed never
  leaves the server).

- **V2 online play complete (user request)**: (1) `GameSession` interface
  splits local/online: `LocalGameSession` unchanged in behavior;
  `OnlineGameSession` round-trips every action to the server and maps
  400/403 responses back to `ActionException`, so menus/war/decisions UI
  run unchanged; `GameController`'s action path is async for both modes
  (undo disabled online — the client never rolls dice, `rngSeed` never
  leaves the server). (2) Server submissions return the action's
  visibility-filtered events (client result popups) and move the recap
  baseline at end_turn. (3) Client: `OnlineMatchScreen` (poll while
  waiting, share match ID, prompt out-of-turn decisions, open the game
  screen on your turn; screen pops itself when the turn passes on);
  lobby opens matches. (4) Server URL via
  `--dart-define=PCKAISER_SERVER_URL` (baked-in URL hides the address
  field; manual entry = dev fallback). (5) FCM HTTP-v1 push
  (`FIREBASE_SERVICE_ACCOUNT` base64 env, googleapis_auth) with logged
  fallback; docker-compose + Nginx example + backup cron note in
  backend/deploy/. Still open: human-vs-human war clock (engine rejects
  human-vs-human wars — needs two-sided war-round input) and a
  two-device system test. 226 core + 14 backend + 26 client tests green.

- **Human-vs-human wars + lobby rework (user request, ruleset v2)**:
  (1) Engine: `DeclareWar` against human realms is allowed (gate
  `rulesVersion >= 2`); new additive `ActiveWar.actingSlot` names the
  war side whose input is awaited — attacker first each round (original
  order), the attacker's round end HANDS OVER to a human defender
  (`handWarRoundOver`), the defender's ends the round; war actions from
  the non-acting human side are rejected ("Dein Gegner ist gerade am
  Zug !"); `warActingSlot(state)` resolves the awaited side everywhere
  (settlement → the human winner); entry point `endWarRoundFor(state,
  slot, …)` (used by client session and server submit). (2) Local
  hot-seat: `GameController.currentSlot` keys off `warActingSlot`; every
  acting-side change (incl. war end → back to the paused attacker turn)
  raises the handoff blocker (`_maybeRequestSeatHandoff`); the "Krieg !"
  defender briefing shows once per war; the war panel labels the
  attacker's button "Züge übergeben" and surfaces a human opponent's
  peace wish. (3) Online: the awaited player during a war is the acting
  combatant (war clock `war_round_timeout` unchanged); the timeout sweep
  now runs the AI war logic for the idle side (per the 2026-06-10
  decision) and auto-settles an idle winner's claim; `WAR_STARTED` push
  goes to both human combatants. (4) Lobby rework: match ids are now
  5-letter uppercase room codes (lowercase accepted on lookup; legacy
  UUIDs still valid), `human_count` dropped from creation — players join
  via code (≤ 16) until the creator starts via new
  `POST /matches/:id/start` (403 for non-creators; legacy fixed-size
  matches still auto-start when full); client: room-code join dialog
  (auto-uppercase), waiting room shows the code big + creator's "Spiel
  starten" button (solo start allowed). 230 core + 17 backend + 27
  client tests green.

- **Leave/delete online matches + dev QoL (user request)**: (1) New
  `POST /matches/:id/leave`: waiting + creator → match deleted for
  everyone, otherwise the seat is freed; in a RUNNING game every dynasty
  the player holds falls to the AI (`playerLeft` public event,
  irreversible) — the leaver's open decisions resolve with defaults, a
  war whose awaited side left runs out like a pure AI war
  (`endWarRoundWithAi`/`autoSettleClaim` loop), and an abandoned open
  turn completes via `_resumeAfterWarIfOver` (last human gone →
  `humansDefeated` ends the match); a match with no seats left is
  deleted (`GameStore.deleteMatch`). Lobby list now carries
  `is_creator`; client: leave/delete icon per lobby tile + match-screen
  app-bar action, with status-specific confirmation texts. (2)
  Multiplayer testing on one desktop: `--dart-define=PCKAISER_INSTANCE=2`
  switches the online profile file (`pckaiser_online_2.json`) so a second
  instance registers as its own player (README). (3) Status row: compact
  visual density for logout/undo icons and the end-turn button — the row
  overflowed by 19 px on narrow phones (debug banner over "Anno …";
  release would clip). (4) Action-bar menu "Sonstiges" renamed
  "Dynastie" (EN "Dynasty"), tutorial step text updated. 230 core +
  22 backend + 27 client tests green.
- **Client push notifications + home-screen online list (user request)**:
  server-side FCM existed since the V2 backend; this adds the client
  half. New `client/lib/services/push_service.dart` wrapping
  firebase_core/firebase_messaging: `PushService.init()` in `main()`
  yields null on desktop or without the platform Firebase config, so
  push stays optional end to end (Linux dev builds keep working —
  verified). Permission is asked via the system dialog when online play
  is used: on the home screen with a configured profile and right after
  "Online einrichten"; the token then goes up via the new
  `ApiClient.updatePlayer` (`PATCH /players/:id`,
  `OnlineService.syncPushToken`) and re-uploads on rotation
  (`onTokenRefresh`). Notification taps (cold start + background) carry
  `data.match_id` and open `OnlineMatchScreen` directly. Android wiring:
  google-services Gradle plugin applied **only when
  `client/android/app/google-services.json` exists** (builds never break
  without Firebase), `POST_NOTIFICATIONS` in the manifest; iOS needs
  plist + APNs key (README "Push notifications" documents the full
  Firebase setup incl. server `FIREBASE_SERVICE_ACCOUNT`). Home screen:
  new "Online-Partien" section between the action buttons and the saved
  games — non-finished matches, "Du bist am Zug !" entries first with a
  highlighted icon, 20 s foreground poll like the lobby, tap opens the
  match; errors are silent there (the online screen reports them). 27
  client tests + analyze green.
- **Polish round (user feedback, ruleset v3)**: (1) Hot-seat/turn
  blockers ("Spieler X ist am Zug", victory, busy) moved OUTSIDE the
  game screen's `SafeArea` — inside it the system-inset strips (status
  bar / gesture nav) stayed uncovered and the map shone through on
  devices with edge-to-edge UI. (2) AI build variability `[DEVIATION]`:
  `_pickBuildAction` picked the FIRST matching tile of a row-major map
  scan, so AI realms always built/expanded toward the top-left ("nach
  oben"); now every candidate set (fields, Dorf/Burg/Palast spots,
  Hafen coast tiles, claimable frontier) is collected and a uniformly
  random one is taken — same priorities, unpredictable shape. Ungated
  (AI scripting, not a state rule). (3) Winter war end now reports with
  the original's sentence "Der Krieg musste wegen des hereinbrechenden
  Winters beendet werden" (war report popup + event feed; was a terse
  "Der Winter beendet den Krieg"). (4) **Ruleset v3**: the settlement
  claim cap is rolled per war end at 50–80% of the loser's territory
  value (was a flat 50%, which made every victory against a
  similar-sized realm pay out the same 5000–6000) — old half cap kept
  under `rulesVersion < 3` and covered by a pinned-v2 test in
  `bugfix_v12_test.dart`. (5) Kaiserchronik shows the office holder's
  home country: `ChronicleRecord.slot` (additive JSON field, no schema
  bump) stamped at coronation/record creation; the chronicle sheet
  renders "Name von Land (Jahre)" with a person-dynasty fallback for
  pre-slot saves. 231 core + 27 client + 22 backend tests green.
- **Balance: Kaiser income, drill scaling, merge direction (2026-06-16)**:
  Three balance/UX fixes. (1) Kaiser/Sultan tribute reduced from 10% to
  5% (`economy.dart` `~/ 20`): the accumulated pot gave the Kaiser an
  overwhelming compounding advantage that was near-impossible to overcome.
  (2) Drill cap raised from 10 to 99; drill cost now scales with current
  quality (`5 × men × quality`) so early levels are cheap and high levels
  are expensive; reinforcing regular troops dilutes quality back toward 1
  via a population-weighted average — this means elite units require
  dedicated upkeep and cannot be mass-reinforced without re-training.
  (3) "Reiche zusammenlegen" direction fixed: the acting slot is now the
  SOURCE (it gets vacated) and the selected other slot is the TARGET that
  absorbs everything — previously it was the other way around. 235 tests
  green.
- **Winter off-by-one (test-play follow-up, ruleset v3)**: the winter
  check fired at `war.round >= 20`, but the counter is 0-based and the
  war UI counts "Runde X/20" — wars ran 21 rounds, the panel showed
  "Runde 21/20", and the player never saw the winter message where the
  UI promised it. v3 fires winter when the 20th round ends
  (`round >= 19`); pre-v3 behavior kept under the gate. Natural-flow
  regression test in `war_test.dart` (the old winter test forces
  `round = 21` and would not have caught this). Launcher icons:
  regenerated via `dart run flutter_launcher_icons` after the new
  `client/assets/icon/` images landed — the generated platform mipmaps
  are checked in, so they must be regenerated whenever the source
  images change.
