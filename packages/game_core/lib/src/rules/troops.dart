import 'dart:math' as math;

import '../classic/classic_rules.dart';
import '../rng/rng.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import '../state/ruleset.dart';
import '../state/troop.dart';

/// Per-man combat power (§10.1) for a class/quality pair: `(3 × class +
/// quality) / 10`. The ONE formula behind [powerPerMan]/[troopStrength]
/// and every client-side strength preview (recruit/retrain sheets).
double powerPerManOf(int troopClass, int quality) =>
    (3 * troopClass + quality) / 10;

/// Per-man combat power of an existing unit (§10.1).
double powerPerMan(Troop troop) =>
    powerPerManOf(troop.troopClass, troop.quality);

/// A unit's total combat strength.
double troopStrength(Troop troop) => troop.men * powerPerMan(troop);

/// Rounded strength of a hypothetical unit — the preview the recruit and
/// retrain sheets show before the unit exists.
int previewTroopStrength(int men, int troopClass, int quality) =>
    (men * powerPerManOf(troopClass, quality)).round();

/// The quality of [troop] once [men] join it: new recruits dilute a drilled
/// unit toward regular (1). Classic units and Söldner keep theirs.
int reinforcedQuality(Troop troop, int men,
    {Ruleset ruleset = Ruleset.modern}) {
  if (ruleset == Ruleset.classic ||
      !troop.garrisonCounted ||
      troop.quality <= TroopQuality.regular) {
    return troop.quality;
  }
  return ((troop.men * troop.quality + men * TroopQuality.regular) /
          (troop.men + men))
      .round()
      .clamp(TroopQuality.regular, troop.quality);
}

/// Price of one regular recruit (§10.1) — the base of the recruit,
/// reinforce, retrain and drill costs.
const int recruitCostPerMan = 5;

/// Price of one Söldner (§10.3): hired abroad at 10× the levy price,
/// exempt from quarters and the levy limit.
const int soeldnerCostPerMan = 50;

/// Cost of raising [men] fresh regulars of [troopClass] (§10.1).
int recruitCost(int men, int troopClass) =>
    recruitCostPerMan * men + classSurcharge(troopClass);

/// Cost of hiring [men] Söldner (§10.3).
int soeldnerCost(int men) => soeldnerCostPerMan * men;

/// Cost of reinforcing [troop] with [men]: levy price for regulars,
/// Söldner price for a mercenary unit (identified by NOT being
/// garrison-counted — never by quality, which a drilled regular shares).
int reinforceCost(Troop troop, int men) =>
    troop.garrisonCounted ? recruitCostPerMan * men : soeldnerCostPerMan * men;

/// Cost of one drill step for [troop] (§10.2 `[DESIGNED]`): scales with
/// the current level — `5 × men × quality`.
int drillCost(Troop troop, {Ruleset ruleset = Ruleset.modern}) =>
    ruleset == Ruleset.classic
        ? classicDrillCostPerMan * troop.men
        : recruitCostPerMan * troop.men * troop.quality;

/// Cost of retraining [troop] to [troopClass]: 5 T/man plus the class
/// surcharge.
int retrainCost(Troop troop, int troopClass) =>
    recruitCostPerMan * troop.men + classSurcharge(troopClass);

/// Whether two units may be merged (§10.2 bookkeeping): class, quality AND
/// garrison accounting must match — quality alone cannot tell a twice-
/// drilled regular (quartered, wage via armySize) from a Söldner
/// (quality 3, unquartered, wage via soeldnerMen); absorbing one into the
/// other corrupts the garrison and wage bookkeeping for good. The ONE
/// predicate shared by the action gate and the client's merge picker.
bool canMergeTroops(Troop a, Troop b) =>
    a.troopClass == b.troopClass &&
    a.quality == b.quality &&
    a.garrisonCounted == b.garrisonCounted &&
    // The §18.4 Ottoman guard must keep its flag: absorbing it into (or
    // filling it with) a regular unit would let it slip past
    // [disbandJanissaries] on the next change of control.
    a.janissary == b.janissary;

/// `[DESIGNED 2026-07-14, user report]` Per-turn levy limit for REGULAR
/// recruits: at most 10% of the population (min. 100 men) can be levied
/// per year — men come from the people, not from thin air. The original
/// had no per-turn cap, so a gold-rich late-game realm (human or AI —
/// especially the schwer AI's planned recruiting) could raise thousands
/// of men in a single turn, which read as cheating and made war losses
/// meaningless. Söldner are exempt: hired abroad, at 10× the price.
int levyLimit(Realm realm) => math.max(100, realm.population ~/ 10);

/// Regulars this year's levy still allows — the ONE definition shared by
/// the action gate, the AI's pacing and the client's sliders/labels.
/// Classic only knows the free quarters.
int levyLeft(Realm realm, {Ruleset ruleset = Ruleset.modern}) => math.max(
    0,
    ruleset == Ruleset.classic
        ? realm.troopCapacity - realm.armySize
        : levyLimit(realm) - realm.recruitedThisTurn);

/// Regulars [realm] can still quarter in peace. The ONE definition for the
/// recruit gate, the AI and the client.
int freeQuarters(Realm realm) =>
    math.max(0, realm.troopCapacity - realm.quarteredMen);

/// Beds nobody sleeps in. Differs from [freeQuarters] while men raised in a
/// field camp ([mayMobilize]) hold none.
int freeBeds(Realm realm) => realm.towns
    .fold(0, (sum, t) => sum + math.max(0, t.troopCapacity - t.garrison));

/// Breaks up the field camp after a war: men raised without quarters
/// ([mayMobilize]) move into free ones, the rest go home. The least drilled
/// go first, the newest unit among equals. Gifted men
/// ([Troop.ownQuarters]) stay. Returns the men sent home.
int breakUpFieldCamp(Realm realm, Rng rng) {
  final garrison = realm.towns.fold(0, (sum, t) => sum + t.garrison);
  final camping = realm.quarteredMen - garrison;
  if (camping <= 0) return 0;
  final housed = math.min(camping, freeBeds(realm));
  if (housed > 0) quarterRecruits(realm, housed, rng);
  final sentHome = camping - housed;
  var left = sentHome;
  while (left > 0) {
    Troop? pick;
    for (final t in realm.troops) {
      if (t.quarteredMen <= 0) continue;
      if (pick == null || t.quality <= pick.quality) pick = t;
    }
    if (pick == null) break;
    left -= pick.removeQuarteredMen(left);
    if (pick.men == 0) realm.troops.remove(pick);
  }
  return sentHome - left;
}

/// One-time surcharge on creating a regular unit of this class (§10.1):
/// Kavallerie +500, Artillerie +1,000.
int classSurcharge(int troopClass) => switch (troopClass) {
      TroopClass.kavallerie => 500,
      TroopClass.artillerie => 1000,
      _ => 0,
    };

/// §10.2: quarter [men] recruits across the realm's towns proportionally
/// to free capacity (capacity − garrison), leftovers one by one to random
/// towns. Caller must have checked [freeQuarters].
void quarterRecruits(Realm realm, int men, Rng rng) {
  final free = [
    for (final town in realm.towns)
      math.max(0, town.troopCapacity - town.garrison),
  ];
  final totalFree = free.fold(0, (a, b) => a + b);
  if (totalFree <= 0 || men <= 0) return;

  var assigned = 0;
  for (var i = 0; i < realm.towns.length; i++) {
    final share = men * free[i] ~/ totalFree;
    realm.towns[i].garrison += share;
    assigned += share;
  }
  // Leftovers one-by-one to random towns with free capacity.
  var guard = 0;
  while (assigned < men && guard++ < 10000) {
    final i = rng.nextInt(realm.towns.length);
    final town = realm.towns[i];
    if (town.garrison < town.troopCapacity) {
      town.garrison++;
      assigned++;
    }
  }
}

/// Removes a disbanded/destroyed garrison-counted unit's men from the
/// town garrisons (§10.2 bookkeeping; `armySize` is derived from the
/// units themselves).
void releaseGarrison(Realm realm, int men) {
  var left = men;
  for (final town in realm.towns) {
    if (left == 0) break;
    final cut = math.min(town.garrison, left);
    town.garrison -= cut;
    left -= cut;
  }
}

/// `[DESIGNED 2026-12-27, user request]` [men] leave as a gift and take their
/// quarters along: the towns lose the beds, not only the sleepers. Freed beds
/// would let two allies pass troops back and forth to outgrow their quarters.
/// After a famine a town may hold more men than beds until the year ends
/// (`normalizeTowns`), so the beds are capped on their own.
void giveAwayQuarters(Realm realm, int men) {
  var left = men;
  for (final town in realm.towns) {
    final cut = math.min(town.garrison, left);
    final beds = math.min(town.troopCapacity, cut);
    town.garrison -= cut;
    town.troopCapacity -= beds;
    realm.troopCapacity -= beds;
    left -= cut;
  }
}

/// Undoes [giveAwayQuarters] for a gift that comes back. A town holds no more
/// quarters than people. Returns the men that found no room.
int takeBackQuarters(Realm realm, int men) {
  var left = men;
  for (final town in realm.towns) {
    final add =
        math.min(math.max(0, town.population - town.troopCapacity), left);
    town.garrison += add;
    town.troopCapacity += add;
    realm.troopCapacity += add;
    left -= add;
  }
  return left;
}

/// §18.4 rework (deviation 2026-07-28): the Janissaries serve the house
/// the Ottoman arrival installed — they never follow a new master. Call
/// whenever [slot] passes to another house (cross-dynasty inheritance,
/// realm merge/transfer, replacement dynasty): every `janissary`-flagged
/// unit disbands with full garrison/marker bookkeeping and a public
/// event, so a player can never "suddenly own" the elite guard (user
/// report 2026-07-28).
void disbandJanissaries(GameState state, int slot, List<GameEvent> events) {
  final realm = state.realm(slot);
  var men = 0;
  var quartered = 0;
  realm.troops.removeWhere((t) {
    if (!t.janissary) return false;
    men += t.men;
    quartered += t.quarteredMen;
    return true;
  });
  if (men == 0) return;
  releaseGarrison(realm, quartered);
  state.rebuildTroopMarkers();
  events.add(GameEvent(
    year: state.year,
    slot: slot,
    type: 'janissariesDisbanded',
    visibility: EventVisibility.public,
    payload: {'men': men},
  ));
}
