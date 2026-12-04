import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Fixes from the 2026-12-04 code audit.
void main() {
  GameState aiWorld(int seed, {int reformation = 1020, int ottoman = 1040}) =>
      startGame(
              newGame(GameSetup(
                  humans: [],
                  reformationYear: reformation,
                  ottomanYear: ottoman,
                  seed: seed)),
              Rng(seed))
          .state;

  test('the Reformation converts only a Catholic house', () {
    final s = aiWorld(3, reformation: 1015, ottoman: 1011);
    for (final d in s.dynasties) {
      d.religion = Religion.moslemisch;
      switchTitleLadder(s.realm(d.index), Religion.moslemisch);
    }
    s.dynasty(5).religion = Religion.katholisch;
    switchTitleLadder(s.realm(5), Religion.katholisch);
    s.year = 1014;
    s.currentPlayer = s.realmCount;

    final result = completeTurn(s, Rng(1));
    final event = result.events.singleWhere((e) => e.type == 'reformation');
    expect(event.payload['convertedSlot'], 5);
    expect(result.state.dynasty(5).religion, Religion.evangelisch);
  });

  test('a slot wiped out by the year\'s world events gets no turn', () {
    // Shrink slot 1 to its capital tile so an earthquake can vacate it.
    final s = aiWorld(7);
    s.year = 1020;
    s.currentPlayer = s.realmCount;
    final r1 = s.realm(1);
    final map = s.map;
    final capital = map.index(r1.capitalX, r1.capitalY);
    for (var i = 0; i < map.terrain.length; i++) {
      if (map.owner[i] == 1 && i != capital) {
        r1.tileCount[map.building[i]]--;
        map.owner[i] = 0;
        map.building[i] = 0;
      }
    }
    r1.towns.clear();
    r1.population = 0;
    r1.troops.clear();
    s.rebuildTroopMarkers();

    var vacated = 0;
    for (var seed = 0; seed < 3000; seed++) {
      final next = completeTurn(s, Rng(seed)).state;
      if (next.realm(1).isVacant) vacated++;
      expect(next.realm(next.currentPlayer).isVacant, isFalse,
          reason: 'seed $seed');
    }
    expect(vacated, greaterThan(0), reason: 'the scenario must occur');
  });

  test('the Ottoman invasion garrisons the town nearest the capital', () {
    final s = aiWorld(11, ottoman: 1012);
    final slot = 3;
    for (final d in s.dynasties) {
      if (d.index != slot) d.status = DynastyStatus.human;
    }
    final realm = s.realm(slot);
    final home = realm.towns.single;
    // A conquered town listed first, far from the capital.
    final far = Town(
        name: 'Fern',
        population: home.population,
        troopCapacity: home.troopCapacity,
        garrison: home.garrison,
        buildingType: home.buildingType,
        x: (realm.capitalX + 20) % s.map.width,
        y: home.y);
    realm.towns.insert(0, far);
    s.year = 1011;
    s.currentPlayer = s.realmCount;

    final after = completeTurn(s, Rng(1)).state.realm(slot);
    expect(after.towns.firstWhere((t) => t.x == home.x && t.y == home.y).name,
        endsWith('sburg'));
    expect(after.towns.firstWhere((t) => t.x == far.x).name, 'Fern');
  });

  test('a malformed decision answer is rejected, not a TypeError', () {
    final s = aiWorld(13);
    s.pendingDecisions.add(PendingDecision(
        id: 'd', type: 'heirChoice', decidingSlot: 1, payload: {}));
    for (final choice in <Map<String, dynamic>>[
      {'heirId': 'x'},
      {'x': 1.5, 'y': 2},
      {
        'gifts': [
          {'electorId': 'a', 'amount': 5}
        ]
      },
      {'gifts': 'all'},
    ]) {
      expect(
        () => applyAction(s,
            ResolveDecision(slot: 1, decisionId: 'd', choice: choice), Rng(1)),
        throwsA(isA<ActionException>()),
        reason: '$choice',
      );
    }
  });

  test('a trade voyage\'s outcome stays hidden from its owner', () {
    final s = aiWorld(17);
    s
        .realm(1)
        .pendingShipReturns
        .add(PendingShipReturn(invested: 100, returned: 180, returnYear: 1001));
    final voyage = visibleStateFor(s, 1).realm(1).pendingShipReturns.single;
    expect(voyage.invested, 100);
    expect(voyage.returned, 0);
    expect(s.realm(1).pendingShipReturns.single.returned, 180,
        reason: 'the master state keeps it');
  });
}
