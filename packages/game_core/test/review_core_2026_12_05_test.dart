import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Fixes from the 2026-12-05 review of the core actions/turn/economy code.
void main() {
  GameState aiWorld(int seed) => startGame(
          newGame(GameSetup(
              humans: [],
              reformationYear: 1020,
              ottomanYear: 1040,
              seed: seed)),
          Rng(seed))
      .state;

  GameState withSeatChoice(GameState s) {
    s.pendingDecisions.add(PendingDecision(
      id: 'seat-test',
      type: 'relocateCapital',
      decidingSlot: 1,
    ));
    return s;
  }

  group('relocateCapital decision', () {
    test('an off-map pick keeps the seat instead of crashing', () {
      final s = withSeatChoice(aiWorld(5));
      final realm = s.realm(1);
      final (cx, cy) = (realm.capitalX, realm.capitalY);

      for (final (x, y) in [(500, 500), (s.map.width, 0), (0, s.map.height)]) {
        final result = applyAction(
            s,
            ResolveDecision(
                slot: 1, decisionId: 'seat-test', choice: {'x': x, 'y': y}),
            Rng(1));
        expect(result.state.realm(1).capitalX, cx);
        expect(result.state.realm(1).capitalY, cy);
        expect(result.events.where((e) => e.type == 'capitalRelocated'),
            isEmpty);
        // Consumed like any other invalid pick.
        expect(result.state.pendingDecisions.any((d) => d.id == 'seat-test'),
            isFalse);
      }
    });

    test('a valid pick still moves the seat', () {
      final s = withSeatChoice(aiWorld(5));
      final realm = s.realm(1);
      final map = s.map;
      final capital = map.index(realm.capitalX, realm.capitalY);
      // Hand slot 1 a Burg on some free land tile.
      final target = [
        for (var i = 0; i < map.terrain.length; i++)
          if (i != capital &&
              map.owner[i] == World.niemand &&
              Terrain.isLand(map.terrain[i]))
            i,
      ].first;
      map.owner[target] = 1;
      map.building[target] = Building.burg;
      realm.tileCount[Building.burg]++;
      final x = target % map.width;
      final y = target ~/ map.width;

      final result = applyAction(
          s,
          ResolveDecision(
              slot: 1, decisionId: 'seat-test', choice: {'x': x, 'y': y}),
          Rng(1));
      expect(result.state.realm(1).capitalX, x);
      expect(result.state.realm(1).capitalY, y);
    });
  });
}
