import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import '../services/game_session.dart';
import '../services/online_game_session.dart';
import '../services/settings_service.dart';

/// Remembers per seat which drama popups (coronation, a realm lost, …)
/// were already shown, by absolute event position. One record for the
/// online overview, the turn start and the war reports, so the same news
/// never pops up twice. Online each turn builds a new controller and
/// screen, so the record lives in [SettingsService] per match; a local
/// game keeps it for the life of its controller.
class DramaMemory {
  DramaMemory._(this._game);

  factory DramaMemory.forSession(GameSession session) =>
      session is OnlineGameSession
      ? DramaMemory.forMatch(session.matchId)
      : DramaMemory._(null);

  factory DramaMemory.forMatch(String matchId) =>
      DramaMemory._('online:$matchId');

  final String? _game;
  final Map<int, _Record> _local = {};

  /// Fallback while no [SettingsService] is loaded (widget tests).
  static final Map<String, _Record> _session = {};

  /// Positions kept above the floor — far more than one turn produces.
  static const int _maxShown = 300;

  String _key(int slot) => '$_game:$slot';

  _Record? _read(int slot) {
    if (_game == null) return _local[slot];
    final key = _key(slot);
    final stored = SettingsService.instance?.shownDrama(key);
    if (stored != null) return _Record.fromJson(stored);
    return _session[key];
  }

  void _write(int slot, _Record record) {
    if (_game == null) {
      _local[slot] = record;
      return;
    }
    final key = _key(slot);
    _session[key] = record;
    SettingsService.instance?.rememberShownDrama(key, record.toJson());
  }

  /// Whether this seat has a record yet.
  bool known(int slot) => _read(slot) != null;

  bool isShown(int slot, int position) {
    final record = _read(slot);
    return record != null &&
        (position < record.floor || record.shown.contains(position));
  }

  /// Marks [positions] as shown; [floor] (if higher) marks everything
  /// below it too.
  void markShown(int slot, Iterable<int> positions, {int floor = 0}) {
    final old = _read(slot);
    final newFloor = old == null || floor > old.floor ? floor : old.floor;
    final shown = {
      for (final p in [...?old?.shown, ...positions])
        if (p >= newFloor) p,
    }.toList()..sort();
    final kept = shown.length > _maxShown
        ? shown.sublist(shown.length - _maxShown)
        : shown;
    // The online overview marks on every 10 s poll, mostly nothing new:
    // rewriting the settings file each time was pointless disk wear.
    if (old != null && newFloor == old.floor && listEquals(kept, old.shown)) {
      return;
    }
    _write(slot, _Record(newFloor, kept));
  }

  /// The absolute positions of [events] in [state] (by identity).
  static List<int> positionsOf(GameState state, Iterable<GameEvent> events) {
    final index = Map<GameEvent, int>.identity();
    for (var i = 0; i < state.events.length; i++) {
      index[state.events[i]] = state.prunedEventCount + i;
    }
    return [
      for (final e in events)
        if (index[e] != null) index[e]!,
    ];
  }

  /// [events] minus those this seat already saw as a popup.
  List<GameEvent> unshown(
    GameState state,
    int slot,
    Iterable<GameEvent> events,
  ) {
    final index = Map<GameEvent, int>.identity();
    for (var i = 0; i < state.events.length; i++) {
      index[state.events[i]] = state.prunedEventCount + i;
    }
    return [
      for (final e in events)
        if (index[e] == null || !isShown(slot, index[e]!)) e,
    ];
  }

  void markEvents(GameState state, int slot, Iterable<GameEvent> events) =>
      markShown(slot, positionsOf(state, events));
}

class _Record {
  const _Record(this.floor, this.shown);

  factory _Record.fromJson(Map<String, dynamic> json) => _Record(
    json['floor'] as int? ?? 0,
    [...((json['shown'] as List?) ?? const []).cast<int>()],
  );

  final int floor;
  final List<int> shown;

  Map<String, dynamic> toJson() => {'floor': floor, 'shown': shown};
}
