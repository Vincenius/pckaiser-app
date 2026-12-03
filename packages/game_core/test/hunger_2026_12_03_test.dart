import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Modern hunger rules (2026-12-03): smaller harvest, the hungry pay no
/// taxes, long hunger costs popularity.
void main() {
  GameState game({Ruleset ruleset = Ruleset.modern}) => newGame(GameSetup(
        humans: const [],
        reformationYear: 1100,
        ottomanYear: 1150,
        seed: 7,
        ruleset: ruleset,
      ));

  Realm starving(GameState state, {int population = 1000, int fields = 5}) {
    final realm = state.realm(1);
    realm.towns.first.population = population;
    realm.population = population;
    realm.tileCount[Building.kornfeld] = fields;
    realm.tileCount[Building.weide] = 0;
    realm.grainHarvest = 0;
    realm.livestockHarvest = 0;
    return realm;
  }

  test('a field tops out at 1.75 times its roll', () {
    final state = game();
    final realm = starving(state);
    final report = runFoodAndPopulation(state, realm, Rng(1), []);
    expect(report.grainYield, inInclusiveRange(5 * 35, (5 * 34 * 1.75).round()));
  });

  test('only the fed pay taxes', () {
    for (var seed = 1; seed < 20; seed++) {
      final state = game();
      final realm = starving(state);
      final food = FoodReport()
        ..foodStock = 800
        ..foodNeed = 1000;
      final full = runEconomy(state, starving(game()), Rng(seed)).tax;
      final report = runEconomy(state, realm, Rng(seed), food: food);
      expect(report.tax, full * 800 ~/ 1000);
      expect(report.hungerTaxLoss, full - report.tax);
    }
  });

  test('classic ignores hunger when collecting taxes', () {
    final state = game(ruleset: Ruleset.classic);
    final realm = starving(state);
    final food = FoodReport()
      ..foodStock = 100
      ..foodNeed = 1000;
    expect(runEconomy(state, realm, Rng(1), food: food).hungerTaxLoss, 0);
  });

  test('the second and later hungry years cost extra, a fed year resets', () {
    final state = game();
    final realm = starving(state);
    final changes = <int>[];
    for (var year = 0; year < 3; year++) {
      starving(state).popularity = 100;
      changes.add(
          runFoodAndPopulation(state, realm, Rng(1), []).foodPopularity);
    }
    expect(changes, [-8, -11, -14]);
    expect(realm.hungerYears, 3);
    realm.grainHarvest = 5000;
    runFoodAndPopulation(state, realm, Rng(1), []);
    expect(realm.hungerYears, 0);
  });

  test('hunger years survive a save', () {
    final state = game();
    state.realm(1).hungerYears = 2;
    expect(GameState.fromJson(state.toJson()).realm(1).hungerYears, 2);
    expect(state.copy().realm(1).hungerYears, 2);
    expect(visibleStateFor(state, 2).realm(1).hungerYears, 0);
  });

  test('missing fields: enough, too few, too many soldiers', () {
    final state = game();
    final realm = starving(state, population: 460, fields: 10);
    expect(missingFields(state, realm), 0);
    starving(state, population: 600, fields: 10);
    expect(missingFields(state, realm), 3);
    realm.troops.add(Troop(
        name: 'T',
        men: 400,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY));
    expect(missingFields(state, realm), isNull);
  });
}
