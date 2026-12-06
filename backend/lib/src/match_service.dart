/// Match orchestration (ARCHITECTURE.md "Turn Flow (online)"): the same
/// game_core pipeline the local client drives, persisted per match. The
/// server validates every submission; clients never mutate state.
library;

import 'dart:async';
import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'championship.dart';
import 'match_templates.dart';
import 'message_service.dart' show seatRef;
import 'models.dart';
import 'push_service.dart';
import 'store.dart';

/// Errors mapped onto HTTP statuses by the API layer: 400 validation,
/// 403 wrong turn/seat, 404 missing. [message] is a KEY into the
/// `api_messages.dart` catalog (formatted with [params] in the request's
/// language by the API layer at response time) — or already-final text,
/// which passes through the catalog unchanged (the engine's localized
/// rule rejections).
class ApiException implements Exception {
  ApiException(this.statusCode, this.message, [this.params]);

  final int statusCode;
  final String message;
  final Map<String, Object?>? params;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// The realm count a match's world is (or will be) built with: the host's
/// choice clamped into the map size's valid range — settings come off the
/// wire, and an out-of-range value must degrade, never 500 the start.
int realmCountFor(MatchSettings settings) {
  final size = MapSize.fromName(settings.mapSize);
  final count = settings.realmCount ?? size.defaultRealmCount;
  return count.clamp(size.minRealmCount, size.maxRealmCount);
}

/// Human seats a match can hold: capped by the realms in play (and the
/// original's 16). Guards joins AND keeps full rooms out of the public
/// discovery list.
int seatCapFor(MatchSettings settings) {
  final realmCount = realmCountFor(settings);
  final cap = realmCount < 16 ? realmCount : 16;
  // A matchmaking room never seats more than its start target — reaching
  // the target starts the match, so the target IS its cap.
  final template = templateFor(settings);
  return template != null && template.seats < cap ? template.seats : cap;
}

/// Matches the SERVER hosts — the matchmaking rooms and the yearly
/// championship: no creator while waiting, never started by hand, and
/// leaving only frees the seat.
bool isServerHosted(MatchSettings settings) =>
    templateFor(settings) != null || settings.championship != null;

/// The room key the client renders a server-hosted match by (localized
/// title + icon, see the client's `room_card.dart`), or null.
String? roomKeyFor(MatchSettings settings) =>
    templateFor(settings)?.key ??
    (settings.championship != null ? 'championship' : null);

/// Seats a server-hosted match is shown against ("9/16"), or null.
int? roomSeatsFor(MatchSettings settings) =>
    templateFor(settings)?.seats ??
    (settings.championship != null ? championshipSeats : null);

class MatchService {
  MatchService(this._store, this._push, {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final GameStore _store;
  final PushService _push;
  final DateTime Function() _clock;

  /// Per-key in-flight operation, chained so the mutations that
  /// read-modify-write one persisted document run one at a time. Without it
  /// two awaited operations on the same match (e.g. a turn submission racing
  /// the once-a-minute timeout sweep) both read the same stored state and
  /// the second save silently overwrites the first — a lost update. Keyed by
  /// canonical match id, plus a single [_playersKey] for the shared players
  /// file. The server runs on one isolate, so an in-process lock suffices.
  final Map<String, Future<void>> _locks = {};
  static const String _playersKey = 'players';

  /// Runs [body] after any prior operation on [key] completes, making the
  /// read-modify-write atomic with respect to other [_locked] calls.
  Future<T> _locked<T>(String key, Future<T> Function() body) async {
    final previous = _locks[key];
    final gate = Completer<void>();
    _locks[key] = gate.future;
    try {
      await previous; // the gate always completes normally — never throws
      return await body();
    } finally {
      gate.complete();
      // Drop the entry once we are the tail so the map can't grow unbounded.
      if (identical(_locks[key], gate.future)) _locks.remove(key);
    }
  }

  final Map<String, Set<Completer<void>>> _changeWaiters = {};

  /// Saves [match] and wakes everyone waiting for it ([viewWhenChanged]).
  Future<void> _saveMatch(MatchRecord match) async {
    match.revision++;
    await _store.saveMatch(match);
    final waiters = _changeWaiters.remove(match.id);
    if (waiters == null) return;
    for (final waiter in waiters) {
      waiter.complete();
    }
  }

  /// Longest wait of one [viewWhenChanged] call. Stays well below the 60 s
  /// proxy read timeout (deploy/nginx.conf.example).
  static const Duration maxChangeWait = Duration(seconds: 25);

  /// Long poll: the [view] as soon as the match differs from revision
  /// [since], or `{unchanged: true}` after [wait]. Must not hold the match
  /// lock: the change it waits for needs that lock.
  Future<Map<String, dynamic>> viewWhenChanged(
    String matchId,
    String playerId, {
    required int since,
    Duration wait = maxChangeWait,
    String? clientAppVersion,
  }) async {
    final id = _canonicalId(matchId);
    // Registered before the read, so no save can slip in between.
    final waiter = Completer<void>();
    _changeWaiters.putIfAbsent(id, () => {}).add(waiter);
    try {
      final match = await _requireMatch(id);
      if (match.playerById(playerId) == null) {
        throw ApiException(403, 'api.notInMatch');
      }
      if (match.revision == since) {
        var changed = true;
        await waiter.future.timeout(wait, onTimeout: () => changed = false);
        if (!changed) return {'unchanged': true, 'revision': since};
      }
    } finally {
      final waiters = _changeWaiters[id];
      waiters?.remove(waiter);
      if (waiters != null && waiters.isEmpty) _changeWaiters.remove(id);
    }
    return view(id, playerId, clientAppVersion: clientAppVersion);
  }

  /// Room codes are read out loud and typed by hand — match them
  /// case-insensitively (legacy UUID ids are left as-is).
  String _canonicalId(String id) => id.length == 5 ? id.toUpperCase() : id;

  // --- Players ----------------------------------------------------------

  static final _playerIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// Upper bounds for the free-form profile strings. Every player shares
  /// one players document that is parsed on each player lookup, so an
  /// unbounded push token or build string (anyone may register) would let
  /// a few requests bloat it until every request crawls. Real FCM tokens
  /// are a few hundred characters, builds look like `1.0.0`.
  static const int maxFcmTokenLength = 4096;
  static const int maxAppVersionLength = 32;

  void _checkProfileLengths({String? fcmToken, String? appVersion}) {
    if ((fcmToken?.length ?? 0) > maxFcmTokenLength ||
        (appVersion?.length ?? 0) > maxAppVersionLength) {
      throw ApiException(400, 'api.badRequest');
    }
  }

  Future<PlayerRecord> registerPlayer({
    String? id,
    required String displayName,
    String? fcmToken,
    String? locale,
  }) {
    if (displayName.trim().isEmpty) {
      throw ApiException(400, 'api.nameRequired');
    }
    // The app sends a UUID. Anything else is refused: an id of `*` (the
    // group-chat address, [ChatMessage.everyone]) turned private messages
    // to that seat into messages to everyone.
    if (id != null && !_playerIdPattern.hasMatch(id)) {
      throw ApiException(400, 'api.badRequest');
    }
    _checkProfileLengths(fcmToken: fcmToken);
    // All players share one document; serialize writes so concurrent
    // registrations / token refreshes don't clobber each other.
    return _locked(_playersKey, () async {
      // Re-registration is the client's rename upsert and passes no
      // token — keep the stored record's token (and original createdAt)
      // or the player silently stops receiving turn pushes.
      final existing = id == null ? null : await _store.player(id);
      final player = PlayerRecord(
        id: id ?? uuidV4(),
        displayName: clampName(displayName),
        fcmToken: fcmToken ?? existing?.fcmToken,
        // Carried over for the same reason as the token: a rename must not
        // silently switch every notification the player turned off back on.
        pushOptOut: existing?.pushOptOut,
        appVersion: existing?.appVersion,
        locale: locale ?? existing?.locale,
        createdAt: existing?.createdAt,
      );
      await _store.savePlayer(player);
      return player;
    });
  }

  /// [pushOptOut] REPLACES the stored opt-out set (the client sends the
  /// full list from its options screen); null leaves it alone. Unknown or
  /// non-optional kinds are dropped — a client build that offers a switch
  /// this server does not know must not be able to mute `your_turn`.
  Future<PlayerRecord> updatePlayer(
    String id, {
    String? displayName,
    String? fcmToken,
    Set<String>? pushOptOut,
    String? appVersion,
    String? locale,
  }) {
    _checkProfileLengths(fcmToken: fcmToken, appVersion: appVersion);
    return _locked(_playersKey, () async {
      final player = await _requirePlayer(id);
      if (appVersion != null && appVersion.isNotEmpty) {
        player.appVersion = appVersion;
      }
      if (displayName != null && displayName.trim().isNotEmpty) {
        player.displayName = clampName(displayName);
      }
      if (fcmToken != null) player.fcmToken = fcmToken;
      if (locale != null) player.locale = locale;
      if (pushOptOut != null) {
        player.pushOptOut
          ..clear()
          ..addAll(pushOptOut.where(PushKind.optional.contains));
      }
      await _store.savePlayer(player);
      return player;
    });
  }

  /// The player a push of [kind] should go to, or null when there is none
  /// — no seat behind the slot, no such player, or (for an OPTIONAL kind)
  /// this player switched it off in Options ▸ Notifications (`[DESIGNED
  /// 2026-08-24, user request]`). The ONE place that gate is applied, so a
  /// muted notification is never sent from any path.
  Future<PlayerRecord?> _pushTarget(String? playerId, String kind) async {
    if (playerId == null) return null;
    final player = await _store.player(playerId);
    if (player == null || !player.wantsPush(kind)) return null;
    return player;
  }

  // --- Match lifecycle ---------------------------------------------------

  /// Creates a match in `waiting` under a fresh 5-letter room code; the
  /// creator takes the first seat and later starts the game explicitly
  /// ([startMatch]) — no fixed player count.
  Future<MatchRecord> createMatch({
    required String playerId,
    required MatchSettings settings,
    required Map<String, dynamic> setup,
  }) async {
    await _requirePlayer(playerId);
    final match = MatchRecord(
      id: await _freshMatchId(),
      settings: settings,
      players: [],
    );
    _seat(match, playerId, setup);
    await _saveMatch(match);
    return match;
  }

  /// An unused room code — retries on the rare collision.
  Future<String> _freshMatchId() async {
    var id = matchCode();
    while (await _store.match(id) != null) {
      id = matchCode();
    }
    return id;
  }

  // --- Matchmaking rooms (match_templates.dart) --------------------------

  /// Lock key for the room bookkeeping — creating the replacement room must
  /// not race a second creator (two rooms of the same kind would split the
  /// players, which is exactly what the templates exist to prevent).
  static const String _templatesKey = 'templates';

  /// Tops the lobby up so every [matchTemplates] entry has exactly one open
  /// room. Called at server start, from the minute sweep and right after a
  /// room started — a started room is replaced immediately.
  Future<void> ensureTemplateMatches() {
    return _locked(_templatesKey, () async {
      final open = await _store.publicWaitingMatches();
      final have = {
        for (final m in open)
          if (m.settings.template != null) m.settings.template,
      };
      for (final template in matchTemplates) {
        if (have.contains(template.key)) continue;
        await _saveMatch(MatchRecord(
          id: await _freshMatchId(),
          settings: template.newSettings(),
          players: [],
        ));
      }
    });
  }

  /// Starts every matchmaking room whose fallback deadline has passed (it
  /// never filled up, so it starts with the humans it has and AI for the
  /// rest), then tops the lobby up. Returns the number of rooms started.
  Future<int> sweepTemplates() async {
    final now = _clock();
    var started = 0;
    for (final candidate in await _store.publicWaitingMatches()) {
      if (templateFor(candidate.settings) == null) continue;
      if (candidate.autoStartAt == null ||
          candidate.autoStartAt!.isAfter(now)) {
        continue;
      }
      final didStart = await _locked(candidate.id, () async {
        // Re-read under the lock like the other sweeps: a join between the
        // scan and the lock may have filled (and started) the room already.
        final match = await _store.match(candidate.id);
        if (match == null ||
            match.status != MatchStatus.waiting ||
            match.players.isEmpty ||
            match.autoStartAt == null ||
            match.autoStartAt!.isAfter(now)) {
          return false;
        }
        await _start(match);
        match.updatedAt = _clock();
        await _saveMatch(match);
        return true;
      });
      if (didStart) started++;
    }
    await ensureTemplateMatches();
    return started;
  }

  // --- Weltmeisterschaft (championship.dart) -----------------------------

  /// Lock key for the championships document — never held while waiting
  /// on a match lock (the reverse nesting, match → championships, happens
  /// when a finished championship match records its ranking).
  static const String _championshipKey = 'championships';

  /// The minute sweep's championship duty: once the year's sign-up window
  /// opens it creates the championship match (not listed in the public
  /// lobby — the client shows it as a banner) and broadcasts the sign-up
  /// announcement ONCE; at the fixed start it starts the match with
  /// everybody who signed up, the rest of the world AI. A start without a
  /// single sign-up deletes the empty match instead. Returns true when the
  /// championship started during this call.
  Future<bool> sweepChampionship() async {
    final now = _clock();
    final year = now.year;
    final startsAt = championshipStart(year);
    if (now.isBefore(startsAt.subtract(championshipSignupWindow))) {
      return false;
    }
    var announce = false;
    final record = await _locked(_championshipKey, () async {
      final stored = await _store.championship(year);
      var changed = stored == null;
      final record = stored ?? ChampionshipRecord(year: year);
      final signupOpen = now.isBefore(startsAt);
      if (signupOpen && record.matchId == null && record.finishedAt == null) {
        final match = MatchRecord(
          id: await _freshMatchId(),
          settings: championshipSettings(year),
          players: [],
          autoStartAt: startsAt,
        );
        await _saveMatch(match);
        record.matchId = match.id;
        changed = true;
      }
      if (signupOpen && record.matchId != null && record.announcedAt == null) {
        record.announcedAt = now;
        announce = changed = true;
      }
      if (changed) await _store.saveChampionship(record);
      return record;
    });
    if (announce) await _push.championshipSignupOpen(year, startsAt);

    final matchId = record.matchId;
    if (now.isBefore(startsAt) || matchId == null) return false;
    // Already played out — its match may since have been reaped by the
    // retention sweep; the record must keep pointing at it.
    if (record.finishedAt != null) return false;
    final started = await _locked(matchId, () async {
      final match = await _store.match(matchId);
      if (match == null || match.status != MatchStatus.waiting) return null;
      if (match.players.isEmpty) {
        await _store.deleteMatch(matchId);
        return null;
      }
      await _start(match);
      match.updatedAt = _clock();
      await _saveMatch(match);
      return match;
    });
    if (started == null) {
      // Nobody signed up — forget the deleted match so the record does not
      // point at nothing.
      if (await _store.match(matchId) == null) {
        await _locked(_championshipKey, () async {
          final current = await _store.championship(year);
          if (current == null ||
              current.matchId != matchId ||
              current.finishedAt != null) {
            return;
          }
          current.matchId = null;
          await _store.saveChampionship(current);
        });
      }
      return false;
    }
    for (final seat in started.players) {
      final player =
          await _pushTarget(seat.playerId, PushKind.championshipStarted);
      if (player != null) await _push.championshipStarted(player, started);
    }
    return true;
  }

  /// One-off (`bin/announce_championship.dart`, run by hand after the app
  /// update is live): the sign-up announcement for players the topic cannot
  /// reach — every player with a push token whose last reported build
  /// predates [championshipTopicSince] (or never reported one). Players on
  /// a newer build are skipped: they got the topic push if they opted in,
  /// and said no otherwise — so nobody is notified twice. A muted
  /// championship kind is respected. Sent at most once per year; returns
  /// the number of players notified, or null when nothing was sent (no
  /// sign-up open, or already sent).
  Future<int?> announceChampionshipToOldBuilds() async {
    final now = _clock();
    final year = now.year;
    final startsAt = championshipStart(year);
    final claimed = await _locked(_championshipKey, () async {
      final record = await _store.championship(year);
      if (record?.matchId == null || !now.isBefore(startsAt)) return false;
      if (record!.oldBuildNoticeAt != null) return false;
      record.oldBuildNoticeAt = now;
      await _store.saveChampionship(record);
      return true;
    });
    if (!claimed) return null;
    var sent = 0;
    for (final player in await _store.allPlayers()) {
      final token = player.fcmToken;
      if (token == null || token.isEmpty) continue;
      if (!player.wantsPush(PushKind.championship)) continue;
      if (!isOlderBuild(player.appVersion, championshipTopicSince)) continue;
      await _push.championshipUpdateNotice(player, year, startsAt);
      sent++;
    }
    return sent;
  }

  /// The championship currently open for sign-up — the client's banner —
  /// or null outside the sign-up window (also once it started: the banner
  /// is for signing up only).
  Future<Map<String, dynamic>?> currentChampionship({String? playerId}) async {
    final now = _clock();
    final startsAt = championshipStart(now.year);
    if (!now.isBefore(startsAt)) return null;
    final matchId = (await _store.championship(now.year))?.matchId;
    if (matchId == null) return null;
    final match = await _store.match(matchId);
    if (match == null || match.status != MatchStatus.waiting) return null;
    return {
      'year': now.year,
      'match_id': match.id,
      'starts_at': startsAt.toIso8601String(),
      'joined': match.players.length,
      'seats': championshipSeats,
      'joined_by_me': playerId != null && match.playerById(playerId) != null,
      'settings': _clientSettings(match.settings),
    };
  }

  /// Every finished championship with its full ranking, newest first — the
  /// client's hall of fame. [playerId] (optional) marks the viewer's lines.
  Future<List<Map<String, dynamic>>> championshipResults(
      {String? playerId}) async {
    final finished = [
      for (final r in await _store.allChampionships())
        if (r.ranking != null) r,
    ]..sort((a, b) => b.year.compareTo(a.year));
    return [
      for (final r in finished)
        {
          'year': r.year,
          'finished_at': r.finishedAt?.toIso8601String(),
          'ranking': [
            for (final s in r.ranking!) s.toClientJson(viewerId: playerId),
          ],
        },
    ];
  }

  bool _hasExited(MatchRecord match, String playerId) =>
      match.championshipExits.any((s) => s.playerId == playerId);

  /// Exits recorded in one go share a step; a later step ranks better.
  int _nextExitStep(MatchRecord match) =>
      match.championshipExits.fold(0, (m, s) => s.step > m ? s.step : m) + 1;

  /// Map tiles held by the realms the seat [turnOrder] plays in [state].
  int _tilesOf(GameState state, int turnOrder) {
    final slots = _controlledSlots(state, turnOrder, 0).toSet();
    var tiles = 0;
    for (final owner in state.map.owner) {
      if (slots.contains(owner)) tiles++;
    }
    return tiles;
  }

  Future<void> _addExit(
    MatchRecord match,
    MatchPlayer seat,
    GameState before, {
    required String reason,
    required int step,
  }) async {
    match.championshipExits.add(ChampionshipStanding(
      playerId: seat.playerId,
      name: (await _store.player(seat.playerId))?.displayName ??
          seat.founderName,
      slot: seat.slot,
      reason: reason,
      year: before.year,
      step: step,
      tiles: _tilesOf(before, seat.turnOrder),
    ));
  }

  /// Records every seat that ruled a realm in [before] and none in [after]
  /// as eliminated (one shared step — they fell in the same commit).
  Future<void> _noteChampionshipEliminations(
      MatchRecord match, GameState before, GameState after) async {
    final step = _nextExitStep(match);
    for (final seat in match.players) {
      if (_hasExited(match, seat.playerId)) continue;
      if (_controlledSlots(before, seat.turnOrder, seat.slot).isEmpty) continue;
      if (_controlledSlots(after, seat.turnOrder, seat.slot).isNotEmpty) {
        continue;
      }
      await _addExit(match, seat, before,
          reason: StandingReason.eliminated, step: step);
    }
  }

  /// The championship match ended: ranks every participant — the winner,
  /// then anybody still ruling land, then the exits from the last to drop
  /// out to the first — and stores the ranking for good (the match itself
  /// is deleted by the retention sweep a month later).
  Future<void> _finishChampionship(MatchRecord match, GameState state) async {
    final last = state.events.isEmpty ? null : state.events.last;
    final winnerOrder = last?.type == 'gameWon'
        ? state.dynasty(last!.slot).humanPlayer
        : null;
    final remaining = [
      for (final seat in match.players)
        if (!_hasExited(match, seat.playerId)) seat,
    ];
    final tiles = {
      for (final seat in remaining) seat: _tilesOf(state, seat.turnOrder),
    };
    // The winner first, the rest by land held. A consistent comparator
    // (compare(a, a) == 0), so the sort never misplaces the winner.
    int key(MatchPlayer seat) =>
        seat.turnOrder == winnerOrder ? 1 << 30 : tiles[seat]!;
    final survivors = [
      for (final seat in remaining)
        if (_controlledSlots(state, seat.turnOrder, seat.slot).isNotEmpty)
          seat,
    ]..sort((a, b) => key(b).compareTo(key(a)));
    final ranking = <ChampionshipStanding>[
      for (final seat in survivors)
        ChampionshipStanding(
          playerId: seat.playerId,
          name: (await _store.player(seat.playerId))?.displayName ??
              seat.founderName,
          slot: seat.slot,
          reason: seat.turnOrder == winnerOrder
              ? StandingReason.winner
              : StandingReason.survived,
          tiles: tiles[seat]!,
        ),
    ];
    // Defensive: a seat without land that somehow was never recorded as an
    // exit still gets a placing (behind the survivors, before the exits).
    final unrecorded = [
      for (final seat in remaining)
        if (!survivors.contains(seat)) seat,
    ];
    final step = _nextExitStep(match);
    for (final seat in unrecorded) {
      await _addExit(match, seat, state,
          reason: StandingReason.eliminated, step: step);
    }
    ranking.addAll([...match.championshipExits]..sort((a, b) {
        final byStep = b.step.compareTo(a.step);
        return byStep != 0 ? byStep : b.tiles.compareTo(a.tiles);
      }));
    for (var i = 0; i < ranking.length; i++) {
      ranking[i].rank = i + 1;
    }
    final year = match.settings.championship!;
    await _locked(_championshipKey, () async {
      final record = await _store.championship(year) ??
          ChampionshipRecord(year: year, matchId: match.id);
      record
        ..ranking = ranking
        ..finishedAt = _clock();
      await _store.saveChampionship(record);
    });
  }

  /// Joins a waiting match (up to 16 human seats). A matchmaking room
  /// starts on its own once full — and is replaced by a fresh open room.
  Future<MatchRecord> joinMatch({
    required String matchId,
    required String playerId,
    required Map<String, dynamic> setup,
  }) async {
    final match = await _locked(_canonicalId(matchId), () async {
      await _requirePlayer(playerId);
      final match = await _requireMatch(matchId);
      if (match.status != MatchStatus.waiting) {
        throw ApiException(400, 'api.matchNotOpen');
      }
      if (match.playerById(playerId) != null) {
        throw ApiException(400, 'api.alreadyJoined');
      }
      if (match.players.length >= seatCapFor(match.settings)) {
        throw ApiException(400, 'api.matchFull');
      }
      // The championship's sign-up closes at its fixed start, even in the
      // up-to-a-minute before the sweep actually starts it.
      if (match.settings.championship != null &&
          match.autoStartAt != null &&
          !_clock().isBefore(match.autoStartAt!)) {
        throw ApiException(400, 'api.matchNotOpen');
      }
      _seat(match, playerId, setup);
      final template = templateFor(match.settings);
      if (template != null) {
        if (match.players.length >= template.seats) {
          // Full — the room starts at once (nobody has to press anything).
          await _start(match);
        } else if (match.players.length >= template.fallbackSeats &&
            match.autoStartAt == null) {
          // Enough players to be worth playing: from here the room starts
          // on a deadline even if the last seats stay empty.
          match.autoStartAt = _clock().add(MatchTemplate.fallbackDelay);
        }
      } else if (match.humanCount != null &&
          match.players.length == match.humanCount) {
        // Legacy fixed-size matches (pre room codes) still auto-start when
        // the last announced seat fills.
        await _start(match);
      }
      match.updatedAt = _clock();
      await _saveMatch(match);
      return match;
    });
    // The lobby must always offer an open room of every kind — replace one
    // that just started (outside the match lock, it takes the room lock).
    if (match.status != MatchStatus.waiting &&
        templateFor(match.settings) != null) {
      await ensureTemplateMatches();
    }
    return match;
  }

  /// Starts a waiting match — only the creator (first seat) may. The
  /// world is built for exactly the joined players; nobody can join a
  /// started game.
  Future<MatchRecord> startMatch({
    required String matchId,
    required String playerId,
  }) {
    return _locked(_canonicalId(matchId), () async {
      await _requirePlayer(playerId);
      final match = await _requireMatch(matchId);
      if (match.status != MatchStatus.waiting) {
        throw ApiException(400, 'api.matchAlreadyStarted');
      }
      // A matchmaking room has no host: it starts when it is full or when
      // its fallback deadline passes, never by hand — the championship on
      // its fixed date.
      if (isServerHosted(match.settings)) {
        throw ApiException(400, 'api.matchStartsAutomatically');
      }
      if (match.players.isEmpty || match.players.first.playerId != playerId) {
        throw ApiException(403, 'api.onlyCreatorStarts');
      }
      await _start(match);
      match.updatedAt = _clock();
      await _saveMatch(match);
      return match;
    });
  }

  /// Leaving a match. Waiting: the creator leaving deletes the whole
  /// match, a joiner just frees their seat. Active: the player's realm(s)
  /// fall to the AI and the game continues without them — if their input
  /// was awaited, the AI resolves it right away (same fallbacks as the
  /// timeout sweep). Finished: the seat is dropped so the match leaves
  /// the player's list. A match nobody is seated in anymore is deleted.
  /// Returns true when the match itself was deleted.
  Future<bool> leaveMatch({
    required String matchId,
    required String playerId,
  }) {
    return _locked(_canonicalId(matchId), () => _leaveMatch(matchId, playerId));
  }

  Future<bool> _leaveMatch(String matchId, String playerId) async {
    final match = await _requireMatch(matchId);
    final seat = match.playerById(playerId);
    if (seat == null) {
      throw ApiException(403, 'api.notInMatch');
    }

    final template = templateFor(match.settings);
    if (match.status == MatchStatus.waiting &&
        isServerHosted(match.settings)) {
      // A matchmaking room (or the championship) belongs to the server, not
      // to its first joiner: leaving only frees the seat, and even an
      // emptied room stays open for the next player instead of being
      // deleted.
      match.players.remove(seat);
      for (var i = 0; i < match.players.length; i++) {
        match.players[i].turnOrder = i;
      }
      // Back below the threshold that armed the fallback start — disarm it,
      // or the room would start understaffed at the old deadline.
      if (template != null && match.players.length < template.fallbackSeats) {
        match.autoStartAt = null;
      }
      match.updatedAt = _clock();
      await _saveMatch(match);
      return false;
    }

    if (match.status == MatchStatus.waiting &&
        match.players.first.playerId == playerId) {
      await _store.deleteMatch(match.id);
      return true;
    }

    if (match.status == MatchStatus.active) {
      await _dropSeatToAi(match, seat, eventType: 'playerLeft');
    } else {
      match.players.remove(seat);
      if (match.status == MatchStatus.waiting) {
        // Keep turnOrder contiguous: _start maps dynasties to the seats'
        // POSITIONAL index (newGame's humanPlayer is 0..n-1), and a later
        // join assigns turnOrder = players.length — a gap would orphan the
        // seat behind it and a reused number would map to the wrong seat.
        for (var i = 0; i < match.players.length; i++) {
          match.players[i].turnOrder = i;
        }
      }
      match.updatedAt = _clock();
    }

    if (match.players.isEmpty) {
      await _deleteEmptiedMatch(match);
      return true;
    }
    await _saveMatch(match);
    return false;
  }

  /// Consecutive timed-out turns after which the creator may kick a seat.
  static const int idleKickThreshold = 3;

  /// Kicks an idle seat and replaces its realm(s) with the AI — creator
  /// only, only once the seat has missed [idleKickThreshold] turns in a
  /// row. Everyone learns about it via a public `playerKicked` event.
  Future<MatchRecord> kickPlayer({
    required String matchId,
    required String requesterId,
    required String targetPlayerId,
  }) {
    return _locked(_canonicalId(matchId), () async {
      await _requirePlayer(requesterId);
      final match = await _requireMatch(matchId);
      if (match.status != MatchStatus.active) {
        throw ApiException(400, 'api.matchNotActive');
      }
      // The championship has no creator — its idle seats are removed by
      // the timeout sweep instead.
      if (_creatorId(match) != requesterId) {
        throw ApiException(403, 'api.onlyCreatorKicks');
      }
      MatchPlayer? target;
      for (final p in match.players) {
        if (p.playerId == targetPlayerId ||
            seatRef(match.id, p.playerId) == targetPlayerId) {
          target = p;
        }
      }
      if (target == null) {
        throw ApiException(404, 'api.playerNotInMatch');
      }
      if (target.playerId == requesterId) {
        throw ApiException(400, 'api.creatorCannotKickSelf');
      }
      if (target.idleTurns < idleKickThreshold) {
        throw ApiException(400, 'api.notIdleEnough');
      }
      await _dropSeatToAi(match, target, eventType: 'playerKicked');
      if (match.players.isEmpty) {
        await _store.deleteMatch(match.id);
      } else {
        await _saveMatch(match);
      }
      return match;
    });
  }

  /// Hands every realm a seat still holds to the AI and removes the seat:
  /// resolves its open decisions with their defaults, flips its dynasties
  /// to AI (emitting [eventType] per realm), runs any now-ownerless war to
  /// its end and lets a half-finished AI turn continue — then commits the
  /// new state. Shared by [leaveMatch] (`playerLeft`) and [kickPlayer]
  /// (`playerKicked`). The caller persists/deletes the record.
  Future<void> _dropSeatToAi(
    MatchRecord match,
    MatchPlayer seat, {
    required String eventType,
  }) async {
    var state = _load(match);
    // A championship placing is decided by who stays in longest — leaving
    // or being kicked ends this seat's run now, before the AI takes over.
    if (match.settings.championship != null &&
        !_hasExited(match, seat.playerId)) {
      await _addExit(match, seat, state,
          reason: eventType == 'playerKicked'
              ? StandingReason.kicked
              : StandingReason.left,
          step: _nextExitStep(match));
    }
    final ignored = <GameEvent>[];
    final war = state.activeWar;
    final warSlot = war == null
        ? null
        : [war.attackerSlot, war.defenderSlot]
            .where((s) => state.dynasty(s).humanPlayer == seat.turnOrder)
            .firstOrNull;
    // Answer the seat's open decisions with their defaults while the
    // dynasty still counts as human (mirrors the timeout sweep).
    for (final d in [...state.pendingDecisions]) {
      if (state.dynasty(d.decidingSlot).humanPlayer != seat.turnOrder) {
        continue;
      }
      state = _apply(
          state,
          ResolveDecision(
              slot: d.decidingSlot, decisionId: d.id, choice: const {}),
          ignored);
    }
    // Leaving or a kick ends the game for this player's statistics.
    await _recordStats(match, state, only: seat, left: true);
    state = _mutate(state, (s, rng, ev) {
      // Control follows the ruler: every dynasty this player holds
      // (after conquests/inheritances) becomes an AI dynasty.
      for (final d in s.dynasties) {
        if (d.status != DynastyStatus.human ||
            d.humanPlayer != seat.turnOrder) {
          continue;
        }
        d.status = DynastyStatus.ai;
        d.humanPlayer = null;
        ev.add(GameEvent(
          year: s.year,
          slot: d.index,
          type: eventType,
          visibility: EventVisibility.public,
        ));
      }
      // A war that now awaits nobody (the dropped side fell to the AI)
      // runs to its end like a pure AI war.
      var guard = 0;
      while (s.activeWar != null && warActingSlot(s) == null && guard++ < 30) {
        if (s.activeWar!.phase == WarPhase.settlement) {
          autoSettleClaim(s, rng, ev);
        } else {
          endWarRoundWithAi(s, rng, ev);
        }
      }
    }, ignored);
    // If it was this seat's turn, the now-AI turn completes and play
    // advances to the next human (or the game ends humansDefeated).
    state = _resumeAfterWarIfOver(state, ignored);
    match.players.remove(seat);
    // The leaver acted: an opponent left alone with an earlier start time
    // gets the same notice as after a delegation.
    await _commit(match, state, notify: true, actorSlot: warSlot);
  }

  void _seat(MatchRecord match, String playerId, Map<String, dynamic> setup) {
    // The setup map comes straight from the request body — a wrong field
    // TYPE is a client error (400), not a server 500.
    final String founderName;
    final String dorfInput;
    final int gender;
    final int? requestedSlot;
    final int? requestedColor;
    try {
      founderName = clampName(setup['founder_name'] as String? ?? '');
      dorfInput = clampName(setup['dorf_name'] as String? ?? '');
      gender = setup['gender'] as int? ?? 0;
      requestedSlot = setup['country_slot'] as int?;
      requestedColor = setup['color'] as int?;
    } on TypeError {
      throw ApiException(400, 'api.badRequest');
    }
    if (founderName.isEmpty) {
      throw ApiException(400, 'api.setupNamesRequired');
    }
    if (gender != 0 && gender != 1) {
      throw ApiException(400, 'api.badRequest');
    }
    final realmCount = realmCountFor(match.settings);
    final taken = {for (final p in match.players) p.slot};
    var slot = requestedSlot;
    if (slot != null) {
      if (slot < 1 || slot > realmCount) {
        throw ApiException(400, 'api.slotInvalid');
      }
      if (taken.contains(slot)) {
        throw ApiException(400, 'api.slotTaken');
      }
    } else {
      // First free slot after a random offset — uniform enough and
      // deterministic to test with a seeded settings RNG is overkill.
      final free = [
        for (var s = 1; s <= realmCount; s++)
          if (!taken.contains(s)) s,
      ];
      free.shuffle();
      slot = free.first;
    }
    // Empty with a random country: the drawn realm's historical village,
    // as in the local setup (the player could not know the realm).
    final dorfName = dorfInput.isEmpty ? cityNames[slot - 1] : dorfInput;
    // A color another seat already picked silently falls back to the
    // slot-derived default instead of rejecting the join — the openSlots
    // hint is best-effort, so two players CAN race for the same swatch.
    // Same fallback for a value outside fully-opaque 32-bit ARGB: the
    // color is display-only but rendered on EVERY player's map, and a
    // doctored client could otherwise seat e.g. an invisible (alpha 0)
    // realm. The swatch list itself is not pinned server-side — future
    // clients may offer more choices without a backend change.
    final takenColors = {
      for (final p in match.players)
        if (p.color != null) p.color,
    };
    final opaque = requestedColor != null &&
        requestedColor >= 0xFF000000 &&
        requestedColor <= 0xFFFFFFFF;
    match.players.add(MatchPlayer(
      playerId: playerId,
      turnOrder: match.players.length,
      slot: slot,
      founderName: founderName,
      gender: gender,
      dorfName: dorfName,
      color: opaque && !takenColors.contains(requestedColor)
          ? requestedColor
          : null,
    ));
  }

  /// All seats filled: build the world and run to the first awaited human
  /// (mirrors the client's LocalGameSession.create).
  Future<void> _start(MatchRecord match) async {
    // A scheduled start (matchmaking room) is spent once the game runs.
    match.autoStartAt = null;
    final humans = [...match.players]
      ..sort((a, b) => a.turnOrder.compareTo(b.turnOrder));
    final setup = GameSetup(
      humans: [
        for (final p in humans)
          HumanPlayerSetup(
            founderName: p.founderName,
            gender: p.gender,
            countrySlot: p.slot,
            dorfName: p.dorfName,
            color: p.color,
          ),
      ],
      // Event years come off the wire like the realm count — floored to the
      // engine minimums, because GameSetup THROWS on a too-early year and
      // that ArgumentError would 500 (and permanently block) every start of
      // this match. The war-start year has no engine minimum; ≥1000 mirrors
      // the client's shared validateEventYears rule.
      reformationYear: match.settings.reformationYear < minEventYear
          ? minEventYear
          : match.settings.reformationYear,
      ottomanYear: match.settings.ottomanYear < minEventYear
          ? minEventYear
          : match.settings.ottomanYear,
      warStartYear:
          match.settings.warStartYear < 1000 ? 1000 : match.settings.warStartYear,
      suggestChildNames: match.settings.suggestChildNames,
      aiDifficulty: AiDifficulty.fromName(match.settings.aiDifficulty),
      ruleset: Ruleset.fromName(match.settings.ruleset),
      mapSize: MapSize.fromName(match.settings.mapSize),
      realmCount: realmCountFor(match.settings),
      seed: match.settings.seed,
    );
    var state = newGame(setup);
    state = startGame(state, Rng(state.rngSeed)).state;
    if (state.dynasty(state.currentPlayer).status != DynastyStatus.human) {
      state = advanceUntilHuman(state, Rng(state.rngSeed)).state;
    }
    _noteTurnStart(state);
    match.status = MatchStatus.active;
    await _commit(match, state, notify: true);
  }

  // --- Views -------------------------------------------------------------

  /// Client-facing settings JSON. A stored template key this build no
  /// longer knows degrades the match to an ordinary one everywhere on the
  /// server (see [templateFor]) — withhold it, or the client would present
  /// a room the server no longer treats as one (no `seats`, creator-owned,
  /// deletable) as a matchmaking room.
  /// The first seat is the creator — they alone may start the match and
  /// kick a permanently idle seat. A WAITING matchmaking room has no
  /// creator at all (it starts on its own); once it runs, its first joiner
  /// takes over the host duties that outlive the start, i.e. kicking. The
  /// championship never has one: nobody holds power over the others, and
  /// the timeout sweep removes idle seats itself ([_autoKickIdle]).
  String? _creatorId(MatchRecord match) {
    if (match.players.isEmpty || match.settings.championship != null) {
      return null;
    }
    if (match.status == MatchStatus.waiting && isServerHosted(match.settings)) {
      return null;
    }
    return match.players.first.playerId;
  }

  Map<String, dynamic> _clientSettings(MatchSettings settings) {
    final json = settings.toJson(includeSeed: false);
    if (templateFor(settings) == null) json.remove('template');
    // The championship renders like a matchmaking room on the client (no
    // start button, seat bar, start line) — under its own room key.
    if (settings.championship != null) json['template'] = 'championship';
    return json;
  }

  /// The match as the requesting participant may see it: metadata plus
  /// the state filtered through `visibleStateFor` — the authoritative
  /// document never leaves the server. [clientAppVersion] is the build the
  /// requesting client runs; when it differs from this server's the view
  /// flags `update_required` so the client blocks the turn before it starts
  /// (the turn submission rejects it authoritatively either way).
  Future<Map<String, dynamic>> view(
    String matchId,
    String playerId, {
    String? clientAppVersion,
  }) async {
    final match = await _requireMatch(matchId);
    final seat = match.playerById(playerId);
    if (seat == null) {
      throw ApiException(403, 'api.notInMatch');
    }
    GameState? state;
    if (match.stateJson != null) {
      state = _load(match);
    }
    final awaited = state == null ? null : _awaitedPlayerId(match, state);
    // The realm this seat's view is filtered for, so the player can see and
    // play (or decide on) whichever of their realms is up — control follows
    // the ruler, so one player can hold several. See [_viewSlot].
    // Null: the seat rules no realm any more and sees a spectator view.
    final playSlot = _viewSlot(state, seat, awaited, playerId);
    // A player id is the player's only credential: others get a stand-in.
    String? idFor(String? id) =>
        id == null || id == playerId ? id : seatRef(match.id, id);
    return {
      'id': match.id,
      'revision': match.revision,
      'status': match.status.name,
      'human_count': match.humanCount,
      // See [_creatorId] — null hides the start and kick buttons.
      'creator_id': idFor(_creatorId(match)),
      // Matchmaking room: how many seats start it, and when it starts even
      // if it never fills (null = not scheduled yet). The championship:
      // its 16 seats and its fixed start.
      'seats': roomSeatsFor(match.settings),
      // Most human seats the match takes (any match) — the waiting room
      // shows "3/6 Plätze". Additive: older clients ignore it.
      'seat_cap': seatCapFor(match.settings),
      'auto_start_at': match.autoStartAt?.toIso8601String(),
      'players': [
        for (final p in match.players)
          {
            'player_id': idFor(p.playerId),
            'display_name':
                (await _store.player(p.playerId))?.displayName ?? p.founderName,
            // Shown in the waiting room, where there is no state with rulers.
            'founder_name': p.founderName,
            'turn_order': p.turnOrder,
            // The seat's HOME slot (where they started).
            'dynasty_index': p.slot,
            // Every realm this seat currently plays — control follows the
            // ruler, so a conquest or inheritance can leave one player on
            // several realms. The turn-order UI lists them all.
            'controlled_slots': _controlledSlots(state, p.turnOrder, p.slot),
            // Consecutive timed-out turns — the creator's UI offers a kick
            // once this reaches [idleKickThreshold].
            'idle_turns': p.idleTurns,
          },
      ],
      'settings': _clientSettings(match.settings),
      'turn_deadline': match.turnDeadline?.toIso8601String(),
      'winner': idFor(match.winnerPlayerId),
      // The realm the client should play/show this turn (see [playSlot]).
      'your_slot': playSlot ?? seat.slot,
      // The exact realm whose input is awaited (may differ from the
      // awaited player's home slot when they hold several realms).
      'awaited_slot': state == null ? null : _awaitedSlot(state),
      'awaited_player_id': idFor(awaited),
      'your_turn': awaited == playerId,
      'server_app_version': appVersion,
      'update_required':
          clientAppVersion != null && clientAppVersion != appVersion,
      'state': state == null
          ? null
          : (playSlot == null
                  ? visibleStateForSpectator(state)
                  : visibleStateFor(state, playSlot))
              .toJson(),
    };
  }

  /// The realm the requesting seat's view is filtered for. On their turn:
  /// the awaited realm (they may hold several — control follows the ruler).
  /// Off-turn: a controlled realm with a pending decision they must answer,
  /// so an out-of-turn decision on a conquered/inherited realm is visible
  /// and promptable instead of stuck until that realm's own turn — else
  /// their home seat while they still rule it, else another realm they
  /// rule. Null when they rule none: the home slot may now belong to
  /// another player or the AI, and filtering for it would reveal that
  /// owner's hidden state.
  int? _viewSlot(
      GameState? state, MatchPlayer seat, String? awaited, String playerId) {
    if (state == null) return seat.slot;
    if (awaited == playerId) return _awaitedSlot(state)!;
    final controlled = _controlledSlots(state, seat.turnOrder, seat.slot);
    for (final d in state.pendingDecisions) {
      if (controlled.contains(d.decidingSlot)) return d.decidingSlot;
    }
    if (controlled.contains(seat.slot)) return seat.slot;
    return controlled.isEmpty ? null : controlled.first;
  }

  /// The realm slots the seat with [turnOrder] currently plays as a human.
  /// Falls back to the seat's [homeSlot] before the world is built (waiting
  /// match) so the lobby still lists everyone's chosen country.
  List<int> _controlledSlots(GameState? state, int turnOrder, int homeSlot) {
    if (state == null) return [homeSlot];
    return [
      for (var s = 1; s <= state.realmCount; s++)
        if (state.dynasty(s).status == DynastyStatus.human &&
            state.dynasty(s).humanPlayer == turnOrder)
          s,
    ];
  }

  Future<List<Map<String, dynamic>>> matchesForPlayer(String playerId) async {
    await _requirePlayer(playerId);
    final matches = await _store.matchesForPlayer(playerId);
    matches.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final result = <Map<String, dynamic>>[];
    for (final m in matches) {
      String? awaited;
      try {
        awaited = m.status == MatchStatus.active && m.stateJson != null
            ? _awaitedPlayerId(m, _load(m))
            : null;
      } catch (_) {
        // One corrupt/legacy match document must not 500 the whole list —
        // the match still shows up, just without the "whose turn" line.
      }
      // War-start info for the lobby line: while a both-live duel waits for
      // its start, NOBODY is awaited — without these fields the list could
      // only say a generic "waiting". Read straight off the state JSON (no
      // full GameState load for a list line).
      final warJson = m.stateJson?['activeWar'] as Map?;
      final warPreparing =
          m.status == MatchStatus.active && warJson?['phase'] == 'preparation';
      final scheduledMs = warJson?['scheduledStartMs'] as int?;
      result.add({
        'id': m.id,
        'status': m.status.name,
        'human_count': m.humanCount,
        'joined': m.players.length,
        // Creator = first seat; a waiting match is deleted (not left)
        // by its creator — drives the lobby's delete/leave labels. A
        // waiting matchmaking room has no creator (see [view]): leaving it
        // only frees the seat, so the row must not offer "delete".
        'is_creator': _creatorId(m) == playerId,
        // Matchmaking room: type, start target and scheduled fallback start.
        // Via [templateFor], not the raw stored key: a template removed in
        // a later build degrades to an ordinary match server-side, and the
        // client must render it as one (delete/leave labels, no seat bar).
        'template': roomKeyFor(m.settings),
        'seats': roomSeatsFor(m.settings),
        'auto_start_at': m.autoStartAt?.toIso8601String(),
        'turn_deadline': m.turnDeadline?.toIso8601String(),
        'your_turn': awaited == playerId,
        // Whose move it is — lets the lists say "Anna ist am Zug" instead
        // of a generic waiting line.
        'awaited_name': awaited == null
            ? null
            : (await _store.player(awaited))?.displayName ??
                m.playerById(awaited)?.founderName,
        // A war preparation is running (the duel start may be what the
        // match is waiting for) — and the agreed start, if the sides
        // found a common warPlan slot.
        'war_preparing': warPreparing,
        'war_scheduled_at':
            warPreparing && scheduledMs != null && scheduledMs > 0
                ? DateTime.fromMillisecondsSinceEpoch(scheduledMs, isUtc: true)
                    .toIso8601String()
                : null,
        // The running war, same keys as the state's `activeWar`. Public
        // parts only: this list is not filtered per seat.
        'war': m.status != MatchStatus.active || warJson == null
            ? null
            : {
                for (final key in const [
                  'attackerSlot',
                  'defenderSlot',
                  'phase',
                  'round',
                  'winnerSlot',
                  'scheduledStartMs',
                ])
                  key: warJson[key],
              },
        'updated_at': m.updatedAt.toIso8601String(),
      });
    }
    return result;
  }

  /// Open public matches anyone may join — the lobby's discovery list.
  /// Carries enough to decide whether to join (settings + how full it is +
  /// who hosts it) but never the game state. Newest first.
  Future<List<Map<String, dynamic>>> publicMatches() async {
    final matches = await _store.publicWaitingMatches();
    // Matchmaking rooms first, in their fixed lobby order (see
    // [matchTemplates]); ordinary player-hosted games after them, newest
    // first. The client renders the two groups as separate sections.
    int rank(MatchRecord m) {
      final template = templateFor(m.settings);
      return template == null ? matchTemplates.length : matchTemplates.indexOf(template);
    }

    matches.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : b.createdAt.compareTo(a.createdAt);
    });
    final result = <Map<String, dynamic>>[];
    for (final m in matches) {
      // A full room can't be joined — advertising it would only hand every
      // tapper a "match is full" error (same cap joinMatch enforces).
      if (m.players.length >= seatCapFor(m.settings)) continue;
      final creatorId = m.players.isEmpty ? null : m.players.first.playerId;
      result.add({
        'id': m.id,
        'status': m.status.name,
        'joined': m.players.length,
        'settings': _clientSettings(m.settings),
        // Matchmaking room: seats that start it, and the scheduled fallback
        // start once enough players are in (null = not scheduled yet).
        'seats': templateFor(m.settings)?.seats,
        'auto_start_at': m.autoStartAt?.toIso8601String(),
        'creator_name': creatorId == null
            ? null
            : (await _store.player(creatorId))?.displayName ??
                m.players.first.founderName,
        'created_at': m.createdAt.toIso8601String(),
      });
    }
    return result;
  }

  /// The country slots already claimed in a waiting match — lets a joiner's
  /// setup screen grey out taken realms (and cap the list at the match's
  /// realm count) before it even tries to join. Purely a UX hint: the join
  /// call still validates authoritatively. Open to anyone, since it reveals
  /// only which of the map's realms are still free, nothing about the game.
  Future<Map<String, dynamic>> openSlots(String matchId) async {
    final match = await _requireMatch(matchId);
    return {
      'status': match.status.name,
      'realm_count': realmCountFor(match.settings),
      'taken_slots': [for (final p in match.players) p.slot],
      'taken_colors': [
        for (final p in match.players)
          if (p.color != null) p.color,
      ],
    };
  }

  // --- Turn submission ---------------------------------------------------

  /// `POST /matches/:id/turn` — either `{action: {...}}` (in-turn action,
  /// war action or pending decision) or `{end_turn: true}`.
  Future<Map<String, dynamic>> submit({
    required String matchId,
    required String playerId,
    String? clientAppVersion,
    String? clientLocale,
    Map<String, dynamic>? actionJson,
    bool endTurn = false,
    int? turnYear,
    int? turnSlot,
  }) {
    return _locked(
        _canonicalId(matchId),
        () => _submit(
              matchId: matchId,
              playerId: playerId,
              clientAppVersion: clientAppVersion,
              clientLocale: clientLocale,
              actionJson: actionJson,
              endTurn: endTurn,
              turnYear: turnYear,
              turnSlot: turnSlot,
            ));
  }

  Future<Map<String, dynamic>> _submit({
    required String matchId,
    required String playerId,
    String? clientAppVersion,
    String? clientLocale,
    Map<String, dynamic>? actionJson,
    bool endTurn = false,
    int? turnYear,
    int? turnSlot,
  }) async {
    final match = await _requireMatch(matchId);
    final seat = match.playerById(playerId);
    if (seat == null) {
      throw ApiException(403, 'api.notInMatch');
    }
    if (match.status != MatchStatus.active) {
      throw ApiException(400, 'api.matchNotActive');
    }
    // A new app version may change the rules — every seat must run the same
    // build before it may take its turn (426 Upgrade Required). null is the
    // internal/test path; the HTTP layer always forwards the client's
    // version. The view's `update_required` flag warns the client first.
    if (clientAppVersion != null && clientAppVersion != appVersion) {
      throw ApiException(426, 'api.updateRequired', {'version': appVersion});
    }
    // Format any engine rejection (ActionException, via coreMessage) in THIS
    // seat's language, not the server's default. messageLocale is a
    // presentation-only global; the apply block below is fully synchronous
    // (no await between here and where the exception is thrown and its
    // message rendered), so a concurrent match's submission cannot race it.
    messageLocale = clientLocale ?? 'de';
    var state = _load(match);
    final awaited = _awaitedPlayerId(match, state);
    // Events emitted by THIS submission — returned to the caller so the
    // client can show its result popups (battle reports, spy reveals).
    final emitted = <GameEvent>[];
    // The realm this submission acts for — handed to `_commit` so a push
    // announcing what the submission just did is not sent back to its own
    // author (the fixed war appointment). Null for a plain end-turn.
    int? actorSlot;

    if (endTurn) {
      // A double tap or a retry after a lost response repeats the end_turn.
      // When the same player is up again (alone against the AI, or holding
      // several realms) it would end their NEXT turn unseen. Older clients
      // send no turn key and keep the old behaviour.
      if (turnYear != null &&
          (turnYear != state.year || turnSlot != state.currentPlayer)) {
        throw ApiException(409, 'api.turnAlreadyEnded');
      }
      if (awaited != playerId) throw ApiException(403, 'api.notYourTurn');
      if (state.activeWar != null) {
        throw ApiException(400, 'api.warBlocksTurn');
      }
      // The recap baseline ("seen up to here") moves when the player ends
      // their turn. What other players did DURING the turn (a marriage
      // answer, a vote) stays owed for the next recap — online they act
      // out of turn. Keyed on the realm actually played (currentPlayer),
      // which equals the home seat for a single-realm player but is the
      // awaited realm for a player who holds several.
      markRecapAfterTurn(state, state.currentPlayer);
      state = _endTurnAndAdvance(state, emitted);
    } else if (actionJson != null) {
      final PlayerAction rawAction;
      try {
        rawAction = PlayerAction.fromJson(actionJson);
      } on Object {
        throw ApiException(400, 'api.badRequest');
      }
      final action = _sanitizeWarPlanTimes(rawAction);
      actorSlot = action.slot;
      // The action must act for a realm this seat currently controls — not
      // only their home slot: control follows the ruler, so a player can
      // come to play several realms (conquest, inheritance).
      if (action.slot < 1 ||
          action.slot > state.realmCount ||
          state.dynasty(action.slot).humanPlayer != seat.turnOrder) {
        // A race, not only a client bug: control of a realm can shift
        // (strife, capture) while a submission is in flight — so the
        // player reads "the game moved on", not "your app is broken".
        throw ApiException(403, 'api.actionNotAwaited');
      }
      if (action is ResolveDecision) {
        // Pending decisions are answered out of turn (ARCHITECTURE
        // "Pending decisions") — the engine validates id and slot.
        state = _apply(state, action, emitted);
        // A warPlan answer may complete the war preparation: apply the
        // start rules. With a turn timer, a both-live duel waits for the
        // deadline (fair start, `_sweepMatch` forces it); without one the
        // early-start rules alone govern.
        if (state.activeWar?.phase == WarPhase.preparation) {
          state = _mutate(
              state,
              (s, rng, ev) => resolveWarPreparation(s, rng, ev,
                  waitWhenAllManual: match.settings.turnTimeoutHours != null),
              emitted);
        }
        // An answer can cost the player the realm whose turn it is (a
        // refused conversion executes the ruler): the AI turn must go on.
        state = _resumeAfterWarIfOver(state, emitted);
      } else if (action is WarPrepPlan &&
          state.activeWar?.phase == WarPhase.preparation &&
          state.activeWar!.isParticipant(action.slot)) {
        // `[DESIGNED 2026-08-09, user request]` Revising the war-start plan
        // (live command vs. autopilot, and the proposed times) is accepted
        // OUT OF TURN for as long as the preparation window runs — like the
        // stance orders below and the warPlan answer above: neither
        // combatant is the awaited player once both have answered. Every
        // revision re-runs the start rules, so newly matching times fix the
        // appointment at once (and `_commit` re-arms the deadline).
        state = _apply(state, action, emitted);
        state = _mutate(
            state,
            (s, rng, ev) => resolveWarPreparation(s, rng, ev,
                waitWhenAllManual: match.settings.turnTimeoutHours != null),
            emitted);
        state = _resumeAfterWarIfOver(state, emitted);
      } else if (action is StartWarNow &&
          state.activeWar?.phase == WarPhase.preparation &&
          state.activeWar!.isParticipant(action.slot)) {
        // `[DESIGNED 2026-10-04, user request]` The sole live side starts
        // the war at once instead of waiting for its start time — out of
        // turn like WarPrepPlan (the engine checks the opponent delegated).
        state = _apply(state, action, emitted);
        state = _resumeAfterWarIfOver(state, emitted);
      } else if (action is ResumeWarCommand &&
          state.activeWar?.phase == WarPhase.rounds &&
          state.activeWar!.isParticipant(action.slot)) {
        // `[DESIGNED 2026-08-24, user request]` Taking command back from the
        // no-show autopilot (war.autoSlots) is accepted OUT OF TURN, like
        // WarPrepPlan during the preparation window: a delegated side is
        // never the awaited player while it stays in autoSlots.
        state = _apply(state, action, emitted);
      } else if ((action is SetTroopStance || isMobilization(action)) &&
          state.activeWar?.phase == WarPhase.preparation &&
          state.activeWar!.isParticipant(action.slot)) {
        // War-preparation troop orders are accepted OUT OF TURN like
        // decisions: both combatants line their units up individually
        // (hold / attack) before the war starts — the defender is never
        // the awaited player during the preparation window, and once both
        // sides answered nobody is. The controlled-realm check above
        // already ran. Mobilization (recruiting, training, relocating) is
        // open to both sides for the same reason, so the attacker is not
        // the only one to arm right before the war.
        state = _apply(state, action, emitted);
      } else {
        if (awaited != playerId) throw ApiException(403, 'api.notYourTurn');
        // No-show bookkeeping (online duel scheduling): ANY interactive
        // input during the war rounds marks this side as present
        // (`war.actedSlots`). A side that never acted before its round
        // clock expires is handed to the autopilot by the sweep.
        final actsInWarRound = state.activeWar?.phase == WarPhase.rounds &&
            state.activeWar!.isParticipant(action.slot);
        // Beyond controlling the realm, the action must act for the realm
        // whose input is actually awaited (the running turn, or the war's
        // acting side). A seat holding several realms may otherwise act for
        // realm B during realm A's turn — doubling B's once-per-turn
        // actions (grain sale, movement points) every year.
        if (action.slot != _awaitedSlot(state)) {
          throw ApiException(403, 'api.actionNotAwaited');
        }
        if (state.activeWar != null &&
            action.slot != state.currentPlayer &&
            !isWarAction(action)) {
          throw ApiException(403, 'api.notYourTurn');
        }
        if (action is WarEndRound) {
          // The engine entry point for awaited war-round input: a
          // human-vs-human attacker hands the round to the defender,
          // otherwise the AI sides respond and the round advances. Drive
          // the AWAITED war slot — for a player who holds several realms
          // that is the warring realm, not necessarily their home seat
          // (a home-seat slot would skip the handover and the defender's
          // half of the round).
          final warSlot = _awaitedSlot(state)!;
          state = _mutate(state,
              (s, rng, ev) => endWarRoundFor(s, warSlot, rng, ev), emitted);
          // Mark the war report "seen up to here" for the side that just
          // finished its round (mirrors the local client's markRecapSeen on
          // endWarRound): the opponent's next round of battles then arrives
          // as a fresh recap, so the turn-start war report shows only what
          // happened since — not every battle of the war, every round. Set
          // before _resumeAfterWarIfOver so a post-war AI advance still lands
          // in this player's next recap card. The report shows only the
          // war, so the rest (births, foreign weddings) stays owed.
          markRecapAfterWarRound(state, warSlot);
        } else {
          state = _apply(state, action, emitted);
        }
        if (actsInWarRound) state.activeWar?.actedSlots.add(action.slot);
        state = _resumeAfterWarIfOver(state, emitted);
      }
    } else {
      throw ApiException(400, 'api.badRequest');
    }

    // The seat showed up and submitted — clear its idle streak (the
    // creator's kick-idle option keys off consecutive timed-out turns).
    seat.idleTurns = 0;
    seat.lastIdleYear = 0;

    await _commit(match, state, notify: true, actorSlot: actorSlot);
    await _saveMatch(match);
    final result = await view(matchId, playerId);
    // Filter the returned events against EVERY realm this seat controls, not
    // just its home slot — control follows the ruler, so a player on a
    // conquered/inherited realm must still receive that realm's own (owner /
    // participants) battle reports and spy reveals. A lost home slot is NOT
    // included: its events belong to its new owner. Public events reach
    // every seat, realm or not.
    final visibleSlots = _controlledSlots(state, seat.turnOrder, seat.slot);
    result['events'] = [
      for (final e in emitted)
        if (e.visibility == EventVisibility.public ||
            visibleSlots.any(e.visibleTo))
          e.toJson(),
    ];
    return result;
  }

  // --- Timeouts ----------------------------------------------------------

  /// Auto-resolves expired awaited input (ARCHITECTURE "Timeouts"):
  /// a war round falls back to the AI war logic, decisions resolve with
  /// their defaults, a turn simply ends with no actions. Players are
  /// never eliminated for idling. Returns the number of matches swept.
  Future<int> sweepExpired() async {
    final now = _clock();
    final expired = await _store.expiredMatches(now);
    var swept = 0;
    for (final stale in expired) {
      // One unsweepable match must not abort the whole run: before this
      // guard a single match whose state threw (corrupt document, engine
      // assertion) killed every LATER match's timeout too — the deployment
      // silently stopped advancing.
      bool didSweep;
      try {
        didSweep = await _locked(stale.id, () async {
          // Re-read under the lock: a turn submitted between the bulk scan
          // above and acquiring this lock may already have advanced the
          // match past its old deadline, so it must no longer be swept.
          final match = await _store.match(stale.id);
          if (match == null ||
              match.status != MatchStatus.active ||
              match.turnDeadline == null ||
              !match.turnDeadline!.isBefore(now)) {
            return false;
          }
          await _sweepMatch(match);
          return true;
        });
      } on Object catch (e, stack) {
        print('[sweep] match ${stale.id} failed: $e\n$stack');
        didSweep = false;
      }
      if (didSweep) swept++;
    }
    swept += await _sweepFrozenMatches();
    await _sendWarStartReminders(now);
    return swept;
  }

  /// Self-heal for matches that carry NO deadline although something is
  /// awaited — they can never be picked up by [sweepExpired] again and are
  /// frozen for good. Known producers: a war whose every side ended up on
  /// the autopilot (nothing awaited, so no clock was armed), and a decision
  /// that handed the running turn to the AI. The root causes are fixed in
  /// [_commit]/[_sweepMatch]/[_submit]; this pass repairs matches that already went
  /// into that state on an older build. Returns how many it revived.
  Future<int> _sweepFrozenMatches() async {
    var revived = 0;
    for (final candidate in await _store.allMatches()) {
      if (candidate.status != MatchStatus.active ||
          candidate.turnDeadline != null ||
          candidate.stateJson == null) {
        continue;
      }
      try {
        // Cheap pre-filter off the raw JSON: a timer-less match legitimately
        // has no deadline while it waits for a human's turn.
        if (_waitsForTurn(candidate.stateJson!)) continue;
        final healed = await _locked(candidate.id, () async {
          final match = await _store.match(candidate.id);
          if (match == null ||
              match.status != MatchStatus.active ||
              match.turnDeadline != null ||
              match.stateJson == null) {
            return false;
          }
          final state = _load(match);
          if (_awaitedSlot(state) != null || _gameOver(state)) {
            return false; // not frozen
          }
          print('[sweep] reviving frozen match ${match.id}');
          await _sweepMatch(match);
          return true;
        });
        if (healed) revived++;
      } on Object catch (e, stack) {
        print('[sweep] reviving ${candidate.id} failed: $e\n$stack');
      }
    }
    return revived;
  }

  bool _waitsForTurn(Map<String, dynamic> stateJson) {
    if (stateJson['activeWar'] != null) return false;
    // Same default as GameState.fromJson, so old documents don't throw here.
    final current = stateJson['currentPlayer'] as int? ?? 1;
    final dynasty = (stateJson['dynasties'] as List)[current - 1] as Map;
    return dynasty['status'] == DynastyStatus.human.name;
  }

  /// ~15 minutes before an AGREED duel start, nudge both live combatants
  /// once ("dein Krieg beginnt in Kürze"). Only for a start time both
  /// sides explicitly chose (warPlan slot matching) — the half-turn
  /// fallback gets no reminder, exactly as before scheduling.
  /// `match.warReminderFor` dedups per start time across sweep runs.
  Future<void> _sendWarStartReminders(DateTime now) async {
    const lead = Duration(minutes: 15);
    // Reuses the expiry scan with a 15-min lookahead: "deadline before
    // now+15min but not yet expired" is exactly the reminder window.
    for (final candidate in await _store.expiredMatches(now.add(lead))) {
      if (candidate.turnDeadline == null ||
          candidate.turnDeadline!.isBefore(now)) {
        continue; // actually expired — sweepExpired handles it
      }
      // One broken match must not cancel the reminders of all later ones.
      try {
        await _remindWarStart(candidate.id, now);
      } on Object catch (e, stack) {
        print('[sweep] war reminder for ${candidate.id} failed: $e\n$stack');
      }
    }
  }

  Future<void> _remindWarStart(String matchId, DateTime now) =>
      _locked(matchId, () async {
        final match = await _store.match(matchId);
        if (match == null ||
            match.status != MatchStatus.active ||
            match.turnDeadline == null ||
            match.turnDeadline!.isBefore(now) ||
            match.warReminderFor == match.turnDeadline) {
          return;
        }
        final state = _load(match);
        final war = state.activeWar;
        final scheduled = war?.scheduledStartMs;
        if (war == null ||
            war.phase != WarPhase.preparation ||
            scheduled == null ||
            scheduled <= 0) {
          return;
        }
        match.warReminderFor = match.turnDeadline;
        await _saveMatch(match);
        for (final slot in [war.attackerSlot, war.defenderSlot]) {
          if (war.autoSlots.contains(slot)) continue;
          final p = await _pushTarget(
              _playerForSlot(match, state, slot), PushKind.warStartSoon);
          if (p != null) await _push.warStartSoon(p, match);
        }
      });

  // --- Retention (ARCHITECTURE.md "Retention") ---------------------------

  /// How long a finished match stays visible in its players' lists (the
  /// result screen) before the retention sweep deletes it.
  static const Duration finishedRetention = Duration(days: 30);

  /// How long an untouched waiting lobby is kept. Nothing of value is lost
  /// on deletion — no game state exists yet.
  static const Duration waitingRetention = Duration(days: 7);

  /// How long a completely silent ACTIVE match is kept. Matches WITH a turn
  /// timer never get this old — the timeout sweep advances them at every
  /// deadline, refreshing `updatedAt` — so in practice this only reaps
  /// timer-less matches whose remaining humans all went silent. Players are
  /// never eliminated for idling, so the bar is deliberately high.
  static const Duration activeRetention = Duration(days: 365);

  /// Warning lead before an active match is deleted: every seat gets a
  /// `MATCH_EXPIRING` push, and the deletion waits at least this long after
  /// the warning so a returning player can always save the match.
  static const Duration activeExpiryWarningLead = Duration(days: 14);

  /// Deletes stale matches (run daily, not in the minute sweep):
  /// finished → [finishedRetention] after the last update (players had the
  /// result in their list the whole time); waiting → [waitingRetention];
  /// active → warned via push at [activeRetention] − [activeExpiryWarningLead]
  /// of silence, deleted [activeExpiryWarningLead] after the warning at the
  /// earliest. Any activity clears a pending warning. Returns the number of
  /// matches deleted.
  Future<int> sweepStale() async {
    final now = _clock();
    var deleted = 0;
    for (final candidate in await _store.allMatches()) {
      final didDelete = await _locked(candidate.id, () async {
        // Re-read under the lock, like sweepExpired: the bulk scan races
        // ordinary match operations.
        final match = await _store.match(candidate.id);
        if (match == null) return false;
        final age = now.difference(match.updatedAt);
        switch (match.status) {
          case MatchStatus.waiting:
            // The championship waits out its whole sign-up window, joins
            // or not — its start is [sweepChampionship]'s business. Only
            // one whose start was missed for good (the sweep handles the
            // current year only, e.g. the server was down past New Year)
            // is reaped, a retention period after its date.
            if (match.settings.championship != null) {
              final startsAt = match.autoStartAt ??
                  championshipStart(match.settings.championship!);
              if (now.difference(startsAt) < waitingRetention) return false;
              await _store.deleteMatch(match.id);
              return true;
            }
            if (age < waitingRetention) return false;
            // Matchmaking rooms take this path too, and should: a room
            // nobody joined for a week is stuck below its start threshold
            // and would block its template forever. Deleting it costs
            // nothing (no game state yet) and [ensureTemplateMatches]
            // immediately opens a fresh one in its place.
            await _store.deleteMatch(match.id);
            return true;
          case MatchStatus.finished:
            if (age < finishedRetention) return false;
            await _store.deleteMatch(match.id);
            return true;
          case MatchStatus.active:
            return _sweepStaleActive(match, now, age);
        }
      });
      if (didDelete) deleted++;
    }
    return deleted;
  }

  /// Warn-then-delete for a silent active match — see [sweepStale].
  Future<bool> _sweepStaleActive(
      MatchRecord match, DateTime now, Duration age) async {
    // Activity since the warning cancels the pending expiry: `updatedAt`
    // moves on every submitted action and every timeout-sweep advance,
    // while saving the warning timestamp itself deliberately does not.
    if (match.expiryWarnedAt != null &&
        match.updatedAt.isAfter(match.expiryWarnedAt!)) {
      match.expiryWarnedAt = null;
      await _saveMatch(match);
    }
    if (age < activeRetention - activeExpiryWarningLead) return false;
    if (match.expiryWarnedAt == null) {
      match.expiryWarnedAt = now;
      await _saveMatch(match);
      for (final seat in match.players) {
        final p = await _store.player(seat.playerId);
        if (p != null) await _push.matchExpiring(p, match);
      }
      return false;
    }
    // Even a match found long past `activeRetention` (e.g. the server was
    // down) gets its full warning lead before deletion.
    if (age < activeRetention ||
        now.difference(match.expiryWarnedAt!) < activeExpiryWarningLead) {
      return false;
    }
    // A stalled championship is ranked as it stands — the match goes, the
    // ranking must stay.
    if (match.settings.championship != null && match.stateJson != null) {
      match.status = MatchStatus.finished;
      await _finishChampionship(match, _load(match));
    }
    await _store.deleteMatch(match.id);
    return true;
  }

  Future<void> _sweepMatch(MatchRecord match) async {
    var state = _load(match);
    final ignored = <GameEvent>[];
    MatchPlayer? idleSeat;
    if (state.activeWar?.phase == WarPhase.preparation) {
      // The war-start reaction window expired: unanswered sides default
      // to the stance autopilot and the war begins — a both-live duel
      // starts exactly at the deadline (fair, nobody misses it), a fully
      // delegated war fast-forwards to its end.
      state = _mutate(
          state,
          (s, rng, ev) => resolveWarPreparation(s, rng, ev, force: true),
          ignored);
      state = _resumeAfterWarIfOver(state, ignored);
    } else if (state.activeWar != null) {
      // The awaited combatant idles: their war round falls back to the
      // AI war logic for this side (ARCHITECTURE "war clock"), then
      // their round end is submitted for them — in a human-vs-human
      // war an idle attacker thereby hands over to the defender. An
      // idle winner's open claim settlement settles like the AI's.
      final idleSlot = warActingSlot(state);
      // No-show rule (online duel scheduling): a duelist who NEVER acted
      // in this war and lets their round clock expire is handed to the
      // stance autopilot for the REST of the war — an absent player would
      // otherwise drag every remaining round out by one short clock each.
      // Applied AFTER this round's classic fallback so the handover
      // semantics of the current round stay intact; only in a duel between
      // two HUMAN seats (a human fighting a real AI realm keeps the full
      // turn clock per round, as before).
      //
      // `[FIX 2026-08-08]` The gate used to be `_warIsHumanVsHuman`, which
      // is false as soon as ONE side has been delegated — so the SECOND
      // absent duelist was never handed over and the war crawled on at a
      // full turn timer per round: a 20-round duel between two absent
      // players took 20 DAYS, with the whole match frozen behind it (a
      // running war blocks every normal turn).
      final noShow = idleSlot != null &&
          _warIsHumanDuel(state) &&
          state.activeWar!.phase == WarPhase.rounds &&
          !state.activeWar!.actedSlots.contains(idleSlot);
      state = _mutate(state, (s, rng, ev) {
        final war = s.activeWar;
        if (war == null) return;
        if (war.phase == WarPhase.settlement) {
          autoSettleClaim(s, rng, ev);
          return;
        }
        if (idleSlot != null) runAiWarMovement(s, idleSlot, rng, ev);
        if (s.activeWar != null) {
          endWarRoundFor(s, idleSlot ?? war.attackerSlot, rng, ev);
        }
        if (noShow) {
          s.activeWar?.autoSlots.add(idleSlot);
          // Lets the side's banner say why the computer took over.
          s.activeWar?.noShowSlots.add(idleSlot);
        }
      }, ignored);
      state = _resumeAfterWarIfOver(state, ignored);
    } else {
      final awaitedSlot = _awaitedSlot(state);
      if (awaitedSlot != null) {
        // The awaited seat never showed up — count this missed turn so the
        // creator can replace a persistently idle player with the AI (in
        // the championship the sweep does so itself, below).
        final humanIndex = state.dynasty(awaitedSlot).humanPlayer;
        idleSeat =
            humanIndex == null ? null : match.playerByTurnOrder(humanIndex);
        // One count per player and year: a player with several realms
        // must not run into the kick after a single missed year.
        if (idleSeat != null && idleSeat.lastIdleYear != state.year) {
          idleSeat.idleTurns += 1;
          idleSeat.lastIdleYear = state.year;
        }
        // Resolve the idle player's pending decisions with their
        // defaults, then end the turn with no actions.
        for (final d in [...state.pendingDecisions]) {
          if (d.decidingSlot != awaitedSlot) continue;
          // A default the engine refuses must not stall the match: the
          // sweep would hit the same refusal on every later pass.
          try {
            state = _apply(
                state,
                ResolveDecision(
                    slot: awaitedSlot, decisionId: d.id, choice: const {}),
                ignored);
          } on ApiException catch (e) {
            print('[sweep] ${match.id}: decision ${d.id} '
                'not resolved: ${e.message}');
          }
        }
        state = _endTurnAndAdvance(state, ignored);
      } else {
        state = _resumeAfterWarIfOver(state, ignored);
      }
    }
    await _commit(match, state,
        notify: true, turnTimedOut: idleSeat != null, rearmExpired: true);
    if (await _autoKickIdle(match, idleSeat)) return;
    await _saveMatch(match);
  }

  /// Championship only: a seat that missed [idleKickThreshold] turns in a
  /// row is kicked automatically — nobody holds the kick button there
  /// ([_creatorId]). Returns true when that emptied (and deleted) the match.
  Future<bool> _autoKickIdle(MatchRecord match, MatchPlayer? seat) async {
    if (match.settings.championship == null ||
        match.status != MatchStatus.active ||
        seat == null ||
        !match.players.contains(seat) ||
        seat.idleTurns < idleKickThreshold) {
      return false;
    }
    await _dropSeatToAi(match, seat, eventType: 'playerKicked');
    if (match.players.isNotEmpty) return false;
    await _deleteEmptiedMatch(match);
    return true;
  }

  /// Deletes a match nobody is seated in anymore. A championship the game
  /// did not end on its own is ranked first — the match goes, the ranking
  /// must stay.
  Future<void> _deleteEmptiedMatch(MatchRecord match) async {
    if (match.settings.championship != null &&
        match.status == MatchStatus.active &&
        match.stateJson != null) {
      match.status = MatchStatus.finished;
      await _finishChampionship(match, _load(match));
    }
    await _store.deleteMatch(match.id);
  }

  // --- Pipeline helpers ----------------------------------------------------

  GameState _load(MatchRecord match) => GameState.fromJson(match.stateJson!);

  GameState _apply(
      GameState state, PlayerAction action, List<GameEvent> emitted) {
    try {
      final result = applyAction(state, action, Rng(state.rngSeed));
      emitted.addAll(result.events);
      return result.state;
    } on ActionException catch (e) {
      throw ApiException(400, e.message);
    }
  }

  GameState _mutate(
    GameState state,
    void Function(GameState, Rng, List<GameEvent>) f,
    List<GameEvent> emitted,
  ) {
    final next = state.copy();
    final rng = Rng(next.rngSeed);
    final events = <GameEvent>[];
    f(next, rng, events);
    next.rngSeed = rng.seed;
    next.events.addAll(events);
    emitted.addAll(events);
    return next;
  }

  GameState _endTurnAndAdvance(GameState state, List<GameEvent> emitted) {
    final ended = completeTurn(state, Rng(state.rngSeed));
    emitted.addAll(ended.events);
    final advanced = advanceUntilHuman(ended.state, Rng(ended.state.rngSeed));
    emitted.addAll(advanced.events);
    _noteTurnStart(advanced.state);
    return advanced.state;
  }

  /// Remembers where a human's turn began (`markRecapAfterTurn` reads it).
  /// An advance that stopped at a war against a human has not reached a
  /// human turn yet.
  void _noteTurnStart(GameState state) {
    if (state.activeWar != null ||
        state.dynasty(state.currentPlayer).status != DynastyStatus.human) {
      return;
    }
    state.turnStartEvent = state.prunedEventCount + state.events.length;
  }

  /// A war that interrupted an AI's turn leaves that turn half-finished
  /// when it ends — complete it and let the remaining AIs play (mirrors
  /// the client's GameController.resumeAfterWar).
  ///
  /// Runs the unattended-war guard first: a war whose every side sits on
  /// the autopilot awaits nobody, so no clock can be armed for it — left
  /// standing it freezes the match for good. Fast-forward it here, at the
  /// one place every war-touching path already funnels through.
  GameState _resumeAfterWarIfOver(GameState state, List<GameEvent> emitted) {
    if (warIsUnattended(state)) {
      state = _mutate(state, fastForwardUnattendedWar, emitted);
    }
    if (state.activeWar != null || _gameOver(state)) return state;
    if (state.dynasty(state.currentPlayer).status == DynastyStatus.human) {
      return state;
    }
    return _endTurnAndAdvance(state, emitted);
  }

  bool _gameOver(GameState state) =>
      state.events.isNotEmpty &&
      const {'gameWon', 'gameDraw', 'humansDefeated'}
          .contains(state.events.last.type);

  /// True when an active war has a HUMAN on both sides (a live duel that runs
  /// on the short war clock). A human-vs-AI war instead uses the normal turn
  /// clock — see [_commit]'s timeout. A side that delegated the war to the
  /// autopilot (`warDefense` decision) no longer counts as human.
  /// How far ahead a proposed duel start may lie. The client's picker
  /// offers the current hour plus 24 h, so anything beyond this window is
  /// a stale clock or a hand-crafted payload. Dropping those keeps the
  /// value inside `DateTime.fromMillisecondsSinceEpoch`'s legal range (an
  /// absurd epoch throws there, and `_commit` would then fail on every
  /// later sweep of that match too) and bounds how far two sides can push
  /// a running match's next deadline — a war blocks every other seat's
  /// turn, so an unbounded appointment parks the whole match.
  static const Duration _warPlanHorizon = Duration(hours: 48);

  /// How far a device clock may lag the server's when it picks "sofort":
  /// a client still in the previous hour may send that hour's top.
  static const Duration _warPlanClockSkew = Duration(minutes: 5);

  /// Checks the start proposals of a war-plan submission. Both carriers
  /// are covered: the [WarPrepPlan] revision and the `warPlan` decision
  /// answer, which use the same `'slots'` payload (epoch ms UTC).
  /// `[DESIGNED 2026-12-04, user request]` A start before the current hour
  /// is rejected (400 `api.warStartPast`), so no appointment lies in the
  /// past. "sofort" is the top of the CURRENT hour and stays allowed, with
  /// [_warPlanClockSkew] for a lagging device clock. Proposals beyond the
  /// horizon are dropped. Nothing else is touched.
  ///
  /// Non-integer entries are dropped here too. `List.cast<int>()` is LAZY —
  /// it never throws where it is written, only where the list is later
  /// walked — so a `'slots': ['x']` payload used to escape this guard and
  /// blow up deep inside the engine (a 500 instead of a rejected value).
  /// The filter therefore tests each element itself.
  PlayerAction _sanitizeWarPlanTimes(PlayerAction action) {
    final now = _clock().toUtc();
    final lagged = now.subtract(_warPlanClockSkew);
    final from =
        DateTime.utc(lagged.year, lagged.month, lagged.day, lagged.hour)
            .millisecondsSinceEpoch;
    final to = now.add(_warPlanHorizon).millisecondsSinceEpoch;
    List<int> keep(List<dynamic> slots) {
      if (slots.any((ms) => ms is int && ms < from)) {
        throw ApiException(400, 'api.warStartPast');
      }
      return [
        for (final ms in slots)
          if (ms is int && ms <= to) ms
      ];
    }

    if (action is WarPrepPlan) {
      final slots = action.slots;
      if (slots == null) return action;
      return WarPrepPlan(
          slot: action.slot, auto: action.auto, slots: keep(slots));
    }
    if (action is ResolveDecision) {
      final raw = action.choice['slots'];
      if (raw is! List) return action;
      return ResolveDecision(
        slot: action.slot,
        decisionId: action.decisionId,
        choice: {...action.choice, 'slots': keep(raw)},
      );
    }
    return action;
  }

  /// A war-preparation deadline must never be armed LONG after it expired:
  /// the next sweep fires it on the spot and the duel begins with no
  /// notice to the side that did not revise. That is reachable only via
  /// the appointment path — the two agreed on a start beyond the window's
  /// fallback and one of them then withdrew it, by which time the fallback
  /// is hours gone. A stale instant buys one war round's clock as grace.
  ///
  /// The CURRENT hour is deliberately exempt: "sofort" is the top of the
  /// answering side's own hour and so always lies a little behind us —
  /// both sides asked for "now" and get it, and a fallback that has only
  /// just run out still fires at once.
  /// `[DESIGNED 2026-10-04, user request]` The least notice a live side
  /// gets when the OPPONENT's hand-over to the computer moves the war start
  /// to the live side's own (possibly long past "sofort") time. Longer than
  /// the 15-minute `WAR_START_SOON` lead, so that reminder still fits.
  static const warStartNotice = Duration(minutes: 30);

  static bool _sameSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  DateTime? _withPrepGrace(DateTime? deadline, MatchRecord match) {
    if (deadline == null) return null;
    final now = _clock();
    if (deadline.isAfter(now.subtract(const Duration(hours: 1)))) {
      return deadline;
    }
    return now.add(Duration(seconds: match.settings.warRoundTimeoutSeconds));
  }

  /// True when [state] continues the same war-clock round as [previous]:
  /// the same running human-vs-human war, phase and round, still awaiting
  /// the same side. A change of clock (a side delegated or took command
  /// back) is a new turn too, so it never inherits the other clock's
  /// deadline.
  bool _sameWarClockTurn(GameState? previous, GameState state) {
    final before = previous?.activeWar;
    final war = state.activeWar;
    if (before == null || war == null) return false;
    if (war.phase == WarPhase.preparation) return false;
    if (before.attackerSlot != war.attackerSlot ||
        before.defenderSlot != war.defenderSlot ||
        before.phase != war.phase ||
        before.round != war.round) {
      return false;
    }
    final slot = _awaitedSlot(state);
    return slot != null &&
        slot == _awaitedSlot(previous!) &&
        _warIsHumanVsHuman(previous) &&
        _warIsHumanVsHuman(state);
  }

  /// True when [state] continues the same normal (peacetime) turn as
  /// [previous]: same year, same realm moving, same awaited realm. Out of
  /// turn answers by other seats keep the awaited player's turn too.
  bool _samePlayerTurn(GameState? previous, GameState state) {
    if (previous == null ||
        previous.activeWar != null ||
        state.activeWar != null) {
      return false;
    }
    final slot = _awaitedSlot(state);
    return slot != null &&
        slot == _awaitedSlot(previous) &&
        previous.year == state.year &&
        previous.currentPlayer == state.currentPlayer;
  }

  bool _warIsHumanVsHuman(GameState state) {
    final war = state.activeWar;
    if (war == null) return false;
    return warSideIsHuman(state, war, war.attackerSlot) &&
        warSideIsHuman(state, war, war.defenderSlot);
  }

  /// True when both combatants are HUMAN SEATS — unlike [_warIsHumanVsHuman]
  /// this stays true once a side has been delegated to the autopilot. It is
  /// what the no-show rule keys on: a duel between two players is the case
  /// where an absent side must be handed over, no matter whether the other
  /// side is already on autopilot.
  bool _warIsHumanDuel(GameState state) {
    final war = state.activeWar;
    if (war == null) return false;
    return state.dynasty(war.attackerSlot).status == DynastyStatus.human &&
        state.dynasty(war.defenderSlot).status == DynastyStatus.human;
  }

  /// Realm slot whose human input the match is waiting for, or null.
  int? _awaitedSlot(GameState state) {
    if (_gameOver(state)) return null;
    if (state.activeWar != null) {
      // The war's acting side (alternates between two human combatants).
      return warActingSlot(state);
    }
    if (state.dynasty(state.currentPlayer).status == DynastyStatus.human) {
      return state.currentPlayer;
    }
    return null;
  }

  String? _awaitedPlayerId(MatchRecord match, GameState state) {
    final slot = _awaitedSlot(state);
    if (slot == null) return null;
    // Control follows the ruler: the slot's dynasty carries the human
    // player index (= turn order) after conquests and inheritances.
    final humanIndex = state.dynasty(slot).humanPlayer;
    if (humanIndex == null) return match.playerBySlot(slot)?.playerId;
    return match.playerByTurnOrder(humanIndex)?.playerId;
  }

  /// Player statistics (since 2026-12-05): counts what is new in [state]
  /// for every seat of [match] (`recordStats` in game_core — the same
  /// bookkeeping the app runs for local games). Never fails the commit.
  ///
  /// [only] with [left]: just that seat, which leaves the game now (its
  /// tracker is closed before the AI takes its realms).
  Future<void> _recordStats(MatchRecord match, GameState state,
      {MatchPlayer? only, bool left = false}) async {
    final context = StatsContext(
      mode: match.settings.championship != null
          ? StatsMode.championship
          : StatsMode.online,
      roomTemplate: match.settings.template,
    );
    final date = _clock().toIso8601String().substring(0, 10);
    // Room codes are reused: the game id keeps a new match apart from an
    // old one under the same code.
    final gameKey = '${match.id}:${state.gameId}';
    for (final seat in only == null ? match.players : [only]) {
      try {
        await _locked('stats:${seat.playerId}', () async {
          final before = await _store.playerStats(seat.playerId);
          final stats =
              before == null ? PlayerStats() : PlayerStats.fromJson(before);
          final after = recordStats(stats, state,
                  gameKey: gameKey,
                  seat: StatsSeat.human(seat.turnOrder),
                  context: context,
                  date: date,
                  left: left)
              .stats
              .toJson();
          if (before != null && jsonEncode(after) == jsonEncode(before)) {
            return;
          }
          await _store.savePlayerStats(seat.playerId, after);
        });
      } catch (e) {
        print('[stats] ${match.id}/${seat.playerId}: $e');
      }
    }
  }

  /// A player's statistics without the per-match bookkeeping (empty
  /// document before the first counted turn).
  Future<Map<String, dynamic>> playerStats(String playerId) async {
    if (await _store.player(playerId) == null) {
      throw ApiException(404, 'api.unknownPlayer');
    }
    final json = await _store.playerStats(playerId);
    return (json == null ? PlayerStats() : PlayerStats.fromJson(json))
        .toPublicJson();
  }

  /// Writes the new state into the record, refreshes status/winner and
  /// the deadline, and sends the pushes for the new situation.
  ///
  /// [rearmExpired]: only the timeout sweep passes true. A commit that
  /// continues the same turn keeps its deadline; an EXPIRED one is re-armed
  /// only by the sweep (so a sweep that left the round unchanged cannot fire
  /// in a loop). Any other commit keeps it expired, and the next sweep ends
  /// the turn.
  Future<void> _commit(
    MatchRecord match,
    GameState state, {
    required bool notify,
    int? actorSlot,
    bool turnTimedOut = false,
    bool rearmExpired = false,
  }) async {
    final previous = match.stateJson == null ? null : _load(match);
    final previousAwaited =
        previous == null ? null : _awaitedPlayerId(match, previous);
    final hadWar =
        match.stateJson != null && (match.stateJson!['activeWar'] != null);
    // Decisions that already existed before this commit were nudged when
    // they first appeared — re-pushing them on every later commit (e.g. on
    // each AI turn while a player's election vote sits open) was the source
    // of the notification spam. Only NEW decisions get a push below.
    final previousDecisionIds = previous == null
        ? const <String>{}
        : {for (final d in previous.pendingDecisions) d.id};

    match.stateJson = state.toJson();
    match.updatedAt = _clock();
    await _recordStats(match, state);
    if (match.settings.championship != null && previous != null) {
      await _noteChampionshipEliminations(match, previous, state);
    }

    if (_gameOver(state)) {
      match.status = MatchStatus.finished;
      match.turnDeadline = null;
      final last = state.events.last;
      if (last.type == 'gameWon') {
        final humanIndex = state.dynasty(last.slot).humanPlayer;
        final winner =
            humanIndex == null ? null : match.playerByTurnOrder(humanIndex);
        if (winner != null) match.winnerPlayerId = winner.playerId;
      }
      if (match.settings.championship != null) {
        await _finishChampionship(match, state);
      }
      return;
    }

    final awaited = _awaitedPlayerId(match, state);
    final turnTimeout = match.settings.turnTimeoutHours == null
        ? null
        : Duration(hours: match.settings.turnTimeoutHours!);
    // Clock selection: the war PREPARATION window runs on the FULL turn
    // timer (user design 2026-07-24 — the reaction window before the duel,
    // and the fallback start when no proposals overlapped; armed even when
    // nobody is awaited, so a both-live start fires exactly at the deadline
    // via the sweep). War ROUNDS of a live human-vs-human duel run
    // on the short war clock; a human fighting an AI (or a delegated
    // opponent) gets the FULL turn clock instead — "time like a normal
    // turn". null turnTimeoutHours ⇒ no deadline (match waits; the
    // preparation then starts via the early-start rules alone).
    final prep = state.activeWar?.phase == WarPhase.preparation;
    final scheduledMs = state.activeWar?.scheduledStartMs;
    // The preparation window is ONE fixed deadline, armed when the war is
    // declared. Later commits during the same preparation (the warPlan
    // answers themselves, out-of-turn decisions) must NOT re-arm it —
    // every answer would otherwise push the "fair start" of a both-live
    // duel another half turn timer into the future.
    final wasPrep = previous?.activeWar?.phase == WarPhase.preparation;
    // The FALLBACK start of this preparation window, remembered on the
    // match: the combatants may revise their appointment while the window
    // runs (`WarPrepPlan`, 2026-08-09), and a WITHDRAWN agreement has to
    // fall back to the fixed declaration deadline — not to a fresh full
    // turn timer, which a pair could otherwise keep pushing forever.
    if (!prep) {
      match.warPrepFallbackDeadline = null;
    } else if (!wasPrep) {
      match.warPrepFallbackDeadline =
          turnTimeout == null ? null : _clock().add(turnTimeout);
    } else if (match.warPrepFallbackDeadline == null &&
        ((previous?.activeWar?.scheduledStartMs ?? 0) <= 0)) {
      // A window opened by a pre-2026-08-09 build: its fixed deadline is
      // whatever was armed BEFORE this commit. Keyed on the PREVIOUS
      // appointment, not the new one — otherwise the very commit that
      // withdraws an agreement mistakes the abandoned appointment for the
      // window's fallback and persists it, so the withdrawal does nothing
      // and no later revision can undo it either.
      match.warPrepFallbackDeadline = match.turnDeadline;
    } else if (match.warPrepFallbackDeadline == null) {
      // Same old-build window, but it WAS sitting on an appointment: the
      // true fallback is unrecoverable, so grant a fresh full turn.
      match.warPrepFallbackDeadline =
          turnTimeout == null ? null : _clock().add(turnTimeout);
    }
    // Whether this commit MOVED the start instant (also keys the
    // re-announcement push below).
    final scheduleChanged = prep &&
        wasPrep &&
        previous?.activeWar?.scheduledStartMs != scheduledMs;
    if (prep && scheduledMs != null && scheduledMs > 0) {
      // The war has a start instant (the sides' agreed slot, or the sole
      // live side's own time): the deadline IS the appointment. It may lie
      // later than the full-turn fallback (the live side chose it) and also
      // works in a match without a turn timer.
      if (wasPrep && !scheduleChanged && match.turnDeadline != null) {
        // Unchanged start: keep the armed deadline. Re-deriving it would
        // re-apply the stale-instant grace / notice floor from "now" and
        // push the start further out on every unrelated commit.
      } else {
        var deadline = _withPrepGrace(
            DateTime.fromMillisecondsSinceEpoch(scheduledMs, isUtc: true),
            match)!;
        // `[DESIGNED 2026-10-04, user request]` A start moved by the side
        // that just handed its war to the computer is the LIVE opponent's
        // own time — possibly a "sofort" picked hours ago. Never let it
        // land sooner than [warStartNotice] from now: the live player gets
        // the push below and must have time to show up.
        if (wasPrep &&
            actorSlot != null &&
            state.activeWar!.autoSlots.contains(actorSlot)) {
          final floor = _clock().add(warStartNotice);
          if (deadline.isBefore(floor)) deadline = floor;
        }
        match.turnDeadline = deadline;
      }
    } else if (prep && wasPrep) {
      // Still preparing, no (longer any) appointment: back to the window's
      // fixed fallback — a revision that withdraws an agreed time must not
      // leave the deadline sitting at the abandoned instant.
      match.turnDeadline = _withPrepGrace(match.warPrepFallbackDeadline, match);
    } else if (!(prep && wasPrep)) {
      final Duration? timeout;
      if (prep) {
        // The full turn timer: the "auto" duel start when no proposals
        // overlapped is a whole turn, not half of one (user design).
        timeout = turnTimeout;
      } else if (state.activeWar != null && _warIsHumanVsHuman(state)) {
        // `[DESIGNED 2026-08-24, user request]` A side's FIRST move of the
        // war gets a DOUBLE war clock. That is the round the no-show rule
        // keys on (`_sweepMatch`: never acted + clock expired ⇒ handed to
        // the autopilot for the rest of the war), and the one a player is
        // most likely to be late for — the duel starts at an appointment
        // made hours earlier, not off their own last move. Every later
        // round runs on the normal clock, so a live duel keeps its pace
        // and the extra grace is granted at most once per side.
        final firstMove =
            !state.activeWar!.actedSlots.contains(_awaitedSlot(state) ?? -1);
        final rounds = match.settings.warRoundTimeoutSeconds;
        timeout = Duration(seconds: firstMove ? rounds * 2 : rounds);
      } else {
        timeout = turnTimeout;
      }
      final kept = match.turnDeadline;
      if ((_sameWarClockTurn(previous, state) ||
              _samePlayerTurn(previous, state)) &&
          kept != null &&
          (!rearmExpired || kept.isAfter(_clock()))) {
        // `[FIX 2026-12-04]` The war clock is a deadline for the side's
        // whole round, armed when the round or the acting side changes —
        // not an idle timer. Re-arming it on every move inside the round
        // cut the double opening clock short at the side's first action
        // (it then counts as having acted) and let a live player stretch
        // a round indefinitely. An already expired deadline is re-armed by
        // the sweep only ([rearmExpired]), so a sweep that left the round
        // unchanged cannot fire in a loop.
        // `[DESIGNED 2026-12-04, user request]` The same holds for a
        // normal turn: its timer runs from the turn's start, so building
        // or answering decisions no longer buys another full turn.
        // `[FIX 2026-12-05]` That includes a commit landing after the
        // deadline but before the minute sweep ran (an action of the
        // awaited player, another seat's out-of-turn answer, a leave):
        // re-arming there handed the awaited player a fresh full timer.
      } else {
        match.turnDeadline = timeout == null || (awaited == null && !prep)
            ? null
            : _clock().add(timeout);
      }
    }

    // Deadlock guard: a RUNNING war that awaits nobody and carries no
    // deadline can never be advanced again by anything — no seat can act
    // on it and the sweep only ever looks at expired deadlines. The
    // unattended-war fast-forward (`_resumeAfterWarIfOver`) makes that
    // unreachable, but the cost of being wrong is a permanently dead match,
    // so arm a short retry instead of trusting it. Applies even without a
    // turn timer: a war nobody can move is not a match "waiting for a
    // player", it is stuck.
    if (match.status == MatchStatus.active &&
        state.activeWar != null &&
        awaited == null &&
        match.turnDeadline == null) {
      match.turnDeadline = _clock().add(const Duration(minutes: 1));
    }

    // Duel scheduling: the moment BOTH warPlan answers are in, tell both
    // sides when the duel starts — their agreed slot, or the fallback
    // deadline when no proposals overlapped. Fires exactly once (on the
    // SECOND answer: the previous state still had a warPlan decision, this
    // one has none). Not gated on a turn timer — without one the war begins
    // at once, so the waiting side (typically the attacker, who chose first)
    // still learns the other has now chosen (start ⇒ now). The prep-deadline
    // SWEEP also consumes unanswered warPlan decisions (force-delegating the
    // no-show), but there the war has just STARTED — announcing a start time
    // then would be stale; that path only exists with a turn timer while the
    // war has left preparation, hence the (prep || no-timer) gate. Sent
    // before the awaited-null return below: during a both-live wait nobody
    // is awaited.
    //
    // `[DESIGNED 2026-08-09, user request]` A REVISED plan (`WarPrepPlan`)
    // re-announces the same way whenever it actually MOVES the start: two
    // sides who first found no common time and then widened their offers
    // must learn their new appointment, and a withdrawn agreement must be
    // taken back. Only on a real change of the agreed instant, so
    // fiddling with the offers spams nobody.
    //
    // `[DESIGNED 2026-10-04, user request]` So does a side switching
    // between live command and the computer: the opponent learns that the
    // start is now theirs alone (or shared again), even when the instant
    // itself stays the same.
    final delegationChanged = prep &&
        wasPrep &&
        !_sameSet(previous?.activeWar?.autoSlots ?? const <int>{},
            state.activeWar!.autoSlots);
    if (notify &&
        state.activeWar != null &&
        (prep || match.settings.turnTimeoutHours == null) &&
        previous != null &&
        (scheduleChanged ||
            delegationChanged ||
            (previous.pendingDecisions.any((d) => d.type == 'warPlan') &&
                !state.pendingDecisions.any((d) => d.type == 'warPlan')))) {
      final war = state.activeWar!;
      final agreed = scheduledMs != null && scheduledMs > 0;
      // The armed deadline is the true start (it may carry the notice
      // floor or the stale-instant grace on top of the slot itself).
      final start = match.turnDeadline ??
          (agreed
              ? DateTime.fromMillisecondsSinceEpoch(scheduledMs, isUtc: true)
              : _clock());
      for (final slot in [war.attackerSlot, war.defenderSlot]) {
        // `[DESIGNED 2026-08-24, user request]` Only the WAITING side is
        // pushed. The appointment is fixed by a submission — the side that
        // just sent it (normally the defender, who answers second) reads
        // the matched time in the confirmation dialog the moment they tap
        // "confirm", so a push to them is pure noise. `actorSlot` is null
        // on the sweep path, where nobody submitted anything and both
        // sides are told.
        if (slot == actorSlot) continue;
        final p = await _pushTarget(
            _playerForSlot(match, state, slot), PushKind.warStartFixed);
        if (p != null) {
          await _push.warStartFixed(p, match, start,
              agreed: agreed,
              toAttacker: slot == war.attackerSlot,
              opponentDelegated:
                  war.autoSlots.contains(war.opponentOf(slot)));
        }
      }
    }

    if (!notify || awaited == null) return;
    if (state.activeWar != null && !hadWar) {
      // The attacked human learns about a fresh war (ARCHITECTURE
      // "war clock").
      final war = state.activeWar!;
      for (final slot in [war.attackerSlot, war.defenderSlot]) {
        // Whoever declared it knows, and the text addresses the attacked.
        if (slot == actorSlot) continue;
        final p = await _pushTarget(
            _playerForSlot(match, state, slot), PushKind.warStarted);
        if (p != null) await _push.warStarted(p, match);
      }
    } else if (awaited != previousAwaited || turnTimedOut) {
      // After a missed turn the same player may be up again (last human).
      final player = await _store.player(awaited);
      if (player != null) await _push.yourTurn(player, match);
    }
    // Out-of-turn decisions get their own nudge — but only once, when the
    // decision first appears (see previousDecisionIds), never re-pushed on
    // every subsequent commit.
    final notified = <String>{};
    for (final d in state.pendingDecisions) {
      if (previousDecisionIds.contains(d.id)) continue;
      final decider = _playerForSlot(match, state, d.decidingSlot);
      // At most one decision nudge per player per commit, even when an
      // election creates several decisions for the same seat at once.
      if (decider != null && decider != awaited && notified.add(decider)) {
        final p = await _store.player(decider);
        if (p != null) await _push.yourDecision(p, match);
      }
    }
  }

  String? _playerForSlot(MatchRecord match, GameState state, int slot) {
    final humanIndex = state.dynasty(slot).humanPlayer;
    if (humanIndex == null) return null;
    return match.playerByTurnOrder(humanIndex)?.playerId;
  }

  // --- Lookups -----------------------------------------------------------

  Future<PlayerRecord> _requirePlayer(String id) async {
    final player = await _store.player(id);
    if (player == null) throw ApiException(404, 'api.unknownPlayer');
    return player;
  }

  Future<MatchRecord> _requireMatch(String id) async {
    final match = await _store.match(_canonicalId(id));
    if (match == null) throw ApiException(404, 'api.unknownMatch');
    return match;
  }
}
