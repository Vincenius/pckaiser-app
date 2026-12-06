import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// War/AI review 2026-12-06.
GameState _aiGame(int seed) => startGame(
        newGame(GameSetup(
          humans: const [],
          reformationYear: 1500,
          ottomanYear: 1500,
          seed: seed,
        )),
        Rng(seed))
    .state;

void main() {
  test('peacetime manoeuvres never park an AI unit on its own Hafen', () {
    final state = _aiGame(11);
    final map = state.map;
    // An AI realm with a Hafen on a water tile that also touches land it
    // does not own: a "frontier" tile, but water.
    late int slot;
    var hafen = -1;
    for (var i = 0; i < map.terrain.length && hafen < 0; i++) {
      if (!Terrain.isWater(map.terrain[i]) || map.owner[i] != World.niemand) {
        continue;
      }
      final x = i % map.width;
      final y = i ~/ map.width;
      int? own;
      var foreignLand = false;
      for (final (nx, ny) in map.neighborsOf(x, y)) {
        if (!map.isLandAt(nx, ny)) continue;
        final o = map.ownerAt(nx, ny);
        if (o == World.niemand) {
          foreignLand = true;
        } else {
          own ??= o;
        }
      }
      if (own != null && foreignLand) {
        slot = own;
        hafen = i;
      }
    }
    expect(hafen, greaterThanOrEqualTo(0), reason: 'fixture needs a coast');
    map.owner[hafen] = slot;
    map.building[hafen] = Building.hafen;
    state.realm(slot).tileCount[Building.hafen]++;
    final realm = state.realm(slot);
    for (var k = 0; k < 6; k++) {
      realm.troops.add(Troop(
        id: state.nextUnitId++,
        name: 'S$k',
        men: 50,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.soeldner,
        garrisonCounted: false,
        x: realm.capitalX,
        y: realm.capitalY,
      ));
    }
    state.currentPlayer = slot;

    for (var seed = 1; seed <= 40; seed++) {
      final after = runAiTurn(state, slot, Rng(seed)).state;
      for (final troop in after.realm(slot).troops) {
        expect(after.map.isWaterAt(troop.x, troop.y), isFalse,
            reason: 'seed $seed: ${troop.name} stands at sea');
      }
    }
  });
}
