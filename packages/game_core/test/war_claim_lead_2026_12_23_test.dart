import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Slot 1 (human) at war with slot 2, one unit each, nobody on enemy land.
GameState _war() {
  final state = newGame(GameSetup(
    humans: [
      HumanPlayerSetup(
          founderName: 'A', gender: 0, countrySlot: 1, dorfName: 'Ahausen'),
    ],
    reformationYear: 1020,
    ottomanYear: 1040,
    seed: 7,
  ));
  for (final slot in [1, 2]) {
    final realm = state.realm(slot);
    realm.troops
      ..clear()
      ..add(Troop(
        id: state.nextUnitId++,
        name: 'T$slot',
        men: 100,
        troopClass: TroopClass.infanterie,
        quality: 1,
        garrisonCounted: false,
        x: realm.capitalX,
        y: realm.capitalY,
      ));
  }
  state.activeWar =
      ActiveWar(attackerSlot: 1, defenderSlot: 2, phase: WarPhase.rounds);
  return state;
}

void _makeLarge(GameState s, int slot) {
  final map = s.map;
  var burgs = 0;
  for (var i = 0; i < map.owner.length && burgs < 4; i++) {
    if (map.owner[i] != World.niemand ||
        map.isWaterAt(i % map.width, i ~/ map.width)) {
      continue;
    }
    map.owner[i] = slot;
    map.building[i] = Building.burg;
    s.realm(slot).tileCount[Building.burg]++;
    burgs++;
  }
}

void main() {
  test('winter: the winner claims the lead, not the whole score', () {
    final s = _war();
    _makeLarge(s, 2);
    s.activeWar!
      ..attackerBattlesWon = 11
      ..defenderBattlesWon = 7;
    resolveWarEnd(s, Rng(1), []);
    expect(s.activeWar!.winnerSlot, 1);
    expect(s.activeWar!.remainingClaim, 4 * warScoreBattleBonus);
  });

  test('winter: a narrow win does not swallow a small realm', () {
    final s = _war();
    // Without its Burg slot 2 is worth less than [smallRealmValue].
    final loser = s.realm(2);
    s.map.building[s.map.index(loser.capitalX, loser.capitalY)] =
        Building.kornfeld;
    loser.tileCount[Building.burg]--;
    loser.tileCount[Building.kornfeld]++;
    var total = 0;
    for (var i = 0; i < s.map.owner.length; i++) {
      if (s.map.owner[i] == 2) {
        total += settlementTileValue(s, s.map.building[i]);
      }
    }
    expect(total, lessThan(smallRealmValue));
    s.activeWar!
      ..attackerBattlesWon = 3
      ..defenderBattlesWon = 2;
    resolveWarEnd(s, Rng(1), []);
    expect(s.activeWar!.remainingClaim, warScoreBattleBonus);
  });

  test('an AI turn repairs a seat on foreign land instead of throwing', () {
    for (var seed = 0; seed < 10; seed++) {
      final s = _war()..activeWar = null;
      final realm = s.realm(2);
      final other = s.realm(3);
      realm.capitalX = other.capitalX;
      realm.capitalY = other.capitalY;
      // Off the seat, so the AI marches a home guard there.
      realm.troops.single
        ..x = realm.towns.first.x
        ..y = realm.towns.first.y;
      final after = runAiTurn(s, 2, Rng(seed)).state;
      final seat = after.realm(2);
      expect(after.map.ownerAt(seat.capitalX, seat.capitalY), 2);
    }
  });
}
