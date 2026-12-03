import 'dart:math' as math;

import '../rng/rng.dart';
import '../rules/population.dart';
import '../state/constants.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';

/// Food, growth, famine and popularity of the classic ruleset
/// (ORIGINAL_GAME.md §8). FROZEN, see classic_rules.dart. The caller
/// ([runFoodAndPopulation]) already handled the population ≤ 1 case.
FoodReport runClassicFood(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  final report = FoodReport();

  // §8.1
  final grainFields = realm.tileCount[Building.kornfeld];
  final livestockFields = realm.tileCount[Building.weide];
  final fields = grainFields + livestockFields;
  if (fields > 0) {
    final efficiency = ((realm.population - realm.armySize) / fields / 10)
        .clamp(0.5, 2.0)
        .round();
    report.grainYield = efficiency * (rng.nextInt(15) + 20) * grainFields;
    report.livestockYield =
        efficiency * (rng.nextInt(10) + 20) * livestockFields;
    realm.grainHarvest += report.grainYield;
    realm.livestockHarvest += report.livestockYield;
  }

  // §8.2 surplus, then §8.4 food satisfaction.
  final stock = realm.grainHarvest + realm.livestockHarvest;
  final s =
      ((stock - realm.population) * 100 ~/ realm.population).clamp(-30, 15);
  report.surplusPercent = s;
  final old = realm.popularity;
  realm.popularity =
      math.min((old * (100 + s) / 82).round(), (old * 1.05).round());

  // §8.2 growth.
  final g = math.min(10, s.sign * (rng.nextInt(s.abs()) + 1));
  var totalDelta = 0;
  for (final town in realm.towns) {
    final delta = (town.population * g / 82).round();
    town.population += delta;
    totalDelta += delta;
    town.troopCapacity = math.max(0, town.troopCapacity + delta ~/ 4);
  }
  realm.population += totalDelta;
  realm.troopCapacity = realm.towns.fold(0, (sum, t) => sum + t.troopCapacity);
  report.populationDelta = totalDelta;
  if (totalDelta < 0) {
    report.famineLoss = math.min(-totalDelta ~/ 4, realm.armySize);
    removeArmyMen(realm, report.famineLoss);
  }

  runTownTransitions(state, realm, events);

  // §8.4 balance.
  final balanced = realm.grainHarvest <= 2 * realm.livestockHarvest &&
      realm.livestockHarvest <= 2 * realm.grainHarvest;
  realm.popularity =
      (realm.popularity + (balanced ? 1 : -1) * (rng.nextInt(3) + 1))
          .clamp(0, 100);

  consumeFood(realm);
  return report;
}
