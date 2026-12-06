import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'war_movement_2026_08_24_test.dart'
    show at, paint, setMoves, station, warAtRounds;

/// `2026-12-06, user report` — "im Krieg laufen Truppen nie über Häfen":
/// a march only shipped straight onto the clicked tile, so an inland target
/// (an enemy capital behind its coast) was always walked to the long way
/// round, and even a coastal one needed a road five steps longer. Modern
/// marches now land on any coast and compare the war round of arrival
/// (`warSeaRoute`); classic keeps the old rule.

/// Realm 1's coast with a port at (4,0), a bay, realm 2's land on the
/// right, and a long land bridge along the bottom row. The enemy capital
/// (13,2) does not touch the bay.
const bay = [
  '1111H.......22',
  '1111........22',
  '1111........22',
  '##############',
];

GameState bayWar({Ruleset ruleset = Ruleset.modern, int troopsForOne = 1}) {
  final s = warAtRounds(ruleset: ruleset, troopsForOne: troopsForOne);
  paint(s, bay);
  s.realm(1).popularity = 50; // 2 + 2 expected Züge per round
  station(s, 2, 0, 13, 0, cx: 13, cy: 2);
  return s;
}

void main() {
  group('warSeaRoute', () {
    test('lands on the coast nearest an inland target', () {
      final s = bayWar();
      final r = warSeaRoute(s.map, 3, 0, 13, 2,
          harborOwners: {1, 2},
          allowedOwners: {1, 2, World.niemand},
          movesNow: 4,
          movesPerRound: 4)!;
      expect((r.embarkX, r.embarkY), (3, 0));
      expect(r.walk, 0);
      expect((r.landX, r.landY), (12, 2));
      expect(r.voyage, 11, reason: 'board, 9 more water tiles, land');
      expect(r.landWalk, 1);
      expect(r.arrival, (round: 1, movesLeft: 3),
          reason: 'the 4 Züge do not pay for the voyage: it lands and the '
              'round is over; the last step comes next round');
    });

    test('no port, no sea route', () {
      final s = bayWar();
      s.map.building[s.map.index(4, 0)] = Building.none;
      expect(
          warSeaRoute(s.map, 3, 0, 13, 2,
              harborOwners: {1, 2},
              allowedOwners: {1, 2, World.niemand},
              movesNow: 4,
              movesPerRound: 4),
          isNull);
    });
  });

  group('WarMarch', () {
    test('ships toward an inland target when the road takes rounds longer',
        () {
      final s = bayWar();
      station(s, 1, 0, 3, 0, cx: 0, cy: 0);
      setMoves(s, 1, 0, 4); // the 14-step road needs three more rounds

      final r = applyAction(
          s, WarMarch(slot: 1, unitIndex: 0, x: 13, y: 2), Rng(s.rngSeed));

      expect(at(r.state, 1, 0), (12, 2),
          reason: 'sailed across the bay and landed next to the capital');
      expect(r.state.activeWar!.movesLeft[1]![0], 0,
          reason: 'a voyage spends the whole round');
    });

    test('walks to the port first, then sails in the same round', () {
      final s = bayWar();
      station(s, 1, 0, 1, 1, cx: 0, cy: 0);
      setMoves(s, 1, 0, 5); // 3 steps to (3,0) + 1 Zug to sail

      final r = applyAction(
          s, WarMarch(slot: 1, unitIndex: 0, x: 13, y: 2), Rng(s.rngSeed));

      expect(at(r.state, 1, 0), (12, 2));
    });

    test('walks when the road is no slower', () {
      final s = bayWar();
      station(s, 1, 0, 3, 2, cx: 0, cy: 0);
      // Road (3,2)→(3,3)→(13,3): 11 steps, so with 10 Züge it arrives next
      // round with 3 to spare. The ship (2 steps to the port, 11 Züge of
      // voyage, 2 steps on) arrives next round with only 2.
      setMoves(s, 1, 0, 10);

      final r = applyAction(
          s, WarMarch(slot: 1, unitIndex: 0, x: 13, y: 3), Rng(s.rngSeed));

      expect(r.state.activeWar!.movesLeft[1]![0], 0);
      expect(at(r.state, 1, 0), (12, 3), reason: 'on the land bridge');
    });

    test('marches on from the beach with the Züge the voyage left', () {
      final s = warAtRounds();
      paint(s, ['111H.2222222']);
      s.realm(1).popularity = 50;
      station(s, 1, 0, 2, 0, cx: 0, cy: 0);
      station(s, 2, 0, 11, 0, cx: 11, cy: 0);
      setMoves(s, 1, 0, 8);

      final r = applyAction(
          s, WarMarch(slot: 1, unitIndex: 0, x: 8, y: 0), Rng(s.rngSeed));

      // Landing on (5,0) costs 3 (board, one water tile, land), the walk
      // on 3 more. Sailing round to (8,0) itself would cost all 8.
      expect(at(r.state, 1, 0), (8, 0));
      expect(r.state.activeWar!.movesLeft[1]![0], 2);
    });

    test('a voyage costs its Züge in modern, the whole round in classic',
        () {
      for (final ruleset in Ruleset.values) {
        final s = warAtRounds(ruleset: ruleset);
        paint(s, ['111H.2222222']);
        station(s, 1, 0, 2, 0, cx: 0, cy: 0);
        station(s, 2, 0, 11, 0, cx: 11, cy: 0);
        setMoves(s, 1, 0, 8);

        final r = applyAction(
            s,
            WarNavalTransport(slot: 1, unitIndex: 0, x: 5, y: 0),
            Rng(s.rngSeed));

        expect(at(r.state, 1, 0), (5, 0));
        expect(r.state.activeWar!.movesLeft[1]![0],
            ruleset == Ruleset.classic ? 0 : 5,
            reason: '$ruleset');
      }
    });

    test('a voyage longer than the Züge left still lands, with none left',
        () {
      final s = warAtRounds();
      paint(s, ['111H.2222222']);
      station(s, 1, 0, 2, 0, cx: 0, cy: 0);
      station(s, 2, 0, 11, 0, cx: 11, cy: 0);
      setMoves(s, 1, 0, 2);

      final r = applyAction(
          s,
          WarNavalTransport(slot: 1, unitIndex: 0, x: 5, y: 0),
          Rng(s.rngSeed));

      expect(at(r.state, 1, 0), (5, 0));
      expect(r.state.activeWar!.movesLeft[1]![0], 0);
    });

    test('classic keeps the old rule: no ship to an inland target', () {
      final s = bayWar(ruleset: Ruleset.classic);
      station(s, 1, 0, 3, 0, cx: 0, cy: 0);
      setMoves(s, 1, 0, 4);

      final r = applyAction(
          s, WarMarch(slot: 1, unitIndex: 0, x: 13, y: 2), Rng(s.rngSeed));

      expect(at(r.state, 1, 0), (4, 3), reason: 'walking the land bridge');
    });
  });

  test('an AI army ships toward an inland enemy capital', () {
    final s = bayWar(troopsForOne: 2);
    station(s, 1, 0, 0, 0, cx: 0, cy: 0); // the home guard
    station(s, 1, 1, 3, 0); // the expedition, at its port
    s.dynasty(1).status = DynastyStatus.ai;
    s.dynasty(1).humanPlayer = null;
    setMoves(s, 1, 0, 4);
    setMoves(s, 1, 1, 4);

    runAiWarMovement(s, 1, Rng(s.rngSeed), <GameEvent>[]);

    expect(at(s, 1, 1), (12, 2));
    expect(at(s, 1, 0), (0, 0));
  });
}
