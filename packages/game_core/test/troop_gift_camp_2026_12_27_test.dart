import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Troop gifts without losses and the field camp before a war (2026-12-27).
/// Humans in slots 1 to 3; slot 2 has 56 free quarters and a levy of 153, the
/// case a player reported.
GameState _game() {
  final state = startGame(
    newGame(GameSetup(
      humans: [
        for (final slot in [1, 2, 3])
          HumanPlayerSetup(
              founderName: 'H$slot',
              gender: 0,
              countrySlot: slot,
              dorfName: 'D$slot'),
      ],
      reformationYear: 1500,
      ottomanYear: 1500,
      seed: 7,
    )),
    Rng(7),
  ).state
    ..year = 1020;
  _army(state, 1, men: 100, capacity: 100);
  _army(state, 2, men: 316, capacity: 372);
  _army(state, 3, men: 68, capacity: 68);
  for (final slot in [1, 2, 3]) {
    // Upkeep already ran: population and quarters stay as set here.
    state.realm(slot).earlyUpkeepYear = state.year;
  }
  return state;
}

void _army(GameState state, int slot,
    {required int men, required int capacity}) {
  final realm = state.realm(slot)
    ..treasury = 10000
    ..troops.clear();
  final town = realm.towns.first
    ..population = 1539
    ..troopCapacity = capacity
    ..garrison = men;
  realm.towns.removeWhere((t) => t != town);
  realm
    ..population = 1539
    ..troopCapacity = capacity;
  realm.troops.add(Troop(
    id: state.nextUnitId++,
    name: 'Heer$slot',
    men: men,
    troopClass: TroopClass.infanterie,
    quality: 4,
    garrisonCounted: true,
    x: realm.capitalX,
    y: realm.capitalY,
  ));
}

GameState _apply(GameState s, PlayerAction a) => applyAction(s, a, Rng(1)).state;

GameState _send(GameState s) =>
    _apply(s..currentPlayer = 3, TransferTroop(slot: 3, unitIndex: 0, targetSlot: 2));

ResolveDecision _answer(GameState s, [Map<String, dynamic> choice = const {}]) =>
    ResolveDecision(
        slot: 2,
        decisionId:
            s.pendingDecisions.singleWhere((d) => d.type == 'troopTransfer').id,
        choice: choice);

RecruitTroops _recruit(int slot, int men) => RecruitTroops(
    slot: slot, men: men, troopClass: TroopClass.infanterie, name: 'Neu');

int _garrison(Realm r) => r.towns.fold(0, (a, t) => a + t.garrison);

void main() {
  group('gift', () {
    test('what fits arrives, the rest returns, the levy is untouched', () {
      var s = _send(_game());
      final result = applyAction(s, _answer(s), Rng(1));
      s = result.state;
      expect(s.realm(2).armySize, 372);
      expect(s.realm(2).troops.last.men, 56);
      expect(s.realm(2).recruitedThisTurn, 0);
      expect(s.realm(3).troops.single.men, 12);
      expect(s.realm(2).troops.last.id, isNot(s.realm(3).troops.single.id));
      for (final slot in [2, 3]) {
        expect(s.realm(slot).armySize, _garrison(s.realm(slot)));
      }
      final received =
          result.events.singleWhere((e) => e.type == 'troopsReceived');
      expect(received.payload['men'], 56);
      expect(received.payload['returned'], 12);
      final returned =
          result.events.singleWhere((e) => e.type == 'troopsReturned');
      expect((returned.slot, returned.payload['men']), (3, 12));
    });

    test('declining sends every man back', () {
      var s = _send(_game());
      s = _apply(s, _answer(s, {'accept': false}));
      expect(s.realm(2).armySize, 316);
      expect(s.realm(3).troops.single.men, 68);
      expect(s.realm(3).troops.single.name, 'Heer3');
    });

    test('the sender keeps the quarters until the answer', () {
      final s = _send(_game());
      expect(freeQuarters(s, s.realm(3)), 0);
      expect(() => _apply(s, _recruit(3, 1)), throwsA(isA<ActionException>()));
      // Its own filtered view knows that; a bystander learns nothing.
      final own = visibleStateFor(s, 3);
      expect(freeQuarters(own, own.realm(3)), 0);
      expect(
          visibleStateFor(s, 1)
              .pendingDecisions
              .where((d) => d.type == 'troopTransfer'),
          isEmpty);
    });

    test('a gift left open is settled when the recipient ends the turn', () {
      final s = _send(_game())..currentPlayer = 2;
      final next = completeTurn(s, Rng(1)).state;
      expect(next.pendingDecisions.where((d) => d.type == 'troopTransfer'),
          isEmpty);
      expect(next.realm(3).troops.single.men, 12);
    });

    test('a computer realm keeps what fits', () {
      final s = _game()..currentPlayer = 3;
      _army(s, 9, men: 90, capacity: 100);
      final next =
          _apply(s, TransferTroop(slot: 3, unitIndex: 0, targetSlot: 9));
      expect(next.realm(9).armySize, 100);
      expect(next.realm(3).troops.single.men, 58);
    });

    test('a gift to a realm that is gone comes back', () {
      final s = _send(_game());
      s.realm(2).rulerId = null;
      s.currentPlayer = s.realmCount; // the next turn opens a new year
      final next = completeTurn(s, Rng(1)).state;
      expect(next.realm(3).troops.where((t) => t.name == 'Heer3'), hasLength(1));
    });

    test('two open gifts to a realm that is gone both come back', () {
      var s = _game();
      final sender = s.realm(3);
      sender.troops.single.men = 34;
      sender.troops.add(sender.troops.single.copy()
        ..id = s.nextUnitId++
        ..name = 'Zweites');
      s = _send(_send(s));
      expect(s.realm(3).troops, isEmpty);
      s.realm(2).rulerId = null;
      s.currentPlayer = s.realmCount;
      final next = completeTurn(s, Rng(1)).state;
      expect({for (final t in next.realm(3).troops) t.name: t.men},
          {'Heer3': 34, 'Zweites': 34});
      expect(next.realm(3).armySize, _garrison(next.realm(3)));
    });
  });

  group('field camp', () {
    test('in peace the quarters still limit the levy', () {
      final s = _game()..currentPlayer = 2;
      expect(() => _apply(s, _recruit(2, 57)), throwsA(isA<ActionException>()));
      expect(_apply(s, _recruit(2, 56)).realm(2).armySize, 372);
    });

    for (final giftFirst in [true, false]) {
      test('gift and full levy fit together, gift first: $giftFirst', () {
        var s = _send(_game())..currentPlayer = 1;
        startWar(s, 1, 2, Rng(1));
        if (giftFirst) s = _apply(s, _answer(s));
        s = _apply(s, _recruit(2, 153));
        expect(() => _apply(s, _recruit(2, 1)), throwsA(isA<ActionException>()),
            reason: 'the yearly levy still limits');
        if (!giftFirst) s = _apply(s, _answer(s));
        expect(s.realm(2).armySize, 525);
        expect(s.realm(3).armySize, 12);
      });
    }

    test('both sides may camp', () {
      final s = _game()..currentPlayer = 1;
      startWar(s, 1, 2, Rng(1));
      expect(_apply(s, _recruit(1, 100)).realm(1).armySize, 200);
    });

    test('after the war recruits without quarters go home, veterans stay', () {
      var s = _game()..currentPlayer = 1;
      startWar(s, 1, 2, Rng(1));
      s = _apply(s, _recruit(2, 153));
      s.pendingDecisions.clear();
      beginWarRounds(s, Rng(1));
      s.activeWar!
        ..attackerWantsPeace = true
        ..defenderWantsPeace = true;
      final events = <GameEvent>[];
      endWarRound(s, Rng(1), events);
      expect(s.activeWar, isNull);
      final realm = s.realm(2);
      expect(realm.troops.map((t) => t.men), [316, 56]);
      expect(realm.armySize, _garrison(realm));
      expect(
          events
              .singleWhere((e) => e.type == 'fieldCampBrokenUp')
              .payload['men'],
          97);
    });
  });
}
