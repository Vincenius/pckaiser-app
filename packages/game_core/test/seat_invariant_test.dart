import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Seat invariant: a realm that still owns land ALWAYS has a valid seat.
/// Without one the capital-occupation victory can never fire and the map
/// draws no seat flag — the reported "enemy seat missing, war unwinnable"
/// bug. Covered here:
///  - the no-Burg fallback (re-seat onto ANY owned tile, even for humans),
///  - the repair at war start,
///  - the immediate re-seat when the settlement annexes the loser's capital,
///  - the human's free choice on top of the provisional seat.
void main() {
  late GameState state;

  setUp(() {
    state = startGame(
            newGame(GameSetup(
              humans: [
                HumanPlayerSetup(
                    founderName: 'Anna',
                    gender: 1,
                    countrySlot: 1,
                    dorfName: 'A'),
                HumanPlayerSetup(
                    founderName: 'Berta',
                    gender: 1,
                    countrySlot: 2,
                    dorfName: 'B'),
              ],
              reformationYear: 1020,
              ottomanYear: 1040,
              seed: 2026,
            )),
            Rng(7))
        .state;
    state.year = 1010;
    state.dynasty(2).status = DynastyStatus.ai;
    state.dynasty(2).humanPlayer = null;
  });

  /// Strips [slot] of every Stadt/Burg/Palast tile (hands them to nobody)
  /// and invalidates the seat, leaving only non-eligible land.
  void loseAllSeatTiles(int slot) {
    final map = state.map;
    for (var i = 0; i < map.terrain.length; i++) {
      if (map.owner[i] != slot) continue;
      final b = map.building[i];
      if (b == Building.stadt || b == Building.burg || b == Building.palast) {
        map.owner[i] = World.niemand;
      }
    }
  }

  /// Gives [slot] [count] Städte on unowned land.
  List<(int, int)> addSeatTiles(int slot, int count) {
    final map = state.map;
    final spots = <(int, int)>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width && spots.length < count; x++) {
        if (map.ownerAt(x, y) == World.niemand && !map.isWaterAt(x, y)) {
          map.owner[map.index(x, y)] = slot;
          map.building[map.index(x, y)] = Building.stadt;
          spots.add((x, y));
        }
      }
    }
    return spots;
  }

  group('no-Burg fallback seat', () {
    test('an AI realm with no eligible building re-seats onto any own tile',
        () {
      loseAllSeatTiles(2);
      final events = <GameEvent>[];
      reseatLostCapitals(state, Rng(1), events);

      final realm = state.realm(2);
      expect(state.map.ownerAt(realm.capitalX, realm.capitalY), 2,
          reason: 'the seat must land on own territory');
      expect(events.any((e) => e.type == 'capitalReseated'), isTrue);
    });

    test('a human realm with no eligible building re-seats automatically too',
        () {
      loseAllSeatTiles(1);
      final events = <GameEvent>[];
      reseatLostCapitals(state, Rng(1), events);

      final realm = state.realm(1);
      expect(state.map.ownerAt(realm.capitalX, realm.capitalY), 1,
          reason: 'nothing to choose from — the seat is placed automatically');
      expect(
          state.pendingDecisions
              .any((d) => d.type == 'relocateCapital' && d.decidingSlot == 1),
          isFalse,
          reason: 'no decision without an eligible Stadt/Burg/Palast');
    });

    test('the fallback picks the highest-value owned tile', () {
      loseAllSeatTiles(2);
      final events = <GameEvent>[];
      reseatLostCapitals(state, Rng(1), events);

      final realm = state.realm(2);
      final map = state.map;
      final seatValue =
          Building.value[map.buildingAt(realm.capitalX, realm.capitalY)];
      for (var i = 0; i < map.terrain.length; i++) {
        if (map.owner[i] != 2) continue;
        expect(
            seatValue, greaterThanOrEqualTo(Building.value[map.building[i]]));
      }
    });
  });

  group('war seat repair', () {
    test('startWar repairs a stale seat on both sides, even for a human', () {
      final map = state.map;
      final realm = state.realm(1); // human attacker with a lost seat
      map.owner[map.index(realm.capitalX, realm.capitalY)] = World.niemand;

      final events = <GameEvent>[];
      startWar(state, 1, 2, Rng(1), events: events);

      expect(map.ownerAt(realm.capitalX, realm.capitalY), 1,
          reason: 'a war must start with two capturable seats');
      expect(events.any((e) => e.type == 'capitalReseated'), isTrue);
    });

    // (The old "endWarRound repairs a stale mid-war seat" test is gone with
    // the per-round repair itself: startWar establishes the seat invariant
    // and no mid-war action can strip a seat tile — transfers only happen
    // at settlement, plunder never touches Stadt/Burg/Palast ownership.)

    test('the settlement re-seats a loser whose capital was annexed', () {
      final war = startWar(state, 1, 2, Rng(1));
      war.phase = WarPhase.settlement;
      war.winnerSlot = 1;
      war.remainingClaim = 0;
      final loser = state.realm(2);
      final events = <GameEvent>[];
      transferTile(state, loser.capitalX, loser.capitalY, 1, events);

      finishSettlement(state, Rng(1), events);

      expect(state.map.ownerAt(loser.capitalX, loser.capitalY), 2,
          reason: 'an AI loser re-seats immediately, not at the year start');
      expect(events.any((e) => e.type == 'capitalReseated'), isTrue);
    });

    test('a human loser gets a seat and the choice right at the settlement',
        () {
      final war = startWar(state, 2, 1, Rng(1));
      war.phase = WarPhase.settlement;
      war.winnerSlot = 2;
      war.remainingClaim = 0;
      final loser = state.realm(1); // human
      addSeatTiles(1, 2);
      final events = <GameEvent>[];
      transferTile(state, loser.capitalX, loser.capitalY, 2, events);

      finishSettlement(state, Rng(1), events);

      expect(state.map.ownerAt(loser.capitalX, loser.capitalY), 1);
      expect(hasOpenSeatChoice(state, 1), isTrue);
    });
  });

  group('demolishing the seat', () {
    ActionResult demolishSeat() {
      final realm = state.realm(1)
        ..treasury = 10000
        ..movementPoints = 5;
      state.currentPlayer = 1;
      return applyAction(state,
          Demolish(slot: 1, x: realm.capitalX, y: realm.capitalY), Rng(1));
    }

    test('modern forbids it', () {
      expect(demolishSeat, throwsA(isA<ActionException>()));
    });

    test('a former seat may be demolished after moving', () {
      final realm = state.realm(1);
      final (x, y) = (realm.capitalX, realm.capitalY);
      final (nx, ny) = addSeatTiles(1, 1).single;
      state.currentPlayer = 1;
      realm
        ..treasury = 10000
        ..movementPoints = 5;
      var s =
          applyAction(state, RelocateCapital(slot: 1, x: nx, y: ny), Rng(1))
              .state;
      s = applyAction(s, Demolish(slot: 1, x: x, y: y), Rng(1)).state;
      expect(s.map.ownerAt(x, y), World.niemand);
    });

    test('classic keeps the original rule', () {
      state = GameState.fromJson(
          state.toJson()..['ruleset'] = Ruleset.classic.name);
      final realm = state.realm(1);
      final s = demolishSeat().state;
      expect(s.map.ownerAt(realm.capitalX, realm.capitalY), 1,
          reason: 'the tile stays owned, so the seat stays valid');
    });
  });

  group('provisional seat', () {
    late (int, int) other;

    /// Slot 1 loses its seat and keeps two Städte.
    void loseSeat() {
      final realm = state.realm(1);
      final spots = addSeatTiles(1, 2);
      state.map.owner[state.map.index(realm.capitalX, realm.capitalY)] =
          World.niemand;
      ensureRealmSeat(state, 1, Rng(1), <GameEvent>[]);
      other = spots.firstWhere((s) => s != (realm.capitalX, realm.capitalY));
    }

    GameState answer(GameState s, {(int, int)? pick}) => applyAction(
            s,
            ResolveDecision(
              slot: 1,
              decisionId: s.pendingDecisions
                  .firstWhere((d) => d.type == 'relocateCapital')
                  .id,
              choice: {
                if (pick != null) 'x': pick.$1,
                if (pick != null) 'y': pick.$2
              },
            ),
            Rng(1))
        .state;

    test('the choice survives the year start', () {
      loseSeat();
      reseatLostCapitals(state, Rng(1), <GameEvent>[]);
      expect(hasOpenSeatChoice(state, 1), isTrue);
    });

    test('a single seat tile leaves nothing to choose', () {
      final realm = state.realm(1);
      addSeatTiles(1, 1);
      state.map.owner[state.map.index(realm.capitalX, realm.capitalY)] =
          World.niemand;
      ensureRealmSeat(state, 1, Rng(1), <GameEvent>[]);
      expect(state.map.ownerAt(realm.capitalX, realm.capitalY), 1);
      expect(hasOpenSeatChoice(state, 1), isFalse);
    });

    test('the choice is closed once the other tiles are gone', () {
      loseSeat();
      state.map.owner[state.map.index(other.$1, other.$2)] = World.niemand;
      ensureRealmSeat(state, 1, Rng(1), <GameEvent>[]);
      expect(hasOpenSeatChoice(state, 1), isFalse);
    });

    test('losing the provisional seat too keeps one choice', () {
      loseSeat();
      addSeatTiles(1, 1);
      final realm = state.realm(1);
      state.map.owner[state.map.index(realm.capitalX, realm.capitalY)] =
          World.niemand;
      ensureRealmSeat(state, 1, Rng(1), <GameEvent>[]);
      expect(state.map.ownerAt(realm.capitalX, realm.capitalY), 1);
      expect(state.pendingDecisions.where((d) => d.type == 'relocateCapital'),
          hasLength(1));
    });

    test('no answer keeps the provisional seat for good', () {
      loseSeat();
      final before = (state.realm(1).capitalX, state.realm(1).capitalY);
      final s = answer(state);
      expect((s.realm(1).capitalX, s.realm(1).capitalY), before);
      expect(hasOpenSeatChoice(s, 1), isFalse);
    });

    test('picking the provisional seat keeps it without an event', () {
      loseSeat();
      final realm = state.realm(1);
      final s = answer(state, pick: (realm.capitalX, realm.capitalY));
      expect(hasOpenSeatChoice(s, 1), isFalse);
      expect(s.events.any((e) => e.type == 'capitalRelocated'), isFalse);
    });

    test('the menu move is free once, then costs again', () {
      loseSeat();
      state.currentPlayer = 1;
      state.realm(1).treasury = 10000;
      final home = (state.realm(1).capitalX, state.realm(1).capitalY);
      var s = applyAction(
              state, RelocateCapital(slot: 1, x: other.$1, y: other.$2), Rng(1))
          .state;
      expect(s.realm(1).treasury, 10000);
      expect(hasOpenSeatChoice(s, 1), isFalse);
      s = applyAction(
              s, RelocateCapital(slot: 1, x: home.$1, y: home.$2), Rng(1))
          .state;
      expect(s.realm(1).treasury, 10000 - relocateCapitalCost);
    });

    test('a war blocks the choice but does not drop it', () {
      loseSeat();
      final seat = (state.realm(1).capitalX, state.realm(1).capitalY);
      startWar(state, 2, 1, Rng(1), events: <GameEvent>[]);

      expect((state.realm(1).capitalX, state.realm(1).capitalY), seat);
      expect(() => answer(state, pick: other), throwsA(isA<ActionException>()));
      state.currentPlayer = 1;
      expect(
          () => applyAction(state,
              RelocateCapital(slot: 1, x: other.$1, y: other.$2), Rng(1)),
          throwsA(isA<ActionException>()));

      state.activeWar = null;
      final s = answer(state, pick: other);
      expect((s.realm(1).capitalX, s.realm(1).capitalY), other);
    });

    test('a war blocks the paid move too', () {
      loseSeat();
      final s = answer(state);
      s.currentPlayer = 1;
      s.realm(1).treasury = 10000;
      final move = RelocateCapital(slot: 1, x: other.$1, y: other.$2);
      startWar(s, 2, 1, Rng(1), events: <GameEvent>[]);
      expect(() => applyAction(s, move, Rng(1)), throwsA(isA<ActionException>()));
      s.activeWar = null;
      expect(applyAction(s, move, Rng(1)).state.realm(1).treasury,
          10000 - relocateCapitalCost);
    });

    test('a timeout during the war still resolves the decision', () {
      loseSeat();
      startWar(state, 2, 1, Rng(1), events: <GameEvent>[]);
      expect(hasOpenSeatChoice(answer(state), 1), isFalse);
    });
  });
}
