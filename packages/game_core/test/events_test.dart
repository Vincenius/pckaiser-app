import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameState freshGame(
        {int seed = 2026, int reformation = 1020, int ottoman = 1040}) =>
    startGame(
            newGame(GameSetup(
              humans: [
                HumanPlayerSetup(
                    founderName: 'Anna',
                    gender: 1,
                    countrySlot: 1,
                    dorfName: 'A'),
              ],
              reformationYear: reformation,
              ottomanYear: ottoman,
              seed: seed,
            )),
            Rng(seed))
        .state;

void main() {
  group('Reformation & Ottoman invasion (§18.3/§18.4)', () {
    test('Reformation converts one AI dynasty at the chosen year', () {
      final state = freshGame();
      state.year = state.reformationYear - 1;
      final events = <GameEvent>[];
      // Trigger the world phase via a full round wrap.
      var s = state;
      for (var i = 0; i < 30; i++) {
        s = completeTurn(s, Rng(s.rngSeed)).state;
      }
      expect(s.year, s.reformationYear);
      expect(s.events.any((e) => e.type == 'reformation'), isTrue);
      final protestant =
          s.dynasties.where((d) => d.religion == Religion.evangelisch).toList();
      expect(protestant, hasLength(1));
      expect(protestant.single.status, DynastyStatus.ai);
      expect(events, isEmpty);
    });

    test(
        'Ottoman invasion converts one AI realm and spawns the scaled, '
        'janissary-flagged guard (deviation 2026-07-28)', () {
      final state = freshGame();
      state.year = state.ottomanYear - 1;
      var s = state;
      for (var i = 0; i < 30; i++) {
        s = completeTurn(s, Rng(s.rngSeed)).state;
      }
      expect(s.year, s.ottomanYear);
      final muslim =
          s.dynasties.where((d) => d.religion == Religion.moslemisch).toList();
      expect(muslim, hasLength(1));
      expect(muslim.single.status, DynastyStatus.ai);
      final realm = s.realm(muslim.single.index);
      final guard = realm.troops.where((t) => t.janissary).toList();
      expect(guard, hasLength(1));
      expect(guard.single.name, 'Die Janitscharen');
      // Scaled to the world and modest quality — never the original's
      // near-unbeatable flat 1,000 men at 50.
      expect(guard.single.quality, TroopQuality.janitscharenGuard);
      expect(guard.single.men, inInclusiveRange(200, 1000));
      expect(guard.single.garrisonCounted, isTrue);
      expect(realm.armySize, lessThanOrEqualTo(realm.troopCapacity));
      expect(realm.towns.first.name, endsWith('sburg'));
      final ev = s.events.firstWhere((e) => e.type == 'ottomanInvasion');
      expect(ev.payload['men'], guard.single.men);
    });

    test('Ottoman invasion never converts a human realm', () {
      // Only one realm with towns left: the human's own. The event must
      // skip entirely rather than fall back to a human realm.
      final state = freshGame();
      state.year = state.ottomanYear - 1;
      for (final realm in state.realms) {
        if (realm.slot == 1) continue;
        realm.towns.clear();
      }
      var s = state;
      for (var i = 0; i < 30; i++) {
        s = completeTurn(s, Rng(s.rngSeed)).state;
      }
      expect(s.year, s.ottomanYear);
      expect(s.dynasty(1).religion, isNot(Religion.moslemisch));
      expect(s.events.any((e) => e.type == 'ottomanInvasion'), isFalse);
    });
  });

  group('Janissary loyalty (§18.4 rework, deviation 2026-07-28)', () {
    // Plants a janissary guard in [slot] with the same garrison/capacity
    // bookkeeping the invasion uses.
    Troop plantJanissaries(GameState s, int slot, {int men = 300}) {
      final realm = s.realm(slot);
      final town = realm.towns.first;
      town.population += men;
      town.troopCapacity += men;
      town.garrison += men;
      realm.population += men;
      realm.troopCapacity += men;
      final troop = Troop(
        id: s.nextUnitId++,
        name: 'Die Janitscharen',
        men: men,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.janitscharenGuard,
        garrisonCounted: true,
        janissary: true,
        x: town.x,
        y: town.y,
      );
      realm.troops.add(troop);
      s.rebuildTroopMarkers();
      return troop;
    }

    test('the guard disbands instead of following a realm merge', () {
      final s = freshGame();
      plantJanissaries(s, 2);
      final events = <GameEvent>[];
      mergeRealms(s, 3, 2, Rng(1), events);
      expect(s.realm(3).troops.where((t) => t.janissary), isEmpty);
      expect(s.realm(2).troops, isEmpty);
      expect(events.any((e) => e.type == 'janissariesDisbanded'), isTrue);
    });

    test('the guard disbands when a replacement dynasty takes the slot', () {
      final s = freshGame();
      plantJanissaries(s, 2);
      final events = <GameEvent>[];
      foundReplacementDynasty(s, 2, Rng(1), events);
      expect(s.realm(2).troops.where((t) => t.janissary), isEmpty);
      expect(events.any((e) => e.type == 'janissariesDisbanded'), isTrue);
    });

    test('the guard disbands when another house inherits the realm', () {
      final s = freshGame();
      plantJanissaries(s, 2);
      final rulerId = s.realm(2).rulerId!;
      final ruler = s.persons[rulerId]!;
      final events = <GameEvent>[];
      // Reduce house 2 to its ruler so the death triggers the windfall
      // inheritance to a random other living ruler.
      for (final id in List.of(s.dynasty(2).memberIds)) {
        if (id == rulerId) continue;
        removePersonFromWorld(s, s.persons[id]!, Rng(7), events);
      }
      handleDeath(s, ruler, Rng(7), events);
      expect(s.realm(2).rulerId, isNotNull);
      expect(s.realm(2).troops.where((t) => t.janissary), isEmpty);
      expect(events.any((e) => e.type == 'janissariesDisbanded'), isTrue);
    });

    test('normal succession within the same house keeps the guard', () {
      final s = freshGame();
      plantJanissaries(s, 2);
      final rulerId = s.realm(2).rulerId!;
      final ruler = s.persons[rulerId]!;
      final events = <GameEvent>[];
      // Give the ruler a same-house heir.
      final heir = Person(
        id: s.nextPersonId++,
        name: 'Erbe',
        age: 20,
        dynasty: 2,
        gender: 0,
      );
      s.persons[heir.id] = heir;
      s.dynasty(2).memberIds.add(heir.id);
      handleDeath(s, ruler, Rng(7), events);
      expect(s.realm(2).rulerId, heir.id);
      expect(s.realm(2).troops.where((t) => t.janissary), hasLength(1));
      expect(events.any((e) => e.type == 'janissariesDisbanded'), isFalse);
    });
  });

  group('earthquake (§18.1)', () {
    test('never strikes before year 1010 (grace period)', () {
      for (var seed = 0; seed < 100; seed++) {
        final s = freshGame(seed: 2026).copy();
        s.year = 1009;
        final events = <GameEvent>[];
        runWorldEvents(s, Rng(seed), events);
        expect(events.where((e) => e.type == 'earthquake'), isEmpty);
      }
    });

    test('fires eventually and keeps the bookkeeping consistent', () {
      var s = freshGame(seed: 13);
      var quake = false;
      for (var round = 0; round < 60 && !quake; round++) {
        for (var i = 0; i < 30; i++) {
          s = completeTurn(s, Rng(s.rngSeed)).state;
        }
        quake = s.events.any((e) => e.type == 'earthquake');
      }
      expect(quake, isTrue, reason: '10%/round should fire within 60 rounds');
      // Bookkeeping invariants after the quake.
      for (final realm in s.realms) {
        final counted = List.filled(9, 0);
        for (var i = 0; i < s.map.terrain.length; i++) {
          if (s.map.owner[i] == realm.slot) counted[s.map.building[i]]++;
        }
        expect(realm.tileCount, counted,
            reason: 'slot ${realm.slot} tileCount after earthquake');
      }
    });
  });

  group('elimination (§19)', () {
    test('below 20 a new house takes the realm, whatever the family size', () {
      for (final extra in [0, 4]) {
        final state = freshGame();
        final dynasty = state.dynasty(1);
        final realm = state.realm(1);
        for (var i = 0; i < extra; i++) {
          final p = Person(
              id: state.nextPersonId++,
              name: 'M$i',
              age: 20,
              dynasty: 1,
              gender: 0);
          state.persons[p.id] = p;
          dynasty.memberIds.add(p.id);
        }
        realm
          ..popularity = 19
          ..treasury = 1234
          ..hungerYears = 3
          ..recentWars = 2;
        final oldMembers = List.of(dynasty.memberIds);
        final population = realm.population;
        final events = <GameEvent>[];
        runEliminationChecks(state, 1, Rng(3), events);
        final uprising = events.singleWhere((e) => e.type == 'internalStrife');
        expect(uprising.payload['human'], isTrue,
            reason: 'the flag keys the client\'s "you lost your realm" popup');
        expect(state.year, 1000, reason: 'the protection does not cover it');
        expect(dynasty.status, DynastyStatus.ai);
        expect(state.humanLossReason, 'internalStrife');
        expect(dynasty.memberIds, [realm.rulerId]);
        expect(oldMembers.any(state.persons.containsKey), isFalse);
        expect(realm.popularity, 50);
        expect(realm.treasury, 1234);
        expect(realm.population, population);
        expect([realm.hungerYears, realm.recentWars], [0, 0]);
      }
    });

    test('at exactly 20 nothing happens', () {
      final state = freshGame();
      state.realm(1).popularity = 20;
      final events = <GameEvent>[];
      runEliminationChecks(state, 1, Rng(3), events);
      expect(events, isEmpty);
    });

    test('an AI realm falls too, without debts for the new house', () {
      final state = freshGame();
      final dynasty = state.dynasty(2);
      dynasty.status = DynastyStatus.ai;
      dynasty.humanPlayer = null;
      state.realm(2)
        ..popularity = 10
        ..treasury = -500;
      final oldRuler = state.realm(2).rulerId;
      final events = <GameEvent>[];
      runEliminationChecks(state, 2, Rng(3), events);
      final uprising = events.singleWhere((e) => e.type == 'internalStrife');
      expect(uprising.payload['human'], isFalse);
      expect(state.realm(2).rulerId, isNot(oldRuler));
      expect(state.realm(2).treasury, 0);
    });

    test('an uprising in an inherited realm spares the ruler\'s own house', () {
      final state = freshGame();
      final ruler = state.realm(1).rulerId;
      state.realm(2)
        ..rulerId = ruler
        ..popularity = 10;
      runEliminationChecks(state, 2, Rng(3), <GameEvent>[]);
      expect(state.realm(2).rulerId, isNot(ruler));
      expect(state.realm(1).rulerId, ruler);
      expect(state.dynasty(1).status, DynastyStatus.human);
    });

    test('bankruptcy stays suppressed in the protection window', () {
      final state = freshGame();
      state.realm(1).treasury = -50000;
      final events = <GameEvent>[];
      runEliminationChecks(state, 1, Rng(3), events);
      expect(events, isEmpty);
      expect(state.realm(1).debtTurns, 0);
    });

    test('bankruptcy seizes tiles and installs a replacement dynasty', () {
      final state = freshGame();
      state.year = 1010;
      final realm = state.realm(2);
      final oldRuler = realm.rulerId;
      realm.treasury = -12000; // Ritter limit 10,000
      // The grace period has already elapsed: this turn forecloses.
      realm.debtTurns = bankruptcyGraceTurns - 1;
      final events = <GameEvent>[];
      runEliminationChecks(state, 2, Rng(3), events);
      expect(events.any((e) => e.type == 'bankruptcy'), isTrue);
      expect(realm.rulerId, isNot(oldRuler));
      expect(realm.treasury, inInclusiveRange(500, 25000),
          reason: 'replacement treasury clamp (§5)');
      expect(state.dynasty(2).memberIds, hasLength(1));
      // 12,000 debt → 2 seizures; the starting Burg gets seized.
      expect(realm.tileCount[Building.burg], 0);
    });

    test(
        'bankruptcy seizure removes the seized town\'s garrison without '
        'double-cutting other garrisons', () {
      final state = freshGame();
      state.year = 1010;
      final realm = state.realm(2);
      // Promote the starting Dorf to a (seizable) Stadt and garrison it.
      final town = realm.towns.single;
      final index = state.map.index(town.x, town.y);
      realm.tileCount[state.map.building[index]]--;
      state.map.building[index] = Building.stadt;
      realm.tileCount[Building.stadt]++;
      town.buildingType = Building.stadt;
      town.troopCapacity = 50;
      town.garrison = 20;
      realm.troopCapacity = realm.towns.fold(0, (n, t) => n + t.troopCapacity);
      realm.troops.add(Troop(
          name: 'Garde',
          men: 20,
          troopClass: TroopClass.infanterie,
          quality: TroopQuality.regular,
          garrisonCounted: true,
          x: town.x,
          y: town.y));

      realm.treasury = -12000; // Ritter limit 10,000 → 2 seizures
      realm.debtTurns = bankruptcyGraceTurns - 1; // grace elapsed
      runEliminationChecks(state, 2, Rng(3), <GameEvent>[]);

      expect(realm.towns, isEmpty, reason: 'the Stadt was seized');
      expect(realm.armySize, 0);
      expect(realm.troops, isEmpty,
          reason: 'the garrisoned unit\'s men vanished with the town');
    });

    test('debt within the title limit is tolerated', () {
      final state = freshGame();
      state.year = 1010;
      final realm = state.realm(2);
      final ruler = realm.rulerId;
      realm.treasury = -9000;
      runEliminationChecks(state, 2, Rng(3), []);
      expect(realm.rulerId, ruler);
    });
  });

  group('long-run integration', () {
    test('100 years with everything enabled keeps core invariants', () {
      var s = freshGame(seed: 4711);
      for (var turn = 0; turn < 100 * 30; turn++) {
        s = completeTurn(s, Rng(s.rngSeed)).state;
        if (s.events.isNotEmpty && s.events.last.type == 'gameWon') break;
      }
      for (final realm in s.realms) {
        expect(realm.popularity, inInclusiveRange(0, 100));
        expect(realm.population, greaterThanOrEqualTo(0));
        final townPop = realm.towns.fold(0, (n, t) => n + t.population);
        expect(realm.population, townPop,
            reason: 'slot ${realm.slot} population sum');
        final counted = List.filled(9, 0);
        for (var i = 0; i < s.map.terrain.length; i++) {
          if (s.map.owner[i] == realm.slot) counted[s.map.building[i]]++;
        }
        expect(realm.tileCount, counted,
            reason: 'slot ${realm.slot} tileCount');
      }
      // The state must still serialize.
      final json = s.toJson();
      expect(GameState.fromJson(json).toJson(), json);
    });
  });

  group('disease mercy rule (§18.2 [DEVIATION])', () {
    test('the last living member of a dynasty always survives an outbreak', () {
      for (var seed = 0; seed < 10; seed++) {
        final state = freshGame(seed: 2026);
        state.year = 1010; // protection window over
        // Slot 1's founder stays the lone member of their dynasty; pad
        // the world above the certain-outbreak threshold (> 250 persons)
        // by enlarging the OTHER dynasties.
        final loneId = state.dynasty(1).memberIds.single;
        var id = state.nextPersonId;
        while (state.persons.length <= 260) {
          final slot = 2 + (id % 29);
          final filler = Person(
              id: id, name: 'P$id', age: 30, dynasty: slot, gender: id % 2);
          state.persons[id] = filler;
          state.dynasty(slot).memberIds.add(id);
          id++;
        }
        state.nextPersonId = id;

        final events = <GameEvent>[];
        runWorldEvents(state, Rng(seed), events);
        expect(events.any((e) => e.type == 'disease'), isTrue,
            reason: '> 250 persons → certain outbreak');
        expect(state.persons[loneId], isNotNull,
            reason: 'seed $seed killed the last member of dynasty 1');
        expect(state.persons.length, lessThan(261),
            reason: 'population control still works');
      }
    });
  });
}
