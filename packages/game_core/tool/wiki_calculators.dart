/// The wiki calculators' logic, shared by the browser build
/// (`wiki_engine.dart`) and `test/wiki_calculators_test.dart`.
library;

import 'dart:math' as math;

import 'package:game_core/game_core.dart';

/// The game's LCG needs 64-bit integers, which JavaScript lacks, so the
/// calculators roll with dart:math instead. Fixed seed: the same input
/// always shows the same result.
class _SampleRng extends Rng {
  _SampleRng() : super(0);

  final _random = math.Random(1);

  @override
  int nextInt(int n) => n <= 0 ? 0 : _random.nextInt(n);

  @override
  double nextReal() => _random.nextDouble();
}

/// A fixed luck roll, to walk evenly through all possible battles.
class _FixedLuck extends Rng {
  _FixedLuck(this._luck) : super(0);

  final double _luck;

  @override
  double nextReal() => _luck;
}

const int _battles = 1000;
const int _turns = 1000;

Map<String, Object?> calculate(String kind, Map<String, dynamic> input) {
  int get(String key) => (input[key] as num).toInt();
  return switch (kind) {
    'combat' => _combat(get),
    'popularity' => _popularity(get),
    _ => throw ArgumentError('unknown calculator $kind'),
  };
}

GameState _emptyWorld(List<Realm> realms) => GameState(
      year: 1010,
      reformationYear: 1020,
      ottomanYear: 1040,
      map: WorldMap.water(width: 4, height: 4),
      realms: realms,
      dynasties: [
        for (final r in realms)
          Dynasty(
            index: r.slot,
            status: DynastyStatus.ai,
            religion: Religion.katholisch,
            memberIds: [],
          ),
      ],
      rngSeed: 0,
    );

Map<String, Object?> _combat(int Function(String) get) {
  var wins = 0, wiped = 0, held = 0;
  final attackerLosses = <int>[];
  final defenderLosses = <int>[];
  for (var i = 0; i < _battles; i++) {
    Troop unit(String side, int x) => Troop(
          name: side,
          men: get('${side}Men'),
          troopClass: get('${side}Class'),
          quality: get('${side}Quality'),
          garrisonCounted: false,
          x: x,
          y: 0,
        );
    final attacker = unit('attacker', 0);
    final defender = unit('defender', 1);
    final state = _emptyWorld([
      Realm(
          slot: 1,
          titleClass: 1,
          popularity: get('attackerPopularity'),
          troops: [attacker]),
      Realm(
          slot: 2,
          titleClass: 1,
          popularity: get('defenderPopularity'),
          troops: [defender]),
    ]);
    state.map.building[state.map.index(0, 0)] = get('attackerTile');
    state.map.building[state.map.index(1, 0)] = get('defenderTile');
    final result = resolveCombat(
            state, 1, attacker, 2, defender, _FixedLuck((i + 0.5) / _battles))
        .first
        .payload;
    if (result['attackerWon'] == true) wins++;
    if (result['defenderDestroyed'] == true) wiped++;
    if (result['attackerDestroyed'] == true) held++;
    attackerLosses.add(result['attackerLosses'] as int);
    defenderLosses.add(result['defenderLosses'] as int);
  }
  return {
    'attackerWinPercent': wins * 100 / _battles,
    'attackerDestroyedPercent': held * 100 / _battles,
    'defenderDestroyedPercent': wiped * 100 / _battles,
    'attackerLosses': _range(attackerLosses),
    'defenderLosses': _range(defenderLosses),
  };
}

Map<String, Object?> _popularity(int Function(String) get) {
  final popularity = <int>[];
  final harvest = <int>[];
  final surplus = <int>[];
  final rng = _SampleRng();
  for (var i = 0; i < _turns; i++) {
    final army = get('army');
    final realm = Realm(
      slot: 1,
      titleClass: 1,
      popularity: get('popularity'),
      troops: [
        if (army > 0)
          Troop(
            name: 'army',
            men: army,
            troopClass: TroopClass.infanterie,
            quality: TroopQuality.regular,
            garrisonCounted: true,
            x: 0,
            y: 0,
          ),
      ],
    )
      ..population = get('population')
      ..grainHarvest = get('grain')
      ..livestockHarvest = get('livestock')
      ..recentWars = get('recentWars')
      ..taxRate = get('taxRate');
    realm.tileCount[Building.kornfeld] = get('grainFields');
    realm.tileCount[Building.weide] = get('pastures');
    final state = _emptyWorld([realm]);
    final food = runFoodAndPopulation(state, realm, rng, []);
    runEconomy(state, realm, rng, food: food);
    popularity.add(realm.popularity);
    harvest.add(food.grainYield + food.livestockYield);
    surplus.add(food.surplusPercent);
  }
  return {
    'popularity': _range(popularity),
    'harvest': _range(harvest),
    'surplus': _range(surplus),
  };
}

Map<String, int> _range(List<int> values) => {
      'min': values.reduce(math.min),
      'max': values.reduce(math.max),
      'average': (values.reduce((a, b) => a + b) / values.length).round(),
    };
