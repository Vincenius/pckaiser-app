/// Numbers and pure formulas of the classic ruleset (ORIGINAL_GAME.md).
///
/// FROZEN: balance changes belong to the modern rules. These values are
/// deliberately separate from the modern constants, even where they are
/// equal today, so that retuning the modern rules never reaches a classic
/// game. `test/classic_ruleset_test.dart` pins them.
library;

import 'dart:math' as math;

import '../rng/rng.dart';
import '../rules/titles.dart' show christianEquivalentClass;
import '../state/constants.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import '../state/troop.dart';

/// §4/§8.4: popularity lost by a religion change, clamped at 0.
const int classicReligionChangePopularityCost = 70;

/// §7.2: the tribute is this fraction (1/10) of the treasury.
const int classicTributeDivisor = 10;

/// §10.2: one drill step costs this much per man, whatever the level.
const int classicDrillCostPerMan = 5;

/// §11.2: war score from which an AI defender takes the war as decided.
const int classicWarDecidedScore = 1000;

/// §11.2: bonus for a unit on the enemy capital.
const int classicWarScoreCapitalBonus = 3000;

/// §11.2: a claim of at least this share of the loser's territory value
/// converts every occupied tile at once.
const double classicDecisiveShare = 0.4;

/// §18.2: living persons above which a plague may / must break out.
const int classicDiseaseLow = 150;
const int classicDiseaseHigh = 250;

/// §18.4: men of "Die Janitscharen".
const int classicJanissaries = 1000;

/// §19.1: a realm ending its turn below this popularity collapses to the
/// rival branch (if the house has more than three members).
const int classicUprisingPopularity = 20;

/// §19.2: debt limit per (Christian-equivalent) title class 1–8.
const List<int> classicBankruptcyThresholds = [
  10000,
  15000,
  20000,
  30000,
  40000,
  50000,
  75000,
  100000,
];

/// §19.2: the debt [realm] may carry before the creditors foreclose.
int classicBankruptcyLimit(Realm realm) {
  final classIndex = christianEquivalentClass(realm.titleClass) - 1;
  return classicBankruptcyThresholds[classIndex.clamp(0, 7)];
}

/// §14.1: a proposal (and in classic a commoner) is accepted 1 in N.
const int classicMarriageAcceptOneIn = 4;

/// §8.3: a new Dorf starts with this + `rng.nextInt(roll)` inhabitants.
const int classicVillageFoundingPopulation = 75;
const int classicVillageFoundingPopulationRoll = 50;

/// §8.3: population for Marktrecht / Stadtrecht.
const int classicMarktPopulation = 500;
const int classicStadtPopulation = 1000;

/// §20.8: second gate (1 in N) of an AI war declaration.
const int classicAiWarGate = 7;

/// §20.9: years in which the AI builds up for the first wars.
const Set<int> classicAiBuildUpYears = {1006, 1009};

/// §11.3: tile defense (0–4) of the tile [troop] stands on.
int classicTileDefense(GameState state, Troop troop) {
  final onBerg = state.map.terrainAt(troop.x, troop.y) == Terrain.berg;
  final building = switch (state.map.buildingAt(troop.x, troop.y)) {
    Building.dorf || Building.palast || Building.hafen => 1,
    Building.markt || Building.stadt => 2,
    Building.burg => 3,
    _ => 0,
  };
  return (onBerg ? 1 : 0) + building;
}

/// §11.3 casualties of one encounter. The formula really does scale a
/// side's losses with its OWN power and its OWN tile defense; on open
/// ground (defense 0) nobody dies.
(int, int) classicCombatLosses(GameState state, Troop a, Troop b, Rng rng) {
  final r = rng.nextReal() / 2 * 0.2;
  int losses(Troop t) {
    final power = t.men * (3 * t.troopClass + t.quality) ~/ 10;
    return math.min(
        t.men, (power * classicTileDefense(state, t) * 0.2 * r).round());
  }

  var lossesA = losses(a);
  var lossesB = losses(b);
  if (lossesA == a.men && lossesB == b.men) {
    if (rng.nextInt(2) == 0) {
      lossesA = a.men - 1;
    } else {
      lossesB = b.men - 1;
    }
  }
  return (lossesA, lossesB);
}

/// §11.2 war score: Σ average strength × own strength × value of the
/// occupied enemy tile, per unit.
int classicWarScore(GameState state, int slot, int enemySlot) {
  final troops = state.realm(slot).troops;
  if (troops.isEmpty) return 0;
  double strength(Troop t) => t.men * (3 * t.troopClass + t.quality) / 10;
  final average =
      troops.fold(0.0, (sum, t) => sum + strength(t)) / troops.length;
  final enemy = state.realm(enemySlot);
  var score = 0.0;
  for (final t in troops) {
    if (state.map.ownerAt(t.x, t.y) != enemySlot) continue;
    score +=
        average * strength(t) * Building.value[state.map.buildingAt(t.x, t.y)];
    if (t.x == enemy.capitalX && t.y == enemy.capitalY) {
      score += classicWarScoreCapitalBonus;
    }
  }
  return score.round();
}

/// §13.2 / §13.3: success of a spy mission on the troops or an
/// assassination with [survivors] uncaught agents.
bool classicMissionSucceeds(int survivors, Rng rng) =>
    rng.nextInt(50 - survivors) < 15;
