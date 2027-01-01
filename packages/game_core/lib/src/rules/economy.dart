import '../classic/classic_rules.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import 'favourites.dart';
import 'population.dart';

/// What the economy upkeep did this turn — feeds the §21.1 status report.
class EconomyReport {
  int tax = 0;
  int tribute = 0;
  int harborIncome = 0;
  int wages = 0;

  /// Taxes the hungry could not pay.
  int hungerTaxLoss = 0;

  /// The popularity change the tax RATE caused this turn (positive =
  /// goodwill from low taxes, negative = resentment from high taxes).
  int taxPopularity = 0;
}

/// Economy upkeep (ORIGINAL_GAME.md §7), in order: taxes, tribute, harbor
/// income, wages. Mutates [realm] and the global pots in place — the turn
/// pipeline owns the state copy.
///
/// `[DESIGNED 2026-07-06, user request]` The crown pot (§17.5) is NOT
/// auto-collected here anymore: the office holder empties it with the
/// explicit `CollectTribute` action ("Staatskasse plündern"); AI office
/// holders trigger that at turn start.
///
/// `[DESIGNED 2026-12-03, user request]` Only fed people pay taxes (modern):
/// [food] is what this turn's food step reported.
EconomyReport runEconomy(GameState state, Realm realm, Rng rng,
    {FoodReport? food}) {
  final report = EconomyReport();

  // §7.1 Tax: uniform [pop, 2×pop), scaled by the tax rate (§7.1 tuning).
  // 100% is the original formula; a higher rate collects more, a lower one
  // less (down to 0 at 0%).
  if (realm.population > 0) {
    final base = rng.nextInt(realm.population) + realm.population;
    final rate = state.isClassic ? taxRateDefault : realm.taxRate;
    report.tax = taxAtRate(base, rate);
    if (!state.isClassic && food != null && food.hungry) {
      final paid = report.tax * food.foodStock ~/ food.foodNeed;
      report.hungerTaxLoss = report.tax - paid;
      report.tax = paid;
    }
    realm.treasury += report.tax;
  }
  realm.lastTax = report.tax;

  // §7.1 tax-rate reaction: the people feel the burden every turn — high
  // taxes breed resentment, low taxes buy goodwill. The goodwill is
  // withheld while at war or war-weary (user rule: taxes may not outweigh
  // a war's popularity cost), so a warring realm's mood still sinks even
  // with low taxes.
  if (!state.isClassic) {
    report.taxPopularity = _taxPopularityEffect(state, realm);
  }

  final isKaiser = state.kaiserId != null && realm.rulerId == state.kaiserId;
  final isSultan = state.sultanId != null && realm.rulerId == state.sultanId;

  // §7.2 Feudal tribute into the religion's crown pot (simplified per spec
  // note — the office holder does not pay their own pot, they would only
  // collect it back). Classic: 10% of the treasury, only while it is
  // positive. Modern: [tributeTaxPercent] of this turn's TAX income
  // [DESIGNED 2026-12-05, user request] — the former 5%-of-treasury skim
  // was dodged by spending before ending the turn, so the pot stayed
  // nearly empty. It never exceeds the taxes just received, so it is paid
  // in debt, too (a debtor would otherwise dodge it).
  // [DESIGNED] No tribute accrues while the throne is VACANT: there is no
  // one to collect it, so it must not pile up through the kaiserless first
  // decade (no Kaiser before year 1010) or any later interregnum and then
  // dump a windfall on whoever is crowned next — that hoard was exactly
  // what made a freshly crowned Kaiser instantly, unbeatably rich.
  final tributeBase = state.isClassic
      ? realm.treasury ~/ classicTributeDivisor
      : report.tax * tributeTaxPercent ~/ 100;
  if (tributeBase > 0) {
    final muslim = state.dynasty(realm.slot).religion == Religion.moslemisch;
    final officeFilled =
        muslim ? state.sultanId != null : state.kaiserId != null;
    // Classic: the pots fill while the throne is vacant, too.
    final paysTribute = (state.isClassic || officeFilled) &&
        (muslim ? !isSultan : !isKaiser);
    if (paysTribute) {
      report.tribute = tributeBase;
      realm.treasury -= report.tribute;
      if (muslim) {
        state.sultanPot += report.tribute;
      } else {
        state.kaiserPot += reserveFavouriteShares(state, report.tribute);
      }
    }
  }
  realm.lastTribute = report.tribute;

  // §7.3 Harbor income: random(70) per Hafen.
  for (var i = 0; i < realm.tileCount[Building.hafen]; i++) {
    report.harborIncome += rng.nextInt(70);
  }
  realm.treasury += report.harborIncome;

  // §7.4 Wages: 0.5 T per man (§27 constants), regulars and Söldner alike.
  // Söldner are the non-garrison-counted troops (not in armySize); keying
  // off quality == 3 would double-count a regular drilled to quality 3.
  final soeldnerMen = realm.troops
      .where((t) => !t.garrisonCounted)
      .fold(0, (sum, t) => sum + t.men);
  report.wages = ((realm.armySize + soeldnerMen) * 0.5).round();
  realm.treasury -= report.wages;

  return report;
}

/// Pays every crown pot [realm]'s ruler is entitled to (§17.5) into their
/// treasury; empty when there is nothing to collect. A Kaiser whose dynasty
/// converted to Islam may also win the Sultan election, so one ruler can
/// hold both pots.
List<GameEvent> collectCrownPots(GameState state, Realm realm) {
  final isKaiser = state.kaiserId != null && realm.rulerId == state.kaiserId;
  final isSultan = state.sultanId != null && realm.rulerId == state.sultanId;
  final events = <GameEvent>[];
  void collect(String office, int amount, void Function() clear) {
    if (amount <= 0) return;
    realm.treasury += amount;
    clear();
    events.add(GameEvent(
      year: state.year,
      slot: realm.slot,
      type: 'tributeCollected',
      // The pot totals are public information (visibleStateFor keeps
      // them), so the collection is too.
      visibility: EventVisibility.public,
      payload: {'amount': amount, 'office': office},
    ));
  }

  if (isKaiser) collect('kaiser', state.kaiserPot, () => state.kaiserPot = 0);
  if (isSultan) collect('sultan', state.sultanPot, () => state.sultanPot = 0);
  return events;
}

/// Tax a roll of [base] (uniform in [pop, 2×pop), §7.1) yields at [rate].
int taxAtRate(int base, int rate) => base * rate ~/ taxRateDefault;

/// The yearly tax range at [rate] for [population] fed people (§7.1) —
/// the tax-slider preview. Hungry realms pay less (modern, see
/// [runEconomy]), the next harvest is not known yet.
({int min, int max}) taxRange(int population, int rate) => population <= 0
    ? (min: 0, max: 0)
    : (
        min: taxAtRate(population, rate),
        max: taxAtRate(2 * population - 1, rate),
      );

/// Whether low-tax goodwill is withheld for [realm] right now: at war or
/// war-weary (`Realm.recentWars > 0`) — taxes can never buy back the
/// popularity a war costs (user rule).
bool taxGoodwillWithheld(GameState state, Realm realm) =>
    (state.activeWar?.isParticipant(realm.slot) ?? false) ||
    realm.recentWars > 0;

/// The per-turn popularity reaction to tax [rate] (§7.1 tuning), before
/// clamping to 0..100: resentment (high taxes) steps in every
/// [taxPopularityHighStep] points above [taxRateDefault] — tighter than
/// the goodwill side, so heavy taxation grinds mood down a little faster
/// (user request). Goodwill (low taxes) accrues every [taxPopularityStep]
/// points below the default but is withheld entirely while
/// [taxGoodwillWithheld], so a warring realm's mood keeps sinking even with
/// rock-bottom taxes (user rule). Modern rules only; also the slider
/// preview.
int taxRatePopularityDelta(GameState state, Realm realm, int rate) {
  if (rate > taxRateDefault) {
    return -((rate - taxRateDefault) ~/ taxPopularityHighStep);
  }
  if (rate < taxRateDefault) {
    if (taxGoodwillWithheld(state, realm)) return 0;
    return (taxRateDefault - rate) ~/ taxPopularityStep;
  }
  return 0;
}

/// Applies [taxRatePopularityDelta] for the realm's current rate; returns
/// the applied change.
int _taxPopularityEffect(GameState state, Realm realm) {
  final delta = taxRatePopularityDelta(state, realm, realm.taxRate);
  if (delta == 0) return 0;
  final before = realm.popularity;
  realm.popularity = (realm.popularity + delta).clamp(0, 100);
  return realm.popularity - before;
}
