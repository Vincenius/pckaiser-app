import 'dart:math' as math;

import '../classic/classic_ai.dart';
import '../classic/classic_rules.dart';
import '../actions/apply_action.dart';
import '../actions/apply_military.dart'
    show declareWarBlocker, marchWarUnit, warDeclarationBlocker;
import '../actions/player_action.dart';
import '../data/tables.dart';
import '../rng/rng.dart';
import '../rules/costs.dart';
import '../rules/espionage.dart';
import '../rules/events.dart' show ensureRealmSeat;
import '../rules/favourites.dart';
import '../rules/landfrieden.dart';
import '../rules/movement.dart' show warField;
import '../rules/realm_merge.dart';
import '../rules/deposition.dart';
import '../rules/offices.dart' show drawAiGifts;
import '../rules/troops.dart'
    show
        powerPerManOf,
        soeldnerCost,
        classSurcharge,
        drillCost,
        freeQuarters,
        levyLeft,
        recruitCostPerMan,
        troopStrength;
import '../rules/victory.dart';
import '../rules/war.dart';
import 'ai_tuning.dart';
import 'place_names.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/ai_difficulty.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import '../state/troop.dart';
import '../state/war.dart';
import '../turn/turn_pipeline.dart';

/// AI action phase for [slot] (ORIGINAL_GAME.md §20): "Die `<name>` zieht."
/// Uses the same action primitives as humans via [applyActionInPlace].
/// Pure: returns a new state plus the emitted events.
///
/// Defensive guard: the AI script must never act for a human-controlled
/// dynasty — a caller bug here would silently play the player's realm.
TurnResult runAiTurn(GameState state, int slot, Rng rng) {
  if (state.dynasty(slot).status == DynastyStatus.human) {
    return TurnResult(state, const []);
  }
  final next = state.copy();
  final events = <GameEvent>[];
  _runAiTurnInPlace(next, slot, rng, events);
  next.rngSeed = rng.seed;
  next.events.addAll(events);
  return TurnResult(next, events);
}

void _act(
    GameState state, PlayerAction action, Rng rng, List<GameEvent> events) {
  events.addAll(applyActionInPlace(state, action, rng));
}

void _runAiTurnInPlace(
    GameState state, int slot, Rng rng, List<GameEvent> events) {
  final realm = state.realm(slot);
  if (realm.isVacant) return;

  // `[FIX 2026-12-23]` A save from before the seat repairs can hold a seat on
  // foreign land. The world phase would mend it, but the home guard march
  // threw first, so the game never got that far (match stuck on the server).
  ensureRealmSeat(state, slot, rng, events);

  // `[FIX 2026-08-13]` The tax rate (§7.1 tuning) is a PLAYER policy — the
  // AI script never touches it, so a slot that reaches AI hands carrying a
  // human's setting would keep it forever: a realm inherited (or handed
  // over, or lost to strife) at 200 % bleeds popularity every year with
  // nobody able to lower it again, one at 0 % collects no taxes at all.
  // An AI-run realm therefore always plays the original formula.
  realm.taxRate = taxRateDefault;

  // How strongly this AI plays — per-game setup choice, see ai_tuning.dart.
  // Mittel is the faithful pre-difficulty script.
  final tuning = aiTuningFor(state.aiDifficulty);

  // §20.3 Collect the crown pot when this realm's ruler holds the office —
  // a deliberate action since 0.1.13 ("Staatskasse plündern"), no longer
  // part of the upkeep, so the AI presses the button itself.
  final holdsKaiser = state.kaiserId != null && realm.rulerId == state.kaiserId;
  final holdsSultan = state.sultanId != null && realm.rulerId == state.sultanId;
  // Classic pays the pot out at the start of the turn.
  if (!state.isClassic &&
      ((holdsKaiser && state.kaiserPot > 0) ||
          (holdsSultan && state.sultanPot > 0))) {
    _act(state, CollectTribute(slot: slot), rng, events);
  }
  if (!state.isClassic && holdsKaiser) {
    if (aiFavourites(state, rng) case final shares?) {
      _act(state, SetFavourites(slot: slot, shares: shares), rng, events);
    }
  }

  if (!state.isClassic &&
      holdsKaiser &&
      aiProclaimsLandfrieden(state, realm, rng)) {
    _act(state, ProclaimLandfrieden(slot: slot), rng, events);
  }

  if (!state.isClassic) _dismissCampaignUnits(state, realm, rng, events);

  // §20.2 Sell harvests once the price clears the tuning threshold
  // (mittel: the upper ~40% of each range); never stockpiles.
  if (state.grainPrice > tuning.grainSellMin && realm.grainHarvest > 0) {
    _act(
        state,
        SellGood(
            slot: slot, good: MarketGood.grain, amount: realm.grainHarvest),
        rng,
        events);
  }
  if (state.cattlePrice > tuning.cattleSellMin && realm.livestockHarvest > 0) {
    _act(
        state,
        SellGood(
            slot: slot,
            good: MarketGood.cattle,
            amount: realm.livestockHarvest),
        rng,
        events);
  }

  // Schwer budgets the daggers BEFORE the builders: after the turn's
  // spending (build loop, planned levies, drill, ships) the §13.3 reserve
  // gate would almost never hold for an AI that plans its economy
  // aggressively. Mittel keeps the original late check below.
  if (tuning.assassinateEarly) {
    _maybeAssassinate(state, realm, rng, events, tuning);
  }

  // §20.4 Build loop. The picker only returns actions the engine accepts
  // (same predicates, no shadow rules) — a rejection here is a genuine
  // engine/AI bug and must surface, not be swallowed.
  var warFlag = false;
  while (realm.movementPoints > 0) {
    final action = state.isClassic
        ? pickClassicBuildAction(state, realm, rng, tuning)
        : _pickBuildAction(state, realm, rng, tuning);
    if (action == null) {
      warFlag = state.isClassic || _isBoxedIn(state, realm); // §20.4 — no room, not no money
      break;
    }
    _act(state, action, rng, events);
  }

  // An unpopular Kaiser is challenged by the computer's electors.
  if (!state.isClassic &&
      depositionBlocker(state, slot) == null &&
      kaiserIsUnpopular(state) &&
      // A favourite would vote away its own income.
      !decidedShares(state).containsKey(slot) &&
      rng.nextInt(depositionAiOneIn) == 0) {
    final targets = depositionGiftTargets(
        state.kaiserId!, realm.rulerId, state.kurfuerstenIds);
    _act(
        state,
        DemandDeposition(slot: slot, gifts: [
          for (final (id, amount)
              in drawAiGifts(realm.treasury ~/ 2, targets, rng))
            (electorId: id, amount: amount),
        ]),
        rng,
        events);
  }

  // §20.5 Reinforce, drill (schwer only), guards, ships.
  _reinforce(state, realm, rng, events, tuning);
  if (state.isClassic && classicAiBuildUpYears.contains(state.year)) {
    _reinforce(state, realm, rng, events, tuning);
  }
  _drillTroops(state, realm, rng, events, tuning);
  _adjustGuardsTowardTarget(state, realm, rng, events);
  _investInShips(state, realm, rng, events);

  // `[DESIGNED]` Peacetime manoeuvres: the original AI never moved its
  // units in peace, so armies sat frozen on their muster tile for
  // centuries. Now they drift between the frontier and the rear each turn,
  // so the map shows them maneuvering (relocation is free, §6.3).
  if (!state.isClassic) _repositionTroops(state, realm, rng, events);

  // (§20.6 marriage/heir upkeep runs in the shared dynasty phase.)

  // §20.7 Merge one randomly-chosen other slot ruled by the same ruler.
  final mergeable = mergeableSlots(state, slot);
  if (mergeable.isNotEmpty) {
    _act(
        state,
        MergeRealms(
            slot: slot, sourceSlot: mergeable[rng.nextInt(mergeable.length)]),
        rng,
        events);
  }

  // §13.3 `[DESIGNED]` cloak-and-dagger: a content, solvent AI occasionally
  // sends assassins at a bordering rival's ruler. The original AI never used
  // its spies offensively, so rulers were immune to the dagger unless a
  // human paid for it. (Schwer already ran this before the spending —
  // see assassinateEarly above.)
  if (!tuning.assassinateEarly) {
    _maybeAssassinate(state, realm, rng, events, tuning);
  }

  // An outlaw next door costs nothing to attack. Most computers keep a
  // single unit, too few to march out, so they hire for this campaign.
  if (!state.isClassic) {
    final outlaw = _outlawTarget(state, realm);
    if (outlaw != null && rng.nextInt(aiOutlawWarOneIn) == 0) {
      final men = _campaignMen(state, realm, outlaw);
      if (men > 0) {
        _act(state, HireSoeldner(slot: slot, men: men, name: _campaignUnit),
            rng, events);
      }
      _act(state, DeclareWar(slot: slot, targetSlot: outlaw), rng, events);
      fastForwardUnattendedWar(state, rng, events);
      return;
    }
  }

  // §20.8 War. Declaring war costs the aggressor popularity, so a
  // sensible AI ruler only wars while the people are content — without
  // this guard, war-hit realms drifted into §19.1 strife collapses
  // several times as often in the 200-year sim. `[DESIGNED]` The spontaneous
  // war chance was raised (~2–3×) so the map sees a bit more conflict
  // without the AI warring constantly.
  // The declaration penalty escalates with war weariness (−5 × (recentWars
  // + 1), floored below the strife line) — demand a matching mood cushion
  // so a serial-warring AI never talks itself into a §19.1 revolt.
  final warMoodOk =
      state.isClassic || realm.popularity >= 50 + 5 * realm.recentWars;
  // At least two units: the war movement reserves the unit nearest the
  // capital as a home guard that never marches out (2026-07-27 it holds
  // the seat even as the ONLY unit) — a lone-army declaration would start
  // a war the AI cannot prosecute: its single unit sits at home while the
  // defender farms plunder and occupation score unopposed.
  if (realm.troops.length >= (state.isClassic ? 1 : 2) &&
      (warFlag || tuning.warChance > 0 && rng.nextInt(tuning.warChance) == 0) &&
      rng.nextInt(state.isClassic ? classicAiWarGate : 3) == 0 &&
      warMoodOk &&
      warDeclarationBlocker(state, realm) == null) {
    // A boxed-in AI (warFlag) wars to break out even without a clear
    // strength edge — otherwise a schwer realm with only strong
    // neighbours would idle forever (§20.4's escape valve).
    final target = _pickWarTarget(state, slot, rng, tuning, desperate: warFlag);
    if (target != null) {
      _act(state, DeclareWar(slot: slot, targetSlot: target), rng, events);
      fastForwardUnattendedWar(state, rng, events);
    }
  }
}

/// §20.4 build-loop target selection: a RANDOM matching tile.
/// `[DEVIATION]` The original scanned the map row by row and took the
/// first hit, so AI realms always built and expanded toward the top-left
/// corner — visibly predictable. Picking uniformly among all candidates
/// keeps the same build priorities but spreads growth in every direction.
PlayerAction? _pickBuildAction(
    GameState state, Realm realm, Rng rng, AiTuning tuning) {
  final map = state.map;
  final slot = realm.slot;

  (int, int)? pickRandom(List<(int, int)> candidates) =>
      candidates.isEmpty ? null : candidates[rng.nextInt(candidates.length)];

  (int, int)? findOwned(bool Function(int x, int y, int building) test) {
    final candidates = <(int, int)>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.ownerAt(x, y) != slot) continue;
        if (test(x, y, map.buildingAt(x, y))) candidates.add((x, y));
      }
    }
    return pickRandom(candidates);
  }

  /// The field a land tile grows: Kornfeld on Ebene (100 T), Weide on Berg
  /// (150 T) — the same terrain split the setup cross and the food branch
  /// use.
  int fieldFor(int x, int y) =>
      map.terrainAt(x, y) == Terrain.berg ? Building.weide : Building.kornfeld;

  bool canAffordField(int x, int y) =>
      realm.treasury >= Building.cost[fieldFor(x, y)]!;

  Build fieldBuild((int, int) spot) => Build(
      slot: slot, x: spot.$1, y: spot.$2, building: fieldFor(spot.$1, spot.$2));

  /// A free land tile on the realm's border that it can afford to
  /// cultivate. `[FIX 2026-09-01, user report]` Expansion always goes
  /// through a BUILD, never through a bare `ClaimTile`: building on an
  /// unowned border tile claims it in the same Zug (`claimOnBuild`, the
  /// player's own rule), so an AI realm never ends up owning stretches of
  /// bare Ebene — and it pays one Zug for what used to cost two.
  (int, int)? findFreeLand({bool affordableField = false}) {
    final candidates = <(int, int)>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) {
          continue;
        }
        if (affordableField && !canAffordField(x, y)) continue;
        if (map.bordersSlot(x, y, slot)) candidates.add((x, y));
      }
    }
    return pickRandom(candidates);
  }

  /// An empty tile to put [building] on: an own bare tile first, otherwise
  /// a free border tile the build claims on the spot. The realm's own bare
  /// tiles are rare now that every claim is cultivated, so without the
  /// second half a settled AI could never found another Dorf or raise a
  /// Burg.
  (int, int)? findBuildSpot() =>
      findOwned((x, y, b) => b == Building.none) ?? findFreeLand();

  // Keep food up: tileCount[Kornfeld] × 9 ≳ population × foodFactor
  // (schwer keeps a buffer, leicht reacts only to acute shortage).
  if (realm.tileCount[Building.kornfeld] * 9 <
      realm.population * tuning.foodFactor) {
    final field =
        findOwned((x, y, b) => b == Building.none && canAffordField(x, y));
    if (field != null) return fieldBuild(field);
    final free = findFreeLand(affordableField: true);
    if (free != null) return fieldBuild(free);
  }

  // Before the Dorf: both need the same kind of tile, so a village always
  // took it and no AI ever raised a Burg or Palast (fixed 2026-12-03).
  // Burg / Palast at ≈ 1/burgChance per loop pass (mittel: the original
  // 1/20; schwer checks far more often, leicht barely ever).
  if (realm.treasury >= 5000 && rng.nextInt(tuning.burgChance) == 0) {
    final spot = findBuildSpot();
    if (spot != null) {
      return Build(slot: slot, x: spot.$1, y: spot.$2, building: Building.burg);
    }
  }
  if (realm.treasury >= 10000 && rng.nextInt(tuning.burgChance) == 0) {
    final spot = findBuildSpot();
    if (spot != null) {
      return Build(
          slot: slot, x: spot.$1, y: spot.$2, building: Building.palast);
    }
  }

  // Found a Dorf.
  if (realm.treasury >= 1000) {
    final spot = findBuildSpot();
    if (spot != null) {
      return Build(
          slot: slot,
          x: spot.$1,
          y: spot.$2,
          building: Building.dorf,
          townName: freePlaceName(state, rng.nextInt(placeNames.length)));
    }
  }

  // Hafen on a qualifying coastal water tile — the engine's hafenOnCoast
  // anchoring rule, via the same shared predicate ([bordersSlotLand]).
  if (realm.treasury >= 700) {
    final coast = <(int, int)>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (!map.isWaterAt(x, y) ||
            map.ownerAt(x, y) != World.niemand ||
            map.buildingAt(x, y) != Building.none) {
          continue;
        }
        if (map.bordersSlotLand(x, y, slot)) coast.add((x, y));
      }
    }
    final spot = pickRandom(coast);
    if (spot != null) {
      return Build(
          slot: slot, x: spot.$1, y: spot.$2, building: Building.hafen);
    }
  }

  // Otherwise cultivate: first any own tile still lying bare (inherited
  // land, a conquered field, an older save), then a free border tile —
  // both as a field build, so no owned tile is ever left unbuilt.
  final bare =
      findOwned((x, y, b) => b == Building.none && canAffordField(x, y));
  if (bare != null) return fieldBuild(bare);
  final free = findFreeLand(affordableField: true);
  if (free != null) return fieldBuild(free);
  return null; // nothing left to build → see [_isBoxedIn]
}

/// Whether [realm] has run out of ROOM (§20.4 "boxed in"), as opposed to
/// out of money: no free land on its border and no bare tile of its own.
/// A realm that merely cannot pay for a field this turn must not raise the
/// war flag — being broke is not a reason to invade.
bool _isBoxedIn(GameState state, Realm realm) {
  final map = state.map;
  for (var i = 0; i < map.terrain.length; i++) {
    final x = i % map.width;
    final y = i ~/ map.width;
    if (map.owner[i] == realm.slot) {
      if (map.building[i] == Building.none && Terrain.isLand(map.terrain[i])) {
        return false;
      }
      continue;
    }
    if (map.owner[i] != World.niemand || Terrain.isWater(map.terrain[i])) {
      continue;
    }
    if (map.bordersSlot(x, y, realm.slot)) return false;
  }
  return true;
}

/// Default names for AI units. The original named every AI unit
/// "Rekruten" (it has no troop-name table); a small period-flavor pool
/// keeps battle reports readable when several AI units fight.
const aiTroopNames = [
  'Heerbann',
  'Landwehr',
  'Reisige',
  'Stadtwache',
  'Aufgebot',
  'Bogenschützen',
  'Pikeniere',
  'Reiterei',
];

/// A troop name no unit of [realm] carries yet. Uniqueness matters: the
/// war snapshots pair units BY NAME (`matchedSnapshots`), so two units
/// sharing a name would swap positions after a war. Starts at the classic
/// `(slot + count) % n` pick (identical to the old behaviour while names
/// are free), then walks the pool, then numbers the fallback.
String _newTroopName(Realm realm) {
  final used = {for (final troop in realm.troops) troop.name};
  for (var i = 0; i < aiTroopNames.length; i++) {
    final name = aiTroopNames[
        (realm.slot + realm.troops.length + i) % aiTroopNames.length];
    if (!used.contains(name)) return name;
  }
  final base = aiTroopNames[realm.slot % aiTroopNames.length];
  var n = 2;
  while (used.contains('$base $n')) {
    n++;
  }
  return '$base $n';
}

/// §20.5: each unit gets `random(freeCapacity) + 1` recruits; a realm
/// without units raises one first [INTERPRETATION — the original AI must
/// create units to be able to declare war]. Leicht halves every levy
/// (reinforceDivisor); schwer skips the random levy entirely and recruits
/// planfully ([_reinforcePlanned]).
void _reinforce(GameState state, Realm realm, Rng rng, List<GameEvent> events,
    AiTuning tuning) {
  if (tuning.capacityTarget > 0) {
    _reinforcePlanned(state, realm, rng, events, tuning);
    return;
  }
  final free = freeQuarters(realm);
  if (realm.troops.isEmpty) {
    if (free > 0 && realm.treasury >= recruitCostPerMan * 10) {
      // Floored at 1 man: the first unit must always be raisable — with a
      // halving divisor and free capacity 1 the levy would otherwise be
      // deterministically 0 and the realm could never arm at all.
      final men = math.min(
          math.min(
              math.max(1, (rng.nextInt(free) + 1) ~/ tuning.reinforceDivisor),
              levyLeft(realm, ruleset: state.ruleset)),
          math.min(free, realm.treasury ~/ recruitCostPerMan));
      if (men > 0) {
        _act(
            state,
            RecruitTroops(
                slot: realm.slot,
                men: men,
                troopClass: TroopClass.infanterie,
                name: _newTroopName(realm)),
            rng,
            events);
      }
    }
    return;
  }
  for (var i = 0; i < realm.troops.length; i++) {
    final freeNow = freeQuarters(realm);
    if (freeNow <= 0) break;
    if (levyLeft(realm, ruleset: state.ruleset) <= 0) break;
    if (!realm.troops[i].garrisonCounted) continue;
    final wanted = (rng.nextInt(freeNow) + 1) ~/ tuning.reinforceDivisor;
    final men = math.min(math.min(wanted, levyLeft(realm, ruleset: state.ruleset)),
        math.min(freeNow, realm.treasury ~/ recruitCostPerMan));
    if (men <= 0) continue;
    _act(state, ReinforceTroop(slot: realm.slot, unitIndex: i, men: men), rng,
        events);
  }
}

/// `[DESIGNED]` Schwer recruiting: instead of the original's random levy
/// the AI fills its army toward `capacityTarget × troopCapacity`, spending
/// at most half the treasury per turn (the rest stays as a war chest). Up
/// to three regular units are founded, each capped near a third of the
/// target so the army really is SPLIT (one lump unit could never leave a
/// home guard behind, see [runAiWarMovement]) — Kavallerie once the
/// treasury clears [AiTuning.kavallerieTreasury] and the unit is worth the
/// surcharge — then existing units are reinforced, smallest first.
void _reinforcePlanned(GameState state, Realm realm, Rng rng,
    List<GameEvent> events, AiTuning tuning) {
  var budget = realm.treasury ~/ 2;
  // Clamped to the capacity so a tuning target > 1.0 can never oversize
  // the deficit past the free quarters.
  final target = math.min((realm.troopCapacity * tuning.capacityTarget).floor(),
      realm.troopCapacity);
  // Founding cap per new unit: ~a third of the target, at least 10 men.
  final unitCap = math.max(10, (target / 3).ceil());
  var guard = 0;
  while (guard++ < 10) {
    // This iteration's levy-capped step toward the target: the levy limit
    // paces the buildup, so even a rich schwer AI reaches its capacity
    // target over several years, not in one turn.
    final step = math.min(target - realm.quarteredMen, levyLeft(realm, ruleset: state.ruleset));
    if (step <= 0 || budget < recruitCostPerMan) return;
    final regulars = [
      for (var i = 0; i < realm.troops.length; i++)
        if (realm.troops[i].garrisonCounted) i,
    ];
    if (regulars.length < 3) {
      // Found a new unit. The Kavallerie surcharge only pays off for a
      // real unit — never buy it for a token squad.
      final kavSurcharge = classSurcharge(TroopClass.kavallerie);
      final kavMen = math.min(math.min(step, unitCap),
          (budget - kavSurcharge) ~/ recruitCostPerMan);
      final kav = tuning.kavallerieTreasury > 0 &&
          realm.treasury >= tuning.kavallerieTreasury &&
          kavMen >= 10;
      final surcharge = kav ? kavSurcharge : 0;
      final men = kav
          ? kavMen
          : math.min(math.min(step, unitCap), budget ~/ recruitCostPerMan);
      if (men <= 0) return;
      _act(
          state,
          RecruitTroops(
              slot: realm.slot,
              men: men,
              troopClass: kav ? TroopClass.kavallerie : TroopClass.infanterie,
              name: _newTroopName(realm)),
          rng,
          events);
      budget -= surcharge + recruitCostPerMan * men;
    } else {
      // Reinforce the smallest regular unit toward the target.
      var index = regulars.first;
      for (final i in regulars) {
        if (realm.troops[i].men < realm.troops[index].men) index = i;
      }
      final men = math.min(step, budget ~/ recruitCostPerMan);
      if (men <= 0) return;
      _act(state, ReinforceTroop(slot: realm.slot, unitIndex: index, men: men),
          rng, events);
      budget -= recruitCostPerMan * men;
    }
  }
}

/// `[DESIGNED]` Schwer drills its regulars toward
/// [AiTuning.drillMaxQuality] (the original AI never drilled), spending at
/// most a quarter of the treasury per turn — cheapest drill first, so
/// quality rises evenly across the army. Runs AFTER reinforcing: new
/// recruits dilute quality, so the drill works on the final roster.
void _drillTroops(GameState state, Realm realm, Rng rng, List<GameEvent> events,
    AiTuning tuning) {
  if (tuning.drillMaxQuality <= TroopQuality.regular) return;
  var budget = realm.treasury ~/ 4;
  var guard = 0;
  while (guard++ < 30) {
    var index = -1;
    var bestCost = 1 << 30;
    for (var i = 0; i < realm.troops.length; i++) {
      final troop = realm.troops[i];
      if (!troop.garrisonCounted) continue;
      if (troop.quality >= tuning.drillMaxQuality ||
          troop.quality >= Troop.drillCap) {
        continue;
      }
      final cost = drillCost(troop, ruleset: state.ruleset);
      if (cost < bestCost) {
        bestCost = cost;
        index = i;
      }
    }
    // budget ≤ treasury holds throughout: both start with budget =
    // treasury/4 and each drill decrements both by the same cost.
    if (index < 0 || bestCost > budget) return;
    _act(state, DrillTroop(slot: realm.slot, unitIndex: index), rng, events);
    budget -= bestCost;
  }
}

/// §20.5: keep the guard level near `random(treasury / 200)`.
void _adjustGuardsTowardTarget(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  if (realm.treasury < 200) return;
  final target = math.min(guardCap, rng.nextInt(realm.treasury ~/ 200 + (state.isClassic ? 0 : 1)));
  var delta = target - realm.guardLevel;
  if (delta > 0) {
    delta = math.min(delta, realm.treasury ~/ guardCost);
  }
  if (delta == 0) return;
  _act(state, AdjustGuards(slot: realm.slot, delta: delta), rng, events);
}

/// §20.5: buy ships up to the §9.2 investment cap.
void _investInShips(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  if (realm.investedThisTurn) return;
  final purse = state.isClassic ? realm.treasury : realm.treasury ~/ 2;
  final amount = math.min(shipInvestmentCap(realm), purse);
  if (amount <= 0) return;
  _act(state, InvestShips(slot: realm.slot, amount: amount), rng, events);
}

/// The same cushion as `warMoodOk`, for the price of this very target. A
/// computer Kaiser never breaks his own Landfrieden.
bool _acceptsWarPrice(GameState state, Realm realm, int target) =>
    state.isClassic ||
    realm.popularity - warPrice(state, realm, target).popularity >= 45 &&
        !(realm.rulerId == state.kaiserId &&
            breaksLandfrieden(state, realm.slot, target));

/// Name of the Söldner a computer hires against an outlaw. It dismisses
/// them once no neighbour is outlawed any more.
const _campaignUnit = 'Reichsheer';

/// How many Söldner [realm] needs on top of its army to march against
/// [outlaw] with an edge: 0 when it is strong enough and can leave a unit at
/// home.
int _campaignMen(GameState state, Realm realm, int outlaw) {
  final missing = aiOutlawWarAdvantage * _armyStrength(state.realm(outlaw)) -
      _armyStrength(realm);
  final men = missing <= 0
      ? 0
      : (missing / powerPerManOf(TroopClass.infanterie, TroopQuality.soeldner))
          .ceil();
  return realm.troops.length < 2 ? math.max(men, 10) : men;
}

/// The weakest outlawed neighbour the realm of a computer can afford to
/// attack, or null. Each one is attacked once a year at most.
int? _outlawTarget(GameState state, Realm realm) {
  if ((currentLandfrieden(state)?.outlaws ?? const {}).isEmpty ||
      realm.troops.isEmpty) {
    return null;
  }
  int? best;
  for (final other in state.map.realmNeighbors(realm.slot)) {
    if (outlawedUntil(state, other) == null ||
        state.realm(other).lastDefendedYear >= state.year ||
        declareWarBlocker(state, realm, other) != null ||
        !_acceptsWarPrice(state, realm, other) ||
        soeldnerCost(_campaignMen(state, realm, other)) > realm.treasury ~/ 2) {
      continue;
    }
    if (best == null ||
        _armyStrength(state.realm(other)) < _armyStrength(state.realm(best))) {
      best = other;
    }
  }
  return best;
}

/// Sends the [_campaignUnit] home when no neighbour is outlawed any more.
void _dismissCampaignUnits(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  if (state.activeWar?.isParticipant(realm.slot) ?? false) return;
  bool hired(Troop t) => !t.garrisonCounted && t.name == _campaignUnit;
  if (!realm.troops.any(hired) ||
      state.map
          .realmNeighbors(realm.slot)
          .any((s) => outlawedUntil(state, s) != null)) {
    return;
  }
  for (var i = realm.troops.length - 1; i >= 0; i--) {
    if (!hired(realm.troops[i])) continue;
    _act(state, DisbandTroop(slot: realm.slot, unitIndex: i), rng, events);
  }
}

/// §20.8: a random adjacent realm of a different religion, falling back
/// to any adjacent realm. Adjacency = any tile of A orthogonally touching
/// a tile of B. With [AiTuning.warStrengthAdvantage] > 0 (schwer) the pick
/// is the WEAKEST adjacent realm instead — and only when the own army
/// holds that strength edge over it, so a schwer AI never CHOOSES a war it
/// is likely to lose; [desperate] (boxed in, §20.4) drops the edge
/// requirement but keeps the weakest-target pick. Realms that were ATTACKED
/// this year or last year are skipped (recovery grace, see below) unless
/// nothing else is reachable and the AI is [desperate].
int? _pickWarTarget(GameState state, int slot, Rng rng, AiTuning tuning,
    {bool desperate = false}) {
  final realm = state.realm(slot);
  // Only targets the engine's DeclareWar validation would accept — the
  // adjacency, vacancy and §19 ruler-aliasing rules live in ONE place
  // (declareWarBlocker), so a pick can never be rejected on apply.
  final adjacent = [
    for (final other in state.map.realmNeighbors(slot))
      if (declareWarBlocker(state, realm, other) == null &&
          _acceptsWarPrice(state, realm, other))
        other,
  ];
  // `[DESIGNED 2026-08-08, user feedback]` Recovery grace: leave a realm
  // that was ATTACKED this year or last year alone. The truce only binds
  // the last ATTACKER — but the AI hunts the weakest neighbour, and a realm just
  // beaten down by one neighbour is the weakest for all the others too, so
  // without this the same victim was attacked year after year by a fresh
  // aggressor and never got a turn to act. Keyed on `lastDefendedYear`,
  // not `lastWarYear`: a realm that STARTED its recent war chose it and
  // earns no shield (else a cheap declaration every other year bought
  // permanent immunity from AI attack). A boxed-in AI (`desperate`,
  // §20.4's escape valve) still takes what it can get.
  final rested = [
    for (final other in adjacent)
      if (state.isClassic ||
          state.realm(other).lastDefendedYear < state.year - 1)
        other,
  ];
  final targets =
      rested.isNotEmpty ? rested : (desperate ? adjacent : const <int>[]);
  if (targets.isEmpty) return null;
  if (tuning.warStrengthAdvantage > 0) {
    final own = _armyStrength(state.realm(slot));
    int? weakest;
    var weakestStrength = double.infinity;
    for (final s in targets) {
      final strength = _armyStrength(state.realm(s));
      if (strength < weakestStrength) {
        weakestStrength = strength;
        weakest = s;
      }
    }
    if (weakest == null) return null;
    if (!desperate && own < tuning.warStrengthAdvantage * weakestStrength) {
      return null; // no beatable neighbour — keep the peace
    }
    return weakest;
  }
  final religion = state.dynasty(slot).religion;
  final infidels = [
    for (final s in targets)
      if (state.dynasty(s).religion != religion) s,
  ];
  final pool = infidels.isNotEmpty ? infidels : targets;
  return pool[rng.nextInt(pool.length)];
}

/// `[DESIGNED]` Peacetime troop manoeuvres. Relocation is free (§6.3), so
/// each turn most units redeploy to a random own destination — a frontier
/// tile (own land touching another realm or unclaimed land) or a rear base
/// (a town / the capital). Over several turns armies visibly shift around
/// the realm instead of standing frozen on their muster tile, and they tend
/// to mass near the borders where they may soon be needed. ~1/3 of the
/// units hold position each turn so a realm is never left wholly undefended.
void _repositionTroops(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  if (realm.troops.isEmpty) return;
  final map = state.map;
  final slot = realm.slot;

  final frontier = <(int, int)>[];
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      // Own LAND only: an own Hafen is a water tile, and a unit parked on
      // it would stand at sea in peacetime.
      if (map.ownerAt(x, y) != slot || !map.isLandAt(x, y)) continue;
      for (final (nx, ny) in map.neighborsOf(x, y)) {
        if (map.isWaterAt(nx, ny)) continue;
        if (map.ownerAt(nx, ny) != slot) {
          frontier.add((x, y));
          break;
        }
      }
    }
  }

  final rear = <(int, int)>[
    for (final town in realm.towns) (town.x, town.y),
    (realm.capitalX, realm.capitalY),
  ];
  // Weight toward the frontier when one exists, but keep some rear options
  // so units don't all crowd a single edge.
  final destinations = <(int, int)>[...frontier, ...frontier, ...rear];
  if (destinations.isEmpty) return;

  // `[DESIGNED]` Always leave a home guard on the capital — never strip
  // the base of its last defender (mirrors the war-time home guard). The
  // reserved unit is picked UP FRONT and simply never marched out, instead
  // of moving it away and marching it back afterwards.
  final homeGuard =
      realm.troops.any((t) => t.x == realm.capitalX && t.y == realm.capitalY)
          ? null
          : _pickHomeGuard(state, realm);
  if (homeGuard != null) {
    _act(
        state,
        MoveTroop(
            slot: slot,
            unitIndex: realm.troops.indexOf(homeGuard),
            x: realm.capitalX,
            y: realm.capitalY),
        rng,
        events);
  }

  for (var i = 0; i < realm.troops.length; i++) {
    final troop = realm.troops[i];
    if (identical(troop, homeGuard)) continue; // holds the base
    if (rng.nextInt(3) == 0) continue; // hold position
    final (dx, dy) = destinations[rng.nextInt(destinations.length)];
    if (troop.x == dx && troop.y == dy) continue;
    _act(state, MoveTroop(slot: slot, unitIndex: i, x: dx, y: dy), rng, events);
  }
}

/// Total army strength of a realm — the yardstick for smart war and
/// assassination target picks.
double _armyStrength(Realm realm) =>
    realm.troops.fold(0.0, (a, t) => a + troopStrength(t));

/// How many tiles farther from the seat another unit may stand and still be
/// preferred over Kavallerie as home guard (about one round's march).
const int _cavalryGuardPenalty = 5;

/// The home guard: the unit nearest the realm's capital (Manhattan
/// distance), or null when the realm has no troops. Modern passes over
/// Kavallerie for another unit nearby, because it defends walls badly.
Troop? _pickHomeGuard(GameState state, Realm realm) {
  Troop? best;
  var bestD = 1 << 30;
  for (final troop in realm.troops) {
    var d = (troop.x - realm.capitalX).abs() + (troop.y - realm.capitalY).abs();
    if (!state.isClassic && troop.troopClass == TroopClass.kavallerie) {
      d += _cavalryGuardPenalty;
    }
    if (d < bestD) {
      bestD = d;
      best = troop;
    }
  }
  return best;
}

/// §13.3 `[DESIGNED]` AI assassination. A content, solvent AI occasionally
/// dispatches a squad of agents at a bordering rival ruler. Rare by design
/// (the map should not drown in daggers), gated to the war years so the
/// protected first decade stays safe, and never spends the whole treasury.
/// The frequency, squad size and target pick scale with the difficulty
/// (leicht never assassinates; schwer strikes the strongest rival).
void _maybeAssassinate(GameState state, Realm realm, Rng rng,
    List<GameEvent> events, AiTuning tuning) {
  // Deliberately the FIXED protect-new-players decade (years 1000–1009),
  // NOT the configurable warStartYear — daggers stay gated even when the
  // host defers wars far beyond 1010 (and vice versa).
  if (state.year < 1010) return;
  if (state.activeWar != null) return;
  if (tuning.assassinChance <= 0) return; // leicht: never
  // The original script sends no assassins; only Schwer goes beyond it.
  if (state.isClassic && state.aiDifficulty != AiDifficulty.schwer) return;
  if (rng.nextInt(tuning.assassinChance) != 0) return; // rare
  // Keep a war chest — only act with comfortable reserves.
  if (realm.treasury < 12 * assassinCost) return;

  final targets = <int>[
    for (final other in state.map.realmNeighbors(realm.slot))
      if (!state.realm(other).isVacant &&
          state.realm(other).rulerId != null &&
          // Not a slot the AI's own ruler already holds (aliasing, §19).
          state.realm(other).rulerId != realm.rulerId)
        other,
  ];
  if (targets.isEmpty) return;
  int target;
  if (tuning.smartAssassinTarget) {
    // The strongest bordering rival — the biggest long-term threat.
    target = targets.first;
    var best = -1.0;
    for (final s in targets) {
      final strength = _armyStrength(state.realm(s));
      if (strength > best) {
        best = strength;
        target = s;
      }
    }
  } else {
    target = targets[rng.nextInt(targets.length)];
  }

  // A squad scaled to a share of the war chest (mittel: a quarter, 3–20
  // agents; schwer sends a third). The bound is pinned into
  // [3, maxAgentsPerMission]: below 3 `clamp` would throw (min > max),
  // above the mission cap the action rejects the order — a bad tuning row
  // must stay inside the engine's own gate.
  final maxAgents =
      math.min(math.max(tuning.assassinMaxAgents, 3), maxAgentsPerMission);
  final agents =
      ((realm.treasury ~/ tuning.assassinTreasuryDivisor) ~/ assassinCost)
          .clamp(3, maxAgents);
  if (realm.treasury < agents * assassinCost) return;
  _act(
      state,
      OrderAssassination(slot: realm.slot, targetSlot: target, agents: agents),
      rng,
      events);
}

/// AI war-round movement (§11.2): the attacker's units march toward the
/// enemy capital; the defender's units intercept intruders or walk back to
/// their snapshots.
/// Returns when the side is out of moves (or the war ended).
///
/// `[DESIGNED]`: the AI defender fights back — units intercept
/// enemy units standing on own territory, and once the enemy army is
/// wiped out or clearly outmatched they counter-march on the enemy
/// capital (occupying tiles for war score, capturing the ruler if they
/// reach it). Pre-v7 the defender sat at home for the whole war — even
/// with the enemy army annihilated.
///
/// `[FIXED 2026-08-24, user report]` The routing itself is no longer the
/// AI's own: every unit is walked by [marchWarUnit], the SAME brain the
/// player's [WarMarch] uses. The AI used to plan with a bare BFS plus a
/// greedy axis fallback, which knew nothing about harbors (island and
/// across-the-bay wars were simply never fought) and nothing about enemy
/// stacks in the way. It now ships troops through ports and routes around
/// battles it was not ordered to fight, exactly like a human's march.
void runAiWarMovement(
    GameState state, int slot, Rng rng, List<GameEvent> events) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.rounds) return;
  final realm = state.realm(slot);

  // `[DESIGNED]` A real AI side always keeps a HOME GUARD on its base: the
  // unit nearest the capital ([_pickHomeGuard]) is reserved and marches back onto the seat tile
  // instead of out, so the realm is never left wholly undefended (the player
  // always has a defender to fight ON the AI's base — a lone-unit realm's
  // only troop IS the guard, so a one-army AI can't be beaten by simply
  // walking onto its empty seat). Held by reference so it survives the
  // troop-list reshaping as units die. Not applied to an autopiloted human
  // side (its per-unit stance already governs defence), nor once the enemy
  // has no troops left — a troopless enemy cannot take the seat, so the
  // guard is free to join the counter-march.
  final Troop? homeGuard = state.dynasty(slot).status == DynastyStatus.ai &&
          state.realm(war.opponentOf(slot)).troops.isNotEmpty &&
          // A classic AI may attack with its only unit.
          !(state.isClassic &&
              slot == war.attackerSlot &&
              realm.troops.length == 1)
      ? _pickHomeGuard(state, realm)
      : null;

  for (var i = 0; i < realm.troops.length; i++) {
    var guard = 0;
    // One [marchWarUnit] call spends the unit's whole remaining round
    // unless it arrives or is stopped; the loop only re-runs when the
    // situation changed under it (target reached, a battle won, an
    // intruder killed) and Züge are left to exploit that.
    while (identical(state.activeWar, war) &&
        war.phase == WarPhase.rounds &&
        i < realm.troops.length &&
        (war.movesLeft[slot]?[i] ?? 0) > 0 &&
        guard++ < 8) {
      final troop = realm.troops[i];
      // Recomputed every pass: kills and deaths reshape the troop list
      // and can change the nearest-intruder pick. The home guard's one
      // and only destination is the seat tile, where it holds.
      final target = identical(troop, homeGuard)
          ? (realm.capitalX, realm.capitalY)
          : _warTarget(state, war, slot, i, troop);
      if (target == null) break;
      final (tx, ty) = target;
      if (troop.x == tx && troop.y == ty) break;
      final outcome = marchWarUnit(state, realm, war, troop, tx, ty, rng);
      events.addAll(outcome.events);
      // Nothing moved — blocked, out of Züge, or held by a defender.
      // Retrying with the same target would spin.
      if (!outcome.moved) break;
    }
    if (state.activeWar == null) return; // capture ended the war
  }
}

/// Where an AI war unit wants to go this step (see [runAiWarMovement]).
(int, int)? _warTarget(
    GameState state, ActiveWar war, int slot, int index, Troop troop) {
  final realm = state.realm(slot);
  final enemy = state.realm(war.opponentOf(slot));

  // The unit's snapshotted pre-war position (its base). Recomputed because
  // deaths reshape the troop list (matchedSnapshots pairs by list order).
  (int, int)? homeSnapshot() {
    final home =
        matchedSnapshots(realm.troops, war.snapshots[slot] ?? const [])[index];
    return home == null ? null : (home.x, home.y);
  }

  // An idle human's side is fought on AUTOPILOT, per unit, by its stance
  // ([TroopStance]) — the online war clock ran out before the player acted
  // (or they left the match). A holdPosition unit returns to its base and
  // defends; it only marches on the enemy capital once the enemy has no
  // troops left. An attack unit advances straight away.
  if (state.dynasty(slot).status == DynastyStatus.human) {
    if (troop.stance == TroopStance.attack || enemy.troops.isEmpty) {
      // `[DESIGNED 2026-09-01, user request]` An attacking unit marches on
      // the tile its commander picked before handing the war over; only
      // without one (and for a holdPosition unit left as the last hope
      // once the enemy army is gone) does it head for the enemy capital.
      final tx = troop.stanceTargetX;
      final ty = troop.stanceTargetY;
      if (troop.stance == TroopStance.attack &&
          tx != null &&
          ty != null &&
          state.map.inBounds(tx, ty) &&
          state.map.isLandAt(tx, ty)) {
        return (tx, ty);
      }
      return (enemy.capitalX, enemy.capitalY);
    }
    return homeSnapshot();
  }

  if (slot == war.attackerSlot) {
    return (enemy.capitalX, enemy.capitalY);
  }

  // Intercept the nearest intruder on own soil. `[FIXED 2026-08-24]`
  // "Nearest" is the MARCH distance, not the air distance: measured as the
  // crow flies, a defender would set off after an intruder five tiles away
  // across a bay while ignoring one seven tiles away up the road it can
  // actually walk — and then spend the war stuck on the shore. Intruders
  // no march can reach at all (a landing party on an offshore holding)
  // fall back to the air distance so the unit at least closes in.
  final field = warField(state.map, troop.x, troop.y,
      allowedOwners: {slot, war.opponentOf(slot), World.niemand});
  (int, int)? nearest;
  var best = 1 << 30;
  for (final e in enemy.troops) {
    if (state.map.ownerAt(e.x, e.y) != slot) continue;
    final walk = field.stepsTo(e.x, e.y);
    final d = walk >= 0
        ? walk
        : (1 << 20) + (e.x - troop.x).abs() + (e.y - troop.y).abs();
    if (d < best) {
      best = d;
      nearest = (e.x, e.y);
    }
  }
  if (nearest != null) return nearest;

  // Counter-offensive once the enemy army is gone or clearly weaker.
  final own = _armyStrength(realm);
  final theirs = _armyStrength(enemy);
  if (enemy.troops.isEmpty || own > 1.5 * theirs) {
    return (enemy.capitalX, enemy.capitalY);
  }

  // Walk back home.
  return homeSnapshot();
}

/// Awaited war-round input from [slot] ("Runde beenden"): in a
/// human-vs-human war the ATTACKER's round end only hands the input to
/// the human defender ([handWarRoundOver]) — the defender's round end
/// advances the round for real via [endWarRoundWithAi]. ONE entry point
/// for the local client and the V2 server (ARCHITECTURE.md
/// "Human-vs-human wars online") so the orchestration never lives in UI
/// code.
///
/// [askTroopless] (local hot-seat): a human side that has just lost its
/// last troop is awaited once more, so the player learns about it and may
/// still offer peace; only its later rounds are skipped. Online the skip
/// starts at once, as a troopless seat must not hold up the match.
void endWarRoundFor(
    GameState state, int slot, Rng rng, List<GameEvent> events,
    {bool askTroopless = false}) {
  final war = state.activeWar;
  if (war != null &&
      war.phase == WarPhase.rounds &&
      state.realm(slot).troops.isEmpty) {
    war.trooplessPeace[slot] = war.wantsPeace(slot);
  }
  if (handWarRoundOver(state, slot)) {
    _skipTrooplessWarSides(state, rng, events, askTroopless: askTroopless);
    return;
  }
  endWarRoundWithAi(state, rng, events);
  _skipTrooplessWarSides(state, rng, events, askTroopless: askTroopless);
}

/// A war side with no troops left can take no action — auto-resolve its
/// round so the war never stalls waiting for a defenceless human to act
/// (online a troopless seat would otherwise block the whole match until its
/// turn timer expires every single round). Loops because skipping one side
/// can hand the round to a second defenceless side; the guard sits well
/// above the 20-round winter cap, which ends any war between two empty
/// armies on its own.
void _skipTrooplessWarSides(GameState state, Rng rng, List<GameEvent> events,
    {bool askTroopless = false}) {
  var guard = 0;
  while (guard++ < 60) {
    final war = state.activeWar;
    if (war == null || war.phase != WarPhase.rounds) return;
    final acting = warActingSlot(state);
    // No human is awaited (a pure-AI war advances itself; a settlement is
    // not a round) — nothing to skip.
    if (acting == null) return;
    if (state.realm(acting).troops.isNotEmpty) return;
    final standingPeace = war.trooplessPeace[acting];
    if (askTroopless && standingPeace == null) return;
    // The player's own choice from the round they were asked: no rule
    // decides peace for them.
    if (standingPeace == true) war.setWantsPeace(acting, true);
    // The awaited human side is defenceless: end its round on its behalf —
    // an attacker hands over to the defender, anyone else advances the round
    // (which also runs any AI side's movement first).
    if (handWarRoundOver(state, acting)) continue;
    endWarRoundWithAi(state, rng, events);
  }
}

/// Ends a war round: the AI sides move first (their response to the
/// driving side's moves this round), then the round advances — capture,
/// peace and winter checks included. AI sides move in this round's
/// initiative order ([warRoundOrder] — alternating, 2026-07-19).
void endWarRoundWithAi(GameState state, Rng rng, List<GameEvent> events) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.rounds) return;
  for (final slot in warRoundOrder(war, ruleset: state.ruleset)) {
    // Delegated human sides (war.autoSlots) are autopiloted like AI sides.
    if (!warSideIsHuman(state, war, slot)) {
      runAiWarMovement(state, slot, rng, events);
    }
  }
  // Defensive: should a war end mid-move, stop issuing orders.
  if (state.activeWar != null && state.activeWar!.phase == WarPhase.rounds) {
    endWarRound(state, rng, events);
  }
}

/// Whether an active war has NO live human side left — every combatant is
/// an AI realm or a human who handed this war to the stance autopilot
/// (`war.autoSlots`). Such a war awaits nobody: no seat can be prompted
/// for it and no turn clock belongs to it, so it MUST be fast-forwarded
/// ([fastForwardUnattendedWar]) rather than left standing. Online, a war
/// left in that state freezes the whole match forever — nothing is
/// awaited, so the server arms no deadline and the sweep never returns.
bool warIsUnattended(GameState state) {
  final war = state.activeWar;
  if (war == null) return false;
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    if (warSideIsHuman(state, war, slot)) return false;
  }
  return true;
}

/// Runs a war that nobody plays live to completion in silent "fast mode"
/// (§11.3) — an AI-vs-AI war, or one both humans delegated. No-op while a
/// live human still drives their own rounds. An open claim settlement is
/// left alone: only a LIVE human winner can ever have one (every other
/// winner auto-settles on the spot).
void fastForwardUnattendedWar(
    GameState state, Rng rng, List<GameEvent> events) {
  var guard = 0;
  while (state.activeWar != null && guard++ < 30) {
    final war = state.activeWar!;
    if (war.phase == WarPhase.settlement) return;
    if (!warIsUnattended(state)) return;
    // A war delegated while still in its preparation window has to enter
    // the rounds first, or the loop below would spin without advancing.
    if (war.phase == WarPhase.preparation) {
      state.pendingDecisions.removeWhere((d) => d.type == 'warPlan');
      beginWarRounds(state, rng, events: events);
      continue;
    }
    endWarRoundWithAi(state, rng, events);
  }
}

/// After a `warPlan` answer (or the online preparation deadline): begins
/// the war rounds per the user-designed start rules (2026-07-06):
///  - all answered, exactly ONE side plays live → online (with a turn
///    timer) it waits for the deadline exactly like a both-live duel: the
///    start the live side chose (`recomputeWarStart`), else the fallback
///    (`[DESIGNED 2026-10-04, user request]` — the old "start at once"
///    rule let a live player miss the war they had picked times for, as
///    soon as the opponent delegated). Without a timer (hot-seat / no
///    online clock) it starts at once unless a start time is set,
///  - all answered, NOBODY plays live → begin and fast-forward the whole
///    war like an AI-vs-AI war (both sides on the stance autopilot),
///  - all answered, BOTH play live → start only when [waitWhenAllManual]
///    is false (hot-seat / no online timer: both are present) or on [force]
///    (the online deadline — the agreed start time if the sides found a
///    common slot, otherwise the full turn timer — keeps the duel start
///    fair). A "sofort" agreement is a current-hour instant already in the
///    past, so the server arms the deadline at it and the sweep fires the
///    start at once.
/// [force] (deadline expiry) also defaults every unanswered side to the
/// autopilot — an absent player is protected, never steamrolled.
void resolveWarPreparation(GameState state, Rng rng, List<GameEvent> events,
    {bool force = false, bool waitWhenAllManual = false}) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.preparation) return;
  final sides = [war.attackerSlot, war.defenderSlot];
  bool unanswered(int slot) => state.pendingDecisions
      .any((d) => d.type == 'warPlan' && d.decidingSlot == slot);
  if (force) {
    for (final slot in sides.where(unanswered)) {
      war.autoSlots.add(slot);
      war.noShowSlots.add(slot);
      war.planSlots.remove(slot);
    }
    state.pendingDecisions.removeWhere((d) => d.type == 'warPlan');
  } else if (sides.any(unanswered)) {
    return;
  }
  final liveSides = sides.where((s) => warSideIsHuman(state, war, s)).length;
  if (!force && waitWhenAllManual && liveSides >= 1) {
    // A live side online: the war starts on the server deadline (the
    // scheduled slot, or the full-turn fallback), never in this request —
    // a "sofort" slot is a past current-hour instant the sweep fires
    // immediately. Applies just as well when the OTHER side delegated
    // (2026-10-04): the live player was told a start time and plans for it.
    return;
  }
  if (!force && liveSides >= 1 && (war.scheduledStartMs ?? 0) > 0) {
    // `[DESIGNED 2026-08-09, user request]` An AGREED appointment outranks
    // every early-start rule: once the two sides settled on a time, the war
    // begins THEN (the server arms its deadline at the instant and the
    // sweep fires it). Only a match without a turn timer reaches this
    // (waitWhenAllManual false): the sides still deserve the time they
    // agreed on (or the one the sole live side chose).
    // Hot-seat never reaches it: local play proposes no times at all.
    return;
  }

  beginWarRounds(state, rng, events: events);
  if (liveSides == 0) fastForwardUnattendedWar(state, rng, events);
}

/// Driver for local mode and the server (ARCHITECTURE.md "Turn Flow"):
/// after a human ends their turn, run AI action phases and advance the
/// pipeline until a human's action phase is reached (with all pending
/// decisions for AIs already auto-resolved), or the game is over.
///
/// When NO human seat remains (every human dynasty lost control through
/// strife, capture, succession crisis or extinction), the game ends right
/// there with a public `humansDefeated` event. Without this stop the loop
/// would silently simulate the AI-only world for up to 2,000 turns —
/// centuries of play — and then drop the player into whichever realm
/// happened to be current (or an AI "victory"), long after they were out.
TurnResult advanceUntilHuman(GameState state, Rng rng) {
  var current = state;
  final events = <GameEvent>[];
  var guard = 0;

  bool humanSeated(GameState s) => s.realms.any(
      (r) => !r.isVacant && s.dynasty(r.slot).status == DynastyStatus.human);

  while (guard++ < 2000) {
    if (gameEndOf(current) != null) break;
    if (!humanSeated(current)) {
      final defeat = GameEvent(
        year: current.year,
        slot: 0,
        type: 'humansDefeated',
        visibility: EventVisibility.public,
        // Surface WHY the last human dynasty lost the throne instead of a
        // bare "no human dynasty". The cause is recorded on the state at the
        // exact moment each human seat falls (`noteHumanSeatLost`), so it
        // reflects the PLAYER's own loss — not a stray AI-vs-AI event that
        // merely happens to be the most recent in the shared log (which an
        // earlier "scan the log backwards" approach mislabelled, e.g.
        // showing "ruler captured in war" for a peaceful inheritance). The
        // client renders a sentence.
        payload: {'reason': current.humanLossReason ?? 'unknown'},
      );
      current = current.copy();
      current.events.add(defeat);
      events.add(defeat);
      break;
    }
    final slot = current.currentPlayer;
    final dynasty = current.dynasty(slot);
    final realm = current.realm(slot);
    if (dynasty.status == DynastyStatus.human && !realm.isVacant) break;

    // `aiTurnActed` skips a phase that already ran: a war against a human
    // defender interrupts the loop AFTER the AI acted, and that state can
    // be auto-saved — re-entering here (e.g. resuming such a save) must
    // complete the parked turn without a second action phase.
    if (dynasty.status == DynastyStatus.ai &&
        !realm.isVacant &&
        !current.aiTurnActed) {
      final aiResult = runAiTurn(current, slot, rng);
      current = aiResult.state;
      current.aiTurnActed = true;
      events.addAll(aiResult.events);
      if (current.activeWar != null) break; // a human defender must act
    }
    final turnResult = completeTurn(current, rng);
    current = turnResult.state;
    events.addAll(turnResult.events);
  }
  return TurnResult(current, events);
}
