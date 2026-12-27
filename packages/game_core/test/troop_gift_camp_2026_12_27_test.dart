import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Troop gifts that bring their own quarters, and the field camp before a war
/// (2026-12-27).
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

/// Slot 2 owns the gift of 68 men, in peace.
GameState _received() {
  final s = _send(_game());
  return _apply(s, _answer(s))..currentPlayer = 2;
}

void main() {
  group('gift', () {
    test('every man arrives and takes neither quarters nor levy', () {
      final sent = _send(_game());
      final result = applyAction(sent, _answer(sent), Rng(1));
      final s = result.state..currentPlayer = 2;
      final realm = s.realm(2);
      expect(realm.armySize, 316 + 68);
      expect(realm.troops.last.men, 68);
      expect(realm.recruitedThisTurn, 0);
      expect(_garrison(realm), 316);
      expect(freeQuarters(realm), 56);
      expect(s.realm(3).troops, isEmpty);
      expect(s.realm(3).troopCapacity, 0, reason: 'the quarters went along');
      expect(result.events.map((e) => e.type), isNot(contains('troopsReturned')));
      // All 56 beds are still there for recruits, not one more.
      expect(_apply(s, _recruit(2, 56)).realm(2).armySize, 316 + 68 + 56);
      expect(() => _apply(s, _recruit(2, 57)), throwsA(isA<ActionException>()));
    });

    test('they arrive with every quarter taken', () {
      final s = _game();
      _army(s, 2, men: 372, capacity: 372);
      final sent = _send(s);
      expect(_apply(sent, _answer(sent)).realm(2).armySize, 372 + 68);
    });

    test('the own quarters survive a save', () {
      final s = GameState.fromJson(_received().toJson());
      expect(s.realm(2).troops.last.ownQuarters, 68);
      expect(freeQuarters(s.realm(2)), 56);
    });

    test('declining sends every man back into his quarters', () {
      var s = _send(_game());
      s = _apply(s, _answer(s, {'accept': false}));
      expect(s.realm(2).armySize, 316);
      expect(s.realm(3).troops.single.men, 68);
      expect(s.realm(3).troops.single.name, 'Heer3');
      expect(s.realm(3).troops.single.ownQuarters, 0);
      expect(_garrison(s.realm(3)), 68);
      expect(s.realm(3).troopCapacity, 68);
      expect(s.realm(3).towns.first.troopCapacity, 68);
    });

    test('declined men still come back when the town has shrunk', () {
      var s = _send(_game());
      s.realm(3).towns.first.population = 10;
      s = _apply(s, _answer(s, {'accept': false}));
      expect(s.realm(3).armySize, 68);
      expect(s.realm(3).troops.single.ownQuarters, 58);
      expect(_garrison(s.realm(3)), 10);
    });

    test('an open or accepted gift frees no quarters for new recruits', () {
      final sent = _send(_game());
      expect(freeQuarters(sent.realm(3)), 0);
      expect(
          () => _apply(sent, _recruit(3, 1)), throwsA(isA<ActionException>()));
    });

    test('a town with more men than beds never drops below zero beds', () {
      final s = _game();
      final giver = s.realm(3);
      // As after a famine: the beds shrank, the garrison follows at year end.
      giver.towns.first.troopCapacity = 60;
      giver.troopCapacity = 60;
      final after = _send(s).realm(3);
      expect(after.towns.first.troopCapacity, 0);
      expect(after.towns.first.garrison, 0);
      expect(after.troopCapacity, 0);
    });

    test('passing troops back and forth gains no quarters', () {
      var s = _received();
      s = _apply(s, TransferTroop(slot: 2, unitIndex: 1, targetSlot: 3));
      final id = s.pendingDecisions
          .singleWhere((d) => d.type == 'troopTransfer')
          .id;
      s = _apply(
          s, ResolveDecision(slot: 3, decisionId: id, choice: const {}));
      expect(s.realm(3).armySize, 68);
      expect(freeQuarters(s.realm(3)), 0);
      expect(freeQuarters(s.realm(2)), 56);
    });

    test('a gift left open arrives when the recipient ends the turn', () {
      final s = _send(_game())..currentPlayer = 2;
      final next = completeTurn(s, Rng(1)).state;
      expect(next.pendingDecisions.where((d) => d.type == 'troopTransfer'),
          isEmpty);
      expect(next.realm(2).troops.last.men, 68);
      expect(next.realm(3).troops, isEmpty);
    });

    test('a computer realm takes them all', () {
      final s = _game()..currentPlayer = 3;
      _army(s, 9, men: 90, capacity: 100);
      final next =
          _apply(s, TransferTroop(slot: 3, unitIndex: 0, targetSlot: 9));
      expect(next.realm(9).armySize, 158);
      expect(freeQuarters(next.realm(9)), 10);
    });

    test('merged, passed on or disbanded, the beds stay right', () {
      var s = _received();
      s = _apply(s, MergeTroops(slot: 2, fromIndex: 1, toIndex: 0));
      expect(s.realm(2).troops.single.men, 384);
      expect(s.realm(2).troops.single.quarteredMen, 316);
      final passedOn =
          _apply(s, TransferTroop(slot: 2, unitIndex: 0, targetSlot: 1));
      expect(_garrison(passedOn.realm(2)), 0);
      expect(passedOn.realm(2).troopCapacity, 56);
      s = _apply(s, DisbandTroop(slot: 2, unitIndex: 0));
      expect(_garrison(s.realm(2)), 0);
      expect(freeQuarters(s.realm(2)), 372);
    });

    test('lost quarters cost no gifted men, famine does', () {
      final realm = _received().realm(2);
      realm.towns.first.garrison = 0;
      cutGarrisonTroops(realm, 316);
      expect(realm.troops.single.men, 68);

      final starving = _received().realm(2);
      removeArmyMen(starving, 100);
      expect(starving.armySize, 284);
      expect(starving.quarteredMen, _garrison(starving));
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

    test('gifted men stay when the camp breaks up', () {
      final s = _received();
      final realm = s.realm(2);
      // As after a war: 60 men raised without quarters, 56 beds free.
      realm.troops.first.men += 60;
      expect(breakUpFieldCamp(realm, Rng(1)), 4);
      expect(realm.troops.map((t) => t.men), [372, 68]);
      expect(realm.quarteredMen, _garrison(realm));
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
        expect(s.realm(2).armySize, 316 + 68 + 153);
        expect(s.realm(3).troops, isEmpty);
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

    test('a realm that falls in the war reports no field camp', () {
      var s = _game()..currentPlayer = 1;
      startWar(s, 1, 2, Rng(1));
      s = _apply(s, _recruit(2, 153));
      s.pendingDecisions.clear();
      beginWarRounds(s, Rng(1));
      for (var i = 0; i < s.map.owner.length; i++) {
        if (s.map.owner[i] == 2) {
          transferTile(s, i % s.map.width, i ~/ s.map.width, 1, []);
        }
      }
      s.activeWar!
        ..attackerWantsPeace = true
        ..defenderWantsPeace = true;
      final events = <GameEvent>[];
      endWarRound(s, Rng(1), events);
      expect(s.realm(2).isVacant, isTrue);
      expect(events.where((e) => e.type == 'fieldCampBrokenUp'), isEmpty);
    });
  });
}
