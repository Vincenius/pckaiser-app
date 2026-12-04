import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The helpers the client's build menu shares with the engine.
void main() {
  GameState game(Ruleset ruleset) => newGame(GameSetup(
        humans: [
          HumanPlayerSetup(
              founderName: 'P', gender: 0, countrySlot: 1, dorfName: 'D'),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 7,
        ruleset: ruleset,
      ));

  /// A free water tile with free water beside it and no realm-1 neighbour.
  (int, int, int, int) twoFreeWaterTiles(GameState s) {
    final map = s.map;
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x + 1 < map.width; x++) {
        if (map.isWaterAt(x, y) &&
            map.isWaterAt(x + 1, y) &&
            map.ownerAt(x, y) == World.niemand &&
            map.ownerAt(x + 1, y) == World.niemand &&
            !map.bordersSlot(x, y, 1)) {
          return (x, y, x + 1, y);
        }
      }
    }
    fail('no free water pair');
  }

  for (final ruleset in Ruleset.values) {
    test('hafenSiteAnchored matches the engine ($ruleset)', () {
      final s = game(ruleset);
      final (x, y, hx, hy) = twoFreeWaterTiles(s);
      expect(hafenSiteAnchored(s, 1, x, y), isFalse);
      // An own Hafen on the neighbouring water tile: modern needs LAND.
      s.map.owner[s.map.index(hx, hy)] = 1;
      s.map.building[s.map.index(hx, hy)] = Building.hafen;
      final anchored = hafenSiteAnchored(s, 1, x, y);
      expect(anchored, ruleset == Ruleset.classic);
      s.realm(1)
        ..treasury = 10000
        ..movementPoints = 5;
      final build = Build(slot: 1, x: x, y: y, building: Building.hafen);
      if (anchored) {
        final after = applyAction(s, build, Rng(1)).state;
        expect(after.map.buildingAt(x, y), Building.hafen);
      } else {
        expect(() => applyAction(s, build, Rng(1)),
            throwsA(isA<ActionException>()));
      }
    });

    test('newFieldYield is a positive per-field estimate ($ruleset)', () {
      final s = game(ruleset);
      final realm = s.realm(1);
      expect(newFieldYield(s, realm, Building.kornfeld), greaterThan(0));
      expect(newFieldYield(s, realm, Building.weide), greaterThan(0));
    });
  }
}
