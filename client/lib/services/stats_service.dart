import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:path_provider/path_provider.dart';

/// Statistics and achievements of local games (since 2026-12-05), stored
/// as one JSON file next to the saves. Online matches are counted by the
/// server (`GET /players/:id/stats`); the achievements screen merges both.
///
/// In hot-seat games the device's owner is "Spieler 1" (human player 0):
/// only that seat is counted.
class StatsService {
  StatsService._(this._file, this._stats);

  /// Loaded once at startup by `main.dart`; null until then (and in
  /// widget tests, which pump screens directly) — counting is skipped.
  static StatsService? instance;

  static Future<StatsService> init() async {
    final docs = await getApplicationDocumentsDirectory();
    final file = File('${docs.path}/stats.json');
    var stats = PlayerStats();
    try {
      if (file.existsSync()) {
        stats = PlayerStats.fromJson(
          (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>(),
        );
      }
    } on Object {
      // A corrupt file must not stop the app; counting starts afresh.
    }
    return instance = StatsService._(file, stats);
  }

  final File _file;
  PlayerStats _stats;

  /// The device's statistics (local games only).
  PlayerStats get stats => _stats;

  final _unlocks = StreamController<List<AchievementUnlock>>.broadcast();

  /// The last queued write of [_file]; writes run one after another.
  Future<void> _writing = Future.value();

  /// Achievement tiers reached in a local game, for the in-game notice.
  Stream<List<AchievementUnlock>> get unlocks => _unlocks.stream;

  /// Counts what is new in [state] for "Spieler 1" and persists it. Called
  /// after every local auto-save; never throws.
  Future<void> recordLocal(GameState state) async {
    if (!state.dynasties.any(
      (d) => d.status == DynastyStatus.human && d.humanPlayer == 0,
    )) {
      // No human left on seat 1: still let the tracker close the game.
      if (!_stats.games.containsKey(state.gameId)) return;
    }
    try {
      final before = jsonEncode(_stats.toJson());
      final update = recordStats(
        _stats,
        state,
        gameKey: state.gameId,
        seat: const StatsSeat.human(0),
        date: DateTime.now().toIso8601String().substring(0, 10),
      );
      _stats = update.stats;
      final after = jsonEncode(_stats.toJson());
      if (after != before) {
        // One write at a time: two overlapping saves shared the temp file
        // and could rename a half-written or older document into place.
        final write = _writing.then((_) async {
          final tmp = File('${_file.path}.tmp');
          await tmp.writeAsString(after, flush: true);
          await tmp.rename(_file.path);
        });
        _writing = write.catchError((Object _) {});
        await write;
      }
      if (update.unlocked.isNotEmpty) _unlocks.add(update.unlocked);
    } on Object {
      // Statistics are a side matter: never break the game over them.
    }
  }
}
