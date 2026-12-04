import '../services/game_session.dart';
import '../services/local_game_session.dart';
import '../services/online_game_session.dart';
import '../services/settings_service.dart';

/// Remembers the map zoom per game and seat, so the map keeps the scale a
/// player chose across turns, hot-seat handoffs, app restarts and online
/// turns (each online turn builds a new controller).
class MapZoomMemory {
  MapZoomMemory._(this._game);

  /// Memory for [session]'s game, or null when nothing should be kept (the
  /// tutorial, which is never saved).
  static MapZoomMemory? forSession(GameSession session) => switch (session) {
    OnlineGameSession(:final matchId) => MapZoomMemory._('online:$matchId'),
    LocalGameSession(:final slotName, persist: true) => MapZoomMemory._(
      'local:$slotName',
    ),
    _ => null,
  };

  final String _game;

  /// Fallback while no [SettingsService] is loaded (widget tests).
  static final Map<String, double> _session = {};

  String _key(int slot) => '$_game:$slot';

  double? read(int slot) =>
      SettingsService.instance?.mapZoom(_key(slot)) ?? _session[_key(slot)];

  void write(int slot, double zoom) {
    _session[_key(slot)] = zoom;
    SettingsService.instance?.rememberMapZoom(_key(slot), zoom);
  }
}
