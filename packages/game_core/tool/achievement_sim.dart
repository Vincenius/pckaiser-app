import 'package:game_core/game_core.dart';

/// Achievement threshold probe.
///
/// Usage: `dart tool/achievement_sim.dart [seeds] [years] [leicht|mittel|schwer]
/// [klein|mittel|gross]`
///
/// Plays N all-AI worlds for the given number of years and tracks every
/// starting slot with the same [recordStats] the app uses for a player.
/// Prints, per counter and record, the distribution over all realms (and
/// over the surviving ones), then how many realms reached each achievement
/// tier in ONE game. A human plays better than the average AI slot, so the
/// "top 25 %" column is the closest stand-in for a good player's game.
void main(List<String> args) {
  final seeds = int.tryParse(args.isNotEmpty ? args[0] : '') ?? 8;
  final years = int.tryParse(args.length > 1 ? args[1] : '') ?? 100;
  final difficulty = AiDifficulty.fromName(args.length > 2 ? args[2] : null);
  final mapSize = MapSize.values.firstWhere(
      (m) => m.name == (args.length > 3 ? args[3] : 'gross'),
      orElse: () => MapSize.gross);

  final all = <PlayerStats>[];
  final survivors = <PlayerStats>[];
  var maxPruned = 0;
  var turns = 0;

  for (var s = 0; s < seeds; s++) {
    final seed = 4242 + s * 101;
    var state = startGame(
            newGame(GameSetup(
              humans: const [],
              reformationYear: 1020,
              ottomanYear: 1040,
              aiDifficulty: difficulty,
              mapSize: mapSize,
              seed: seed,
            )),
            Rng(seed))
        .state;
    final endYear = state.year + years;
    final stats = {
      for (final r in state.realms) r.slot: PlayerStats(),
    };
    var lastPruned = state.prunedEventCount;

    void track(int slot) {
      final st = stats[slot];
      if (st == null) return;
      stats[slot] = recordStats(st, state,
              gameKey: 'g', seat: StatsSeat.realm(slot), date: '2026-12-05')
          .stats;
    }

    var safety = 0;
    while (state.year < endYear && safety++ < 40000) {
      final slot = state.currentPlayer;
      if (!state.realm(slot).isVacant &&
          state.dynasty(slot).status == DynastyStatus.ai) {
        state = runAiTurn(state, slot, Rng(state.rngSeed)).state;
      }
      final r = completeTurn(state, Rng(state.rngSeed));
      state = r.state;
      turns++;
      track(slot);
      if (state.currentPlayer <= slot) {
        // New year: catch realms that hold no realm turn of their own.
        final pruned = state.prunedEventCount - lastPruned;
        if (pruned > maxPruned) maxPruned = pruned;
        lastPruned = state.prunedEventCount;
        for (final h in stats.keys.toList()) {
          track(h);
        }
      }
      if (r.events.any((e) => e.type == 'gameWon' || e.type == 'gameDraw')) {
        break;
      }
    }
    for (final h in stats.keys.toList()) {
      track(h);
    }
    for (final e in stats.entries) {
      all.add(e.value);
      if (StatsSeat.realm(e.key).slotsIn(state).isNotEmpty) {
        survivors.add(e.value);
      }
    }
  }

  print('seeds: $seeds  years: $years  difficulty: ${difficulty.name}  '
      'map: ${mapSize.name}  realms: ${all.length}  '
      'survivors: ${survivors.length}  turns: $turns  '
      'max events pruned/year: $maxPruned');
  print('');
  print('${'stat'.padRight(24)}${'p50'.padLeft(10)}${'p75'.padLeft(10)}'
      '${'p90'.padLeft(10)}${'max'.padLeft(10)}  | survivors p50/p90');

  String row(String key, int Function(PlayerStats) f) {
    final a = [for (final s in all) f(s)]..sort();
    final b = [for (final s in survivors) f(s)]..sort();
    int q(List<int> xs, double p) =>
        xs.isEmpty ? 0 : xs[((xs.length - 1) * p).round()];
    return '${key.padRight(24)}${'${q(a, .5)}'.padLeft(10)}'
        '${'${q(a, .75)}'.padLeft(10)}${'${q(a, .9)}'.padLeft(10)}'
        '${'${a.isEmpty ? 0 : a.last}'.padLeft(10)}  | '
        '${q(b, .5)}/${q(b, .9)}';
  }

  final counterKeys = {for (final s in all) ...s.counters.keys}.toList()
    ..sort();
  final recordKeys = {for (final s in all) ...s.records.keys}.toList()..sort();
  for (final k in counterKeys) {
    print(row(k, (s) => s.counter(k)));
  }
  print('-- records');
  for (final k in recordKeys) {
    print(row(k, (s) => s.record(k)));
  }

  print('');
  print('achievement tiers reached in ONE game (share of all realms):');
  for (final a in achievements) {
    final shares = [
      for (var t = 1; t <= a.tiers.length; t++)
        '${a.tiers[t - 1]}: ${_pct(all.where((s) => a.tierReached(s) >= t).length, all.length)}',
    ];
    print('  ${a.id.padRight(20)}${shares.join('   ')}');
  }
}

String _pct(int n, int of) =>
    of == 0 ? '-' : '${(100 * n / of).toStringAsFixed(1)}%';
