import 'package:game_core/game_core.dart';

import 'api_client.dart';
import 'game_session.dart';

/// One online match seat: the state is the SERVER's per-seat filtered
/// copy; every action round-trips through `/matches/:id/turn` and the
/// response replaces the local copy. Server rejections (400/403) carry
/// the engine's player-facing German messages and are rethrown as the
/// same [ActionException] the local engine throws — the entire game UI
/// works unchanged on top.
class OnlineGameSession implements LiveGameSession {
  OnlineGameSession({
    required this.api,
    required this.matchId,
    required this.playerId,
    required Map<String, dynamic> view,
  }) : _state = GameState.fromJson(
         (view['state'] as Map).cast<String, dynamic>(),
       ),
       _yourTurn = view['your_turn'] == true,
       _turnDeadline = _deadlineOf(view),
       _revision = view['revision'] as int?,
       _awaitedName = _awaitedNameOf(view),
       _playerNames = _playerNamesOf(view),
       yourSlot = view['your_slot'] as int,
       turnTimeoutHours =
           (view['settings'] as Map?)?['turn_timeout_hours'] as int? {
    if (_yourTurn) seenEvents = _eventEnd;
  }

  final ApiClient api;
  final String matchId;
  final String playerId;

  /// The seat's realm slot (1–30).
  @override
  final int yourSlot;

  /// Host setting `turn_timeout_hours` (null = no turn timer) — fixed at
  /// match start, so reading it once from the join view suffices.
  @override
  final int? turnTimeoutHours;

  GameState _state;

  /// Event position up to which the own turn has told the news.
  int seenEvents = 0;

  int get _eventEnd => _state.prunedEventCount + _state.events.length;
  bool _yourTurn;
  DateTime? _turnDeadline;
  int? _revision;
  String? _awaitedName;

  @override
  String? get awaitedName => _awaitedName;

  Map<int, String> _playerNames;

  /// Display name of the player on each human realm (slot → name), so
  /// lists of realms can mark the ones a person plays.
  Map<int, String> get playerNames => _playerNames;

  static Map<int, String> _playerNamesOf(Map<String, dynamic> view) => {
    for (final p in (view['players'] as List? ?? const []).cast<Map>())
      if (p['display_name'] case final String name)
        for (final slot
            in (p['controlled_slots'] as List?)?.cast<int>() ??
                [?(p['dynasty_index'] as int?)])
          slot: name,
  };

  @override
  DateTime? get turnDeadline => _turnDeadline;

  static String? _awaitedNameOf(Map<String, dynamic> view) {
    for (final p in (view['players'] as List? ?? const []).cast<Map>()) {
      if (p['player_id'] == view['awaited_player_id']) {
        return p['display_name'] as String?;
      }
    }
    return null;
  }

  /// Pause between polls when the server cannot hold them open, or when an
  /// answer could not be used yet.
  static const Duration _pollPause = Duration(seconds: 2);

  @override
  Future<bool> waitForChange({required bool Function() accept}) async {
    final since = _revision;
    // A server without revisions answers at once.
    if (since == null) await Future<void>.delayed(_pollPause);
    final view = since == null
        ? await api.match(matchId, playerId)
        : await api.matchChange(matchId, playerId, since: since);
    if (view['unchanged'] == true) return false;
    final revision = view['revision'] as int?;
    // A submission of this device may have been answered meanwhile.
    // Without one, a lower revision is a restored server: take its state, or
    // this would ask again at once forever.
    if (since != null &&
        revision != null &&
        _revision! > since &&
        revision <= _revision!) {
      return false;
    }
    if (_pendingAnnexes.isNotEmpty || !accept()) {
      await Future<void>.delayed(_pollPause);
      return false;
    }
    _ingest(view);
    return true;
  }

  static DateTime? _deadlineOf(Map<String, dynamic> view) {
    final iso = view['turn_deadline'] as String?;
    return iso == null ? null : DateTime.tryParse(iso);
  }

  /// Settlement taps applied optimistically to the local state (the pure
  /// engine validates them with the SAME rules the server runs) and
  /// flushed as ONE `SettlementAnnexMany` with the next real submission —
  /// picking loot tile by tile used to round-trip (and visibly load) per
  /// tap.
  final List<({int x, int y})> _pendingAnnexes = [];

  @override
  GameState get state => _state;

  @override
  bool get isOnline => true;

  @override
  bool get canUndo => false;

  @override
  bool get awaitingRemote => !_yourTurn;

  @override
  Future<ActionResult> apply(PlayerAction action) async {
    if (action is SettlementAnnex) {
      // Validate + apply locally (throws the same ActionException the
      // server would); the server sees the batch at settlement finish.
      final events = applyActionInPlace(_state, action, Rng(0));
      _state.events.addAll(events);
      _pendingAnnexes.add((x: action.x, y: action.y));
      return ActionResult(_state, events);
    }
    await _flushAnnexes(action.slot);
    final view = await _submit(action: action.toJson());
    return ActionResult(_state, _eventsOf(view));
  }

  /// Sends the buffered settlement taps as one atomic batch. On rejection
  /// (desync) the local optimistic state is stale — resync before
  /// rethrowing so the UI never keeps tiles the server refused.
  ///
  /// Without a usable answer (offline, timeout) the taps stay buffered:
  /// the board still shows them, and dropping them let the retried
  /// "finish" end the settlement without the picked loot. Should the batch
  /// have arrived after all, the server refuses the repeat, and that
  /// rejection resyncs.
  Future<void> _flushAnnexes(int slot) async {
    if (_pendingAnnexes.isEmpty) return;
    final tiles = List.of(_pendingAnnexes);
    _pendingAnnexes.clear();
    try {
      await _submit(
        action: SettlementAnnexMany(slot: slot, tiles: tiles).toJson(),
      );
    } on ActionException {
      if (_lastSubmitError?.isOffline ?? false) {
        _pendingAnnexes.insertAll(0, tiles);
        rethrow;
      }
      try {
        await refresh();
      } on ApiError {
        // Offline: the resync itself failed too. The rethrow below already
        // tells the player; the next successful poll resyncs the board.
      }
      rethrow;
    }
  }

  @override
  void restore(GameState snapshot) {
    throw StateError('online games cannot undo — the server is authoritative');
  }

  @override
  Future<List<GameEvent>> endWarRound(int slot) async {
    await _flushAnnexes(slot);
    final view = await _submit(action: WarEndRound(slot: slot).toJson());
    return _eventsOf(view);
  }

  @override
  Future<List<GameEvent>> endTurnAndAdvance() async {
    await _flushAnnexes(yourSlot);
    final view = await _submit(endTurn: true);
    return _eventsOf(view);
  }

  /// The server resumes a paused AI turn itself when a war ends — every
  /// submission response already carries the post-resume state.
  @override
  Future<void> resumeAfterWar() async {}

  /// The server persists every submission; nothing to do client-side.
  @override
  Future<void> save() async {}

  /// Re-fetches the match (poll path while waiting). Skipped while
  /// unflushed settlement taps exist — ingesting the server state would
  /// visually revert the optimistic picks (the flush resyncs anyway).
  /// Returns the fetched view, or null when it was not applied.
  Future<Map<String, dynamic>?> refresh() async {
    if (_pendingAnnexes.isNotEmpty || _submitting > 0) return null;
    final before = _submissions;
    final view = await api.match(matchId, playerId);
    // An action sent meanwhile: this answer may predate it.
    if (_submissions != before) return null;
    _ingest(view);
    return view;
  }

  int _submissions = 0;
  int _submitting = 0;

  /// Why the latest [_submit] failed; null after a success.
  ApiError? _lastSubmitError;

  Future<Map<String, dynamic>> _submit({
    Map<String, dynamic>? action,
    bool endTurn = false,
  }) async {
    _submissions++;
    _submitting++;
    _lastSubmitError = null;
    try {
      final view = endTurn
          ? await api.endTurn(
              matchId: matchId,
              playerId: playerId,
              turnYear: _state.year,
              turnSlot: _state.currentPlayer,
            )
          : await api.submitAction(
              matchId: matchId,
              playerId: playerId,
              action: action!,
            );
      _ingest(view);
      return view;
    } on ApiError catch (e) {
      _lastSubmitError = e;
      // 400/403: engine validation / wrong turn. 426: this build is out of
      // date for the match (a newer app version changed the rules). And
      // statusCode 0 / 5xx: transport failure — the action did NOT happen.
      // ALL carry a player-facing German message; converting them here
      // lets every in-game handler (menus, war panel, tile sheet) show it
      // like any rejected action instead of dropping an uncaught ApiError
      // (an offline "Zug beenden" used to silently look like a no-op).
      //
      // A server-answered rejection means this copy may be stale: the turn
      // timer or a lost response can have moved the match on, and every
      // further try would answer 403 again. Resync first, so the screen
      // sees `awaitingRemote` and hands back instead of staying stuck.
      if (!e.isOffline && _pendingAnnexes.isEmpty) {
        try {
          _ingest(await api.match(matchId, playerId));
        } on ApiError {
          // The rejection below still reaches the player; the next poll
          // resyncs.
        }
      }
      throw ActionException(e.message);
    } finally {
      _submitting--;
    }
  }

  void _ingest(Map<String, dynamic> view) {
    final stateJson = view['state'];
    if (stateJson != null) {
      _state = GameState.fromJson((stateJson as Map).cast<String, dynamic>());
    }
    _revision = view['revision'] as int? ?? _revision;
    _awaitedName = _awaitedNameOf(view);
    _playerNames = _playerNamesOf(view);
    _yourTurn = view['your_turn'] == true;
    _turnDeadline = _deadlineOf(view);
    if (_yourTurn) seenEvents = _eventEnd;
  }

  List<GameEvent> _eventsOf(Map<String, dynamic> view) => [
    for (final e in (view['events'] as List?) ?? const [])
      GameEvent.fromJson((e as Map).cast<String, dynamic>()),
  ];
}
