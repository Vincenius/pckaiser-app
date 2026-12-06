import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameState game(
    {Ruleset ruleset = Ruleset.classic,
    int humans = 1,
    int seed = 2026,
    AiDifficulty difficulty = AiDifficulty.mittel}) {
  return startGame(
          newGame(GameSetup(
            humans: [
              for (var i = 1; i <= humans; i++)
                HumanPlayerSetup(
                    founderName: 'P$i',
                    gender: 0,
                    countrySlot: i,
                    dorfName: 'D$i'),
            ],
            reformationYear: 1020,
            ottomanYear: 1040,
            seed: seed,
            ruleset: ruleset,
            aiDifficulty: difficulty,
          )),
          Rng(7))
      .state;
}

/// Turns the land tile ([x],[y]) into [slot]'s, whoever owned it.
void own(GameState s, int slot, int x, int y, int building) {
  final i = s.map.index(x, y);
  final old = s.map.owner[i];
  if (old != 0) s.realm(old).tileCount[s.map.building[i]]--;
  s.map.owner[i] = slot;
  s.map.building[i] = building;
  s.realm(slot).tileCount[building]++;
}

Troop unit(GameState s, int slot, int x, int y,
    {int men = 1000, int cls = 0, int quality = 1}) {
  final t = Troop(
      id: s.nextUnitId++,
      name: 'U$slot-${s.nextUnitId}',
      men: men,
      troopClass: cls,
      quality: quality,
      garrisonCounted: false,
      x: x,
      y: y);
  s.realm(slot).troops.add(t);
  return t;
}

/// Slot 1 at war with its neighbour, slot 2 (AI), which owns a bare land
/// tile next to slot 1's seat.
(GameState, int, int) war({int warRealmTiles = 1}) {
  final s = game()..year = 1010;
  final c = s.realm(1);
  final (x, y) = s.map
      .neighborsOf(c.capitalX, c.capitalY)
      .firstWhere((t) => s.map.isLandAt(t.$1, t.$2));
  // The neighbour tile may hold slot 1's village: replace it by a field.
  c.towns.removeWhere((t) => t.x == x && t.y == y);
  own(s, 2, x, y, Building.kornfeld);
  unit(s, 1, c.capitalX, c.capitalY);
  startWar(s, 1, 2, Rng(1));
  return (s, x, y);
}

void throwsModern(void Function() f) {
  expect(
      f,
      throwsA(isA<ActionException>().having(
          (e) => e.message, 'message', coreMessage('modernRulesOnly'))));
}

void main() {
  group('choice', () {
    test('modern is the default, also for old saves and unknown names', () {
      expect(game(ruleset: Ruleset.modern).ruleset, Ruleset.modern);
      final json = game().toJson();
      expect(GameState.fromJson(json).ruleset, Ruleset.classic);
      expect(game().copy().ruleset, Ruleset.classic);
      expect(visibleStateFor(game(), 1).ruleset, Ruleset.classic);
      expect(GameState.fromJson({...json}..remove('ruleset')).ruleset,
          Ruleset.modern);
      expect(Ruleset.fromName('future'), Ruleset.modern);
    });
  });

  group('frozen numbers', () {
    test('shared constants a classic game reads keep the original values', () {
      // A modern change to one of these must split the constant first.
      expect(Building.value, [0, 100, 150, 1000, 2500, 5000, 5000, 10000, 700]);
      expect(
          Building.cost, [null, 100, 150, 1000, null, null, 5000, 10000, 700]);
      expect(Building.shipCost, 700);
      expect(demolishCost, 100);
      expect(relocateCapitalCost, 5000);
      expect(shipInvestmentPerHafen, 600);
      expect([
        for (final r in [0, 1, 2]) religionChangeCost(r)
      ], [
        0,
        500,
        1000
      ]);
      expect(recruitCostPerMan, 5);
      expect(soeldnerCostPerMan, 50);
      expect([
        for (final c in [0, 1, 2]) classSurcharge(c)
      ], [
        0,
        500,
        1000
      ]);
      expect(powerPerManOf(2, 1), 0.7);
      expect([economySpyCost, militarySpyCost, assassinCost, guardCost],
          [200, 200, 250, 100]);
      expect([guardCap, maxAgentsPerMission], [50, 30]);
      expect(World.kurfuerstSeats, 7);
      expect([TroopQuality.soeldner, TroopQuality.janitscharen], [3, 50]);
      expect(firstWarYear, 1010);
      expect([minEventYear, defaultWarStartYear], [1011, 1010]);
    });

    test('classic constants', () {
      expect(classicReligionChangePopularityCost, 70);
      expect(classicTributeDivisor, 10);
      expect(classicDrillCostPerMan, 5);
      expect(classicWarDecidedScore, 1000);
      expect(classicWarScoreCapitalBonus, 3000);
      expect(classicDecisiveShare, 0.4);
      expect([classicDiseaseLow, classicDiseaseHigh], [150, 250]);
      expect(classicJanissaries, 1000);
      expect(classicAiWarGate, 7);
      expect(classicUprisingPopularity, 20);
      expect(classicBankruptcyThresholds,
          [10000, 15000, 20000, 30000, 40000, 50000, 75000, 100000]);
      expect(classicMarriageAcceptOneIn, 4);
      expect(
          [classicVillageFoundingPopulation, classicVillageFoundingPopulationRoll],
          [75, 50]);
      expect([classicMarktPopulation, classicStadtPopulation], [500, 1000]);
    });

    test('market prices, harbours, tax and wages', () {
      final s = game();
      final r = s.realm(1);
      for (var seed = 0; seed < 50; seed++) {
        rollMarketPrices(s, Rng(seed));
        expect(s.grainPrice, inInclusiveRange(1.0, 2.0));
        expect(s.cattlePrice, inInclusiveRange(1.5, 2.5));
        r
          ..treasury = 0
          ..taxRate = 200; // ignored
        r.tileCount[Building.hafen] = 0;
        final report = runEconomy(s, r, Rng(seed));
        expect(
            report.tax, inInclusiveRange(r.population, 2 * r.population - 1));
        expect(report.taxPopularity, 0);
      }
      r.tileCount[Building.hafen] = 10;
      expect(runEconomy(s, r, Rng(1)).harborIncome, inInclusiveRange(0, 690));
      unit(s, 1, r.capitalX, r.capitalY, men: 100);
      expect(runEconomy(s, r, Rng(1)).wages, 50);
    });
  });

  group('economy and popularity', () {
    test('10 % tribute, also while the throne is vacant', () {
      final s = game();
      final r = s.realm(1)
        ..treasury = 100000
        ..population = 0;
      expect(s.kaiserId, isNull);
      final before = s.kaiserPot;
      expect(runEconomy(s, r, Rng(1)).tribute, 10000);
      expect(s.kaiserPot - before, 10000);
      final m = game(ruleset: Ruleset.modern);
      m.realm(1).treasury = 100000;
      expect(runEconomy(m, m.realm(1), Rng(1)).tribute, 0);
    });

    test('the office holder collects the pot without an action', () {
      final s = game();
      s
        ..kaiserId = s.realm(1).rulerId
        ..kaiserPot = 5000;
      throwsModern(() => applyAction(s, CollectTribute(slot: 1), Rng(1)));
      // Run the whole round so slot 1's upkeep comes around.
      var t = s;
      do {
        t = completeTurn(t, Rng(t.rngSeed)).state;
      } while (t.currentPlayer != 1);
      expect(t.events.any((e) => e.type == 'tributeCollected' && e.slot == 1),
          isTrue);
    });

    test('food: rounded efficiency and the traced mood formula', () {
      final s = game();
      final r = s.realm(1);
      r.tileCount[Building.kornfeld] = 10;
      r.tileCount[Building.weide] = 0;
      r.towns.single.population = 150; // efficiency 1.5 → 2
      r
        ..population = 150
        ..popularity = 50
        ..grainHarvest = 0
        ..livestockHarvest = 0;
      final report = runFoodAndPopulation(s, r, Rng(3), []);
      expect(report.grainYield % 20, 0);
      expect(report.grainYield, inInclusiveRange(400, 680));
      expect(report.surplusPercent, 15);
      // +5 % cap: 50 → 53, then −1…−3 because there is no livestock.
      expect(r.popularity, inInclusiveRange(50, 52));
    });

    test('a famine takes up to 30/82 of the people and deserts the army', () {
      var worst = 0;
      for (var seed = 0; seed < 60; seed++) {
        final s = game();
        final r = s.realm(1);
        r.tileCount[Building.kornfeld] = 0;
        r.tileCount[Building.weide] = 0;
        r.towns.single
          ..population = 8200
          ..troopCapacity = 100
          ..garrison = 50;
        r
          ..population = 8200
          ..troopCapacity = 100
          ..grainHarvest = 0
          ..livestockHarvest = 0;
        unit(s, 1, r.capitalX, r.capitalY, men: 50);
        final report = runFoodAndPopulation(s, r, Rng(seed), []);
        if (report.populationDelta < worst) worst = report.populationDelta;
      }
      expect(worst, lessThan(-2500));
    });

    test('stores never spoil and growth ignores the fields', () {
      final s = game();
      final r = s.realm(1)
        ..grainHarvest = 1000000
        ..livestockHarvest = 1000000;
      final before = r.population;
      runFoodAndPopulation(s, r, Rng(1), []);
      expect(r.population, greaterThan(before));
      expect(r.grainHarvest, greaterThan(900000));
    });

    test('Züge come from the title', () {
      final s = game();
      final r = s.realm(1)..popularity = 100;
      for (final (cls, base) in [(1, 1), (13, 1), (8, 8), (10, 3), (24, 8)]) {
        r.titleClass = cls;
        for (var seed = 0; seed < 30; seed++) {
          expect(rollRealmMovement(s, r, Rng(seed)),
              inInclusiveRange(base, base + 5));
        }
      }
    });

    test('a religion change costs 70, down to 0', () {
      final s = game()..year = 1030;
      s.realm(1)
        ..treasury = 10000
        ..popularity = 60;
      final t = applyAction(s,
              ChangeReligion(slot: 1, religion: Religion.evangelisch), Rng(1))
          .state;
      expect(t.realm(1).popularity, 0);
    });

    test('a faith spreads only after its event year', () {
      final s = game()..year = 1020;
      expect(religionAvailable(s, Religion.evangelisch), isFalse);
      s.year = 1021;
      expect(religionAvailable(s, Religion.evangelisch), isTrue);
    });

    test('trade ships are back at once', () {
      final s = game();
      s.realm(1).treasury = 1000;
      s.realm(1).tileCount[Building.hafen] = 1;
      final t = applyAction(s, InvestShips(slot: 1, amount: 600), Rng(1)).state;
      expect(t.realm(1).pendingShipReturns, isEmpty);
      expect(t.realm(1).treasury, isNot(400));
      expect(t.events.last.type, 'shipsReturned');
    });

    test('modern-only actions are refused', () {
      final s = game();
      unit(s, 1, s.realm(1).capitalX, s.realm(1).capitalY);
      for (final action in <PlayerAction>[
        SetTaxRate(slot: 1, rate: 50),
        TrainTroop(slot: 1, unitIndex: 0, troopClass: 1),
        TransferTroop(slot: 1, targetSlot: 2, unitIndex: 0),
      ]) {
        throwsModern(() => applyAction(s, action, Rng(1)));
      }
      expect(transferableSlots(s, 1), isEmpty);
    });
  });

  group('land', () {
    test('claiming and building are two steps; Weide only on Berg', () {
      final s = game();
      final r = s.realm(1)
        ..treasury = 10000
        ..movementPoints = 10;
      final map = s.map;
      late int x, y;
      outer:
      for (y = 0; y < map.height; y++) {
        for (x = 0; x < map.width; x++) {
          if (map.ownerAt(x, y) == 0 &&
              map.terrainAt(x, y) == Terrain.ebene &&
              map.bordersSlot(x, y, 1)) {
            break outer;
          }
        }
      }
      final build = Build(slot: 1, x: x, y: y, building: Building.kornfeld);
      expect(
          () => applyAction(s, build, Rng(1)), throwsA(isA<ActionException>()));
      expect(planFieldCultivation(s, 1, [map.index(x, y)], Building.kornfeld),
          isEmpty);
      final claimed = applyAction(s, ClaimTile(slot: 1, x: x, y: y), Rng(1));
      expect(
          () => applyAction(claimed.state,
              Build(slot: 1, x: x, y: y, building: Building.weide), Rng(1)),
          throwsA(isA<ActionException>()));
      final built = applyAction(claimed.state, build, Rng(1)).state;
      expect(built.realm(1).movementPoints, r.movementPoints - 2);

      // Demolishing keeps the land.
      final razed =
          applyAction(built, Demolish(slot: 1, x: x, y: y), Rng(1)).state;
      expect(razed.map.ownerAt(x, y), 1);
      expect(razed.realm(1).tileCount[Building.none], 1);
    });

    test('a colony ship claims bare land', () {
      final s = game();
      final map = s.map;
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          if (!map.isWaterAt(x, y)) continue;
          for (final (lx, ly) in map.neighborsOf(x, y)) {
            if (!map.isLandAt(lx, ly) || map.ownerAt(lx, ly) != 0) continue;
            s.realm(1)
              ..ships.add(Ship(x: x, y: y))
              ..movementPoints = 1;
            final t = applyAction(
                    s,
                    ColonizeShip(
                        slot: 1, shipIndex: 0, x: lx, y: ly, townName: ''),
                    Rng(1))
                .state;
            expect(t.map.ownerAt(lx, ly), 1);
            expect(t.map.buildingAt(lx, ly), Building.none);
            expect(t.realm(1).towns, hasLength(1));
            return;
          }
        }
      }
      fail('no coast');
    });

    test('the seat stays where it is', () {
      final s = game();
      final r = s.realm(1)..treasury = 10000;
      final t = r.towns.single;
      t.buildingType = Building.stadt;
      s.map.building[s.map.index(t.x, t.y)] = Building.stadt;
      throwsModern(() =>
          applyAction(s, RelocateCapital(slot: 1, x: t.x, y: t.y), Rng(1)));
    });
  });

  group('army', () {
    test('no levy limit and no popularity cost', () {
      final s = game();
      final r = s.realm(1)
        ..treasury = 100000
        ..troopCapacity = 1000;
      r.towns.single.troopCapacity = 1000;
      final t = applyAction(
              s,
              RecruitTroops(slot: 1, men: 1000, troopClass: 0, name: 'H'),
              Rng(1))
          .state;
      expect(t.realm(1).armySize, 1000);
      expect(t.realm(1).popularity, r.popularity);
    });

    test('drilling costs 5 T per man on every level', () {
      final s = game();
      s.realm(1).treasury = 5000;
      unit(s, 1, 0, 0, men: 100, quality: 7);
      expect(drillCost(s.realm(1).troops.single, ruleset: s.ruleset), 500);
    });

    test('nobody dies on open ground', () {
      final (s, x, y) = war();
      s.map.terrain[s.map.index(x, y)] = Terrain.ebene;
      s.map.building[s.map.index(x, y)] = Building.kornfeld;
      final a = unit(s, 1, x, y, men: 5000, cls: 2);
      final b = unit(s, 2, x, y, men: 5000, cls: 2);
      expect(classicCombatLosses(s, a, b, Rng(1)), (0, 0));
    });

    test('losses follow own power and own tile defense', () {
      final (s, x, y) = war();
      s.map.terrain[s.map.index(x, y)] = Terrain.ebene;
      s.map.building[s.map.index(x, y)] = Building.burg; // defense 3
      final a = unit(s, 1, x, y, men: 10000, cls: 2); // power 7000
      final b = unit(s, 2, x, y, men: 10);
      for (var seed = 0; seed < 40; seed++) {
        final (la, lb) = classicCombatLosses(s, a, b, Rng(seed));
        expect(la, inInclusiveRange(0, 420)); // 7000 × 3 × 0.2 × 0.1
        expect(lb, 0);
      }
    });

    test('popularity gives no morale', () {
      final s = game();
      s.realm(1).popularity = 100;
      expect(moraleFactor(s, 1, defending: true), 1.0);
    });
  });

  group('war', () {
    test('both sides spend the year, nobody loses popularity, no truce', () {
      final (s, x, y) = war();
      expect(s.realm(1).warThisYear && s.realm(2).warThisYear, isTrue);
      final war_ = s.activeWar!;
      war_
        ..attackerWantsPeace = true
        ..defenderWantsPeace = true;
      endWarRound(s, Rng(1), []);
      expect(truceUntil(s, 1, 2), isNull);
      s
        ..activeWar = null
        ..realm(1).warThisYear = false;
      final before = s.realm(1).popularity;
      final t = applyAction(s, DeclareWar(slot: 1, targetSlot: 2), Rng(1));
      expect(t.state.realm(1).popularity, before);
      expect(t.state.realm(1).recentWars, 0);
    });

    test('the attacker opens every round', () {
      final (s, _, _) = war();
      s.activeWar!.round = 1;
      expect(warRoundOrder(s.activeWar!, ruleset: s.ruleset), [1, 2]);
    });

    test('reaching the capital takes the whole realm at once', () {
      final (s, x, y) = war();
      final enemy = s.realm(2);
      // Move slot 2's seat onto the neighbouring tile.
      s.map.building[s.map.index(x, y)] = Building.burg;
      enemy
        ..capitalX = x
        ..capitalY = y
        ..tileCount[Building.kornfeld] -= 1
        ..tileCount[Building.burg] += 1;
      final seat = s.realm(1);
      s.activeWar!.movesLeft[1] = [5];
      final t = applyAction(
          s,
          WarMove(
              slot: 1,
              unitIndex: 0,
              dx: x - seat.capitalX,
              dy: y - seat.capitalY),
          Rng(1));
      expect(t.state.activeWar, isNull);
      expect(t.state.realm(2).rulerId, t.state.realm(1).rulerId);
      expect(t.state.dynasty(2).status, DynastyStatus.human);
      expect(t.state.map.ownerAt(x, y), 2, reason: 'the slot is aliased');
      expect(t.events.map((e) => e.type),
          containsAll(['rulerCaptured', 'warWon']));
      expect(GameState.fromJson(t.state.toJson()).toJson(), t.state.toJson());
    });

    (GameState, Person) captureAi() {
      final (s, x, y) = war();
      s.map.building[s.map.index(x, y)] = Building.burg;
      s.realm(2)
        ..capitalX = x
        ..capitalY = y
        ..tileCount[Building.kornfeld] -= 1
        ..tileCount[Building.burg] += 1;
      s.dynasty(2).religion = Religion.evangelisch;
      final captured = s.person(s.realm(2).rulerId)!;
      s.realm(1).troops.single
        ..x = x
        ..y = y;
      captureRulerOnArrival(s, 1, x, y, Rng(1), []);
      return (s, captured);
    }

    test('a captured AI ruler answers convert-or-die, not the captor', () {
      final (s, captured) = captureAi();
      final ask = s.pendingDecisions.singleWhere((d) => d.type == 'coercion');
      final t = applyAction(
              s,
              ResolveDecision(
                  slot: 1, decisionId: ask.id, choice: {'apply': true}),
              Rng(3))
          .state;
      expect(t.pendingDecisions.where((d) => d.type == 'convertOrDie'), isEmpty);
      // Converted or executed, one of the two.
      expect(
          t.persons[captured.id] == null ||
              t.dynasty(captured.dynasty).religion == Religion.katholisch,
          isTrue);
    });

    test('a unit already standing on a new seat captures at round end', () {
      final (s, x, y) = war();
      s.realm(2)
        ..capitalX = x
        ..capitalY = y;
      s.realm(1).troops.single
        ..x = x
        ..y = y;
      endWarRound(s, Rng(1), []);
      expect(s.activeWar, isNull);
      expect(s.realm(2).rulerId, s.realm(1).rulerId);
    });

    test('a decisive score converts every occupied tile, even by peace', () {
      final (s, x, y) = war();
      s.realm(1).troops.single
        ..x = x
        ..y = y;
      s.activeWar!
        ..attackerWantsPeace = true
        ..defenderWantsPeace = true;
      // Slot 2 is an AI: its wish is recomputed, so settle directly.
      resolveWarEnd(s, Rng(1), []);
      expect(s.activeWar, isNull);
      expect(s.map.ownerAt(x, y), 1);
    });

    test('a limited claim: free bare land, debt is possible', () {
      final (s, x, y) = war();
      expect(settlementTileValue(s, Building.none), 0);
      s.realm(2).treasury = 0;
      s.activeWar!
        ..phase = WarPhase.settlement
        ..winnerSlot = 1
        ..remainingClaim = 500;
      finishSettlement(s, Rng(1), []);
      expect(s.realm(2).treasury, -500);
    });

    test('the score multiplies strength and tile value', () {
      final (s, x, y) = war();
      s.realm(1).troops.single
        ..x = x
        ..y = y;
      // 1000 infantry = strength 100; 100 × 100 × field value 100.
      expect(warScore(s, 1), 1000000);
    });

    test('a side plunders once per round; fields fall to nobody', () {
      final (s, x, y) = war();
      unit(s, 1, x, y, men: 1);
      unit(s, 1, x, y, men: 1);
      final t = applyAction(s, WarPlunder(slot: 1, x: x, y: y), Rng(1)).state;
      expect(t.map.ownerAt(x, y), 0);
      expect(t.map.buildingAt(x, y), Building.none);
      expect(t.map.devastatedUntil[t.map.index(x, y)], 0);
      own(t, 2, x, y, Building.kornfeld);
      expect(warPlunderBlocker(t, 1, x, y), 'sideAlreadyPlundered');
    });

    test('only own harbours embark troops', () {
      final (s, _, _) = war();
      expect(warHarborOwners(s, 1, 2), {1});
    });
  });

  group('people', () {
    test('commoners refuse three times out of four', () {
      var weddings = 0;
      for (var seed = 0; seed < 400; seed++) {
        final s = game();
        final t = applyAction(
            s,
            MarryCommoner(slot: 1, personId: s.realm(1).rulerId!),
            Rng(seed * 7919));
        if (t.events.any((e) => e.type == 'wedding')) weddings++;
      }
      expect(weddings, inInclusiveRange(60, 140));
    });

    test('a person without a partner may have a child anyway', () {
      var births = 0;
      for (var seed = 0; seed < 200; seed++) {
        final s = game();
        for (final d in s.dynasties) {
          // Nobody to marry.
          if (d.index != 1) d.religion = Religion.moslemisch;
        }
        final before = s.persons.length;
        runDynastyPhase(s, 1, Rng(seed * 104729), []);
        births += s.persons.length > before ? 1 : 0;
      }
      expect(births, inInclusiveRange(5, 60));
    });

    test('no protected first decade', () {
      expect(newPlayerProtectionActive(game()), isFalse);
      expect(newPlayerProtectionActive(game(ruleset: Ruleset.modern)), isTrue);
    });

    test('several assassin squads per round and target', () {
      final s = game();
      s.realm(1).treasury = 100000;
      var t = s;
      for (var i = 0; i < 2; i++) {
        t = applyAction(t,
                OrderAssassination(slot: 1, targetSlot: 2, agents: 30), Rng(1))
            .state;
      }
      expect([for (final o in t.assassinationOrders) o.count], [30, 30]);
    });

    test('an assassination always succeeds with 35 agents through', () {
      for (var seed = 0; seed < 50; seed++) {
        expect(classicMissionSucceeds(35, Rng(seed)), isTrue);
      }
      var lucky = 0;
      for (var seed = 0; seed < 400; seed++) {
        if (classicMissionSucceeds(0, Rng(seed * 7919))) lucky++;
      }
      expect(lucky, inInclusiveRange(80, 160)); // 30 %
    });
  });

  group('disasters and crises', () {
    test('the Janissaries are 1,000 men of quality 50', () {
      final s = game()..year = 1040;
      runWorldEvents(s, Rng(5), []);
      final guard = [
        for (final r in s.realms)
          ...r.troops.where((t) => t.name == 'Die Janitscharen'),
      ].single;
      expect([guard.men, guard.quality, guard.janissary], [1000, 50, false]);
    });

    test('bankruptcy strikes at once; no peasant revolt', () {
      final s = game();
      s.realm(2).treasury = -10002;
      final events = <GameEvent>[];
      runEliminationChecks(s, 2, Rng(1), events);
      expect(events.map((e) => e.type), contains('bankruptcy'));
      expect(s.realm(2).treasury, 5001);

      s.realm(3).popularity = 5;
      events.clear();
      runEliminationChecks(s, 3, Rng(1), events);
      expect(events, isEmpty);
      expect(s.realm(3).popularity, 5);
    });

    test('earthquakes strike from the first year', () {
      var quakes = 0;
      for (var seed = 0; seed < 100; seed++) {
        final s = game();
        final events = <GameEvent>[];
        runWorldEvents(s, Rng(seed * 7919), events);
        quakes += events.where((e) => e.type == 'earthquake').length;
      }
      expect(quakes, greaterThan(0));
    });
  });

  group('AI', () {
    for (final (seed, difficulty) in [
      (777, AiDifficulty.mittel),
      (4242, AiDifficulty.schwer),
      (99, AiDifficulty.leicht),
    ]) {
      test('30 realms, 200 years, $difficulty', () {
        var s = game(humans: 0, seed: seed, difficulty: difficulty);
        var steps = 0;
        var wars = 0;
        while (s.year < 1200 && steps++ < 8000) {
          final slot = s.currentPlayer;
          if (!s.realm(slot).isVacant) {
            final r = runAiTurn(s, slot, Rng(s.rngSeed));
            wars += r.events.where((e) => e.type == 'warDeclared').length;
            s = r.state;
          }
          expect(s.activeWar, isNull);
          expect(s.pendingDecisions, isEmpty);
          s = completeTurn(s, Rng(s.rngSeed)).state;
          if (s.events.last.type == 'gameWon' ||
              s.events.last.type == 'gameDraw') {
            break;
          }
          for (final r in s.realms) {
            final towns = r.towns;
            expect(
                r.population, towns.fold<int>(0, (a, t) => a + t.population));
            expect(towns.fold<int>(0, (a, t) => a + t.garrison), r.armySize,
                reason: 'garrisons of slot ${r.slot} in ${s.year}');
            expect(towns.every((t) => t.population >= 0), isTrue);
          }
        }
        expect(GameState.fromJson(s.toJson()).toJson(), s.toJson());
        // ignore: avoid_print
        print('$difficulty: year ${s.year}, $wars wars, '
            '${s.realms.where((r) => !r.isVacant).length} realms left, '
            'population ${s.realms.fold<int>(0, (a, r) => a + r.population)}');
      }, timeout: const Timeout(Duration(minutes: 3)));
    }
  });
}
