import '../services/game_session.dart';
import '../services/online_game_session.dart';
import '../services/settings_service.dart';

/// Remembers per seat the year whose turn report was shown, so a turn that
/// resumes after a war in the same year does not repeat it. Online each
/// turn builds a new controller, so the year is kept in [SettingsService]
/// per match; a local game keeps it for the life of its controller.
class TurnReportMemory {
  TurnReportMemory.forSession(GameSession session)
    : _game = session is OnlineGameSession ? 'online:${session.matchId}' : null;

  final String? _game;
  final Map<int, int> _local = {};

  /// Fallback while no [SettingsService] is loaded (widget tests).
  static final Map<String, int> _session = {};

  String _key(int slot) => '$_game:$slot';

  bool shown(int slot, int year) {
    if (_game == null) return _local[slot] == year;
    final key = _key(slot);
    return (SettingsService.instance?.turnReportYear(key) ?? _session[key]) ==
        year;
  }

  void remember(int slot, int year) {
    if (_game == null) {
      _local[slot] = year;
      return;
    }
    final key = _key(slot);
    _session[key] = year;
    SettingsService.instance?.rememberTurnReportYear(key, year);
  }
}
