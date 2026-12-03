import 'package:test/test.dart';

import '../tool/wiki_calculators.dart';

/// The worked examples on the wiki pages, recalculated with the engine.
void main() {
  Map<String, int> range(Object? value) => value! as Map<String, int>;

  test('combat: 200 infantry against 100 cavalry on a castle', () {
    final result = calculate('combat', {
      'attackerMen': 200, 'attackerClass': 0, 'attackerQuality': 1, //
      'attackerPopularity': 50, 'attackerTile': 0,
      'defenderMen': 100, 'defenderClass': 1, 'defenderQuality': 1,
      'defenderPopularity': 50, 'defenderTile': 6,
    });
    expect(result['attackerWinPercent'], 0);
    expect(range(result['attackerLosses'])['average'], closeTo(126, 2));
    expect(range(result['defenderLosses'])['average'], closeTo(37, 2));
  });

  test('popularity: balanced food, 6 % surplus, 120 % taxes', () {
    final result = calculate('popularity', {
      'popularity': 60, 'population': 1000, 'army': 0, 'taxRate': 120, //
      'recentWars': 0, 'grainFields': 0, 'pastures': 0,
      'grain': 530, 'livestock': 530,
    });
    expect(range(result['popularity'])['min'], 62);
    expect(range(result['popularity'])['max'], 64);
    expect(range(result['surplus'])['max'], 6);
  });

  test('harvest: 600 inhabitants, 100 soldiers, 20 + 10 fields', () {
    final result = calculate('popularity', {
      'popularity': 50, 'population': 600, 'army': 100, 'taxRate': 100, //
      'recentWars': 0, 'grainFields': 20, 'pastures': 10,
      'grain': 0, 'livestock': 0,
    });
    expect(range(result['harvest'])['min'], 667 + 333);
    expect(range(result['harvest'])['max'], 1133 + 483);
  });
}
