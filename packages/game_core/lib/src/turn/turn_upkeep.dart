import '../rng/rng.dart';
import '../rules/economy.dart';
import '../rules/movement.dart';
import '../rules/population.dart';
import '../rules/titles.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';

/// Per-turn upkeep of [realm] (§6.1 step 1): food →
/// growth/transitions → popularity → taxes → tribute → harbors → wages →
/// movement roll → per-turn flags. Emits one consolidated `turnUpkeep`
/// event (the §21.1 status report) plus any town-transition events.
void runTurnUpkeep(
    GameState state, Realm realm, Rng rng, List<GameEvent> events) {
  _resolveShipReturns(state, realm, events);

  final food = runFoodAndPopulation(state, realm, rng, events);
  // Classic: the office holder collects automatically (§17.5); modern
  // makes it a deliberate action.
  if (state.isClassic) events.addAll(collectCrownPots(state, realm));
  final economy = runEconomy(state, realm, rng, food: food);
  checkTitlePromotion(state, realm, events); // §16.2: every turn

  realm.movementPoints =
      rollRealmMovement(state, realm, rng) + realm.bonusMovementPoints;
  realm.bonusMovementPoints = 0;
  realm.soldGrainThisTurn = false;
  realm.soldCattleThisTurn = false;
  realm.investedThisTurn = false;
  realm.recruitedThisTurn = 0;
  realm.tilesGivenThisTurn = 0;
  realm.tileGiveBase = realm.tileCount.fold<int>(0, (a, b) => a + b);
  realm.proposedThisTurnIds.clear();
  realm.assassinatedThisTurnSlots.clear();

  events.add(GameEvent(
    year: state.year,
    slot: realm.slot,
    type: 'turnUpkeep',
    visibility: EventVisibility.owner,
    payload: {
      'grainYield': food.grainYield,
      'livestockYield': food.livestockYield,
      'surplusPercent': food.surplusPercent,
      'populationDelta': food.populationDelta,
      'famineLoss': food.famineLoss,
      'foodStock': food.foodStock,
      'foodNeed': food.foodNeed,
      'foodPopularity': food.foodPopularity,
      'hungerTaxLoss': economy.hungerTaxLoss,
      'tax': economy.tax,
      'tribute': economy.tribute,
      'harborIncome': economy.harborIncome,
      'wages': economy.wages,
      'taxPopularity': economy.taxPopularity,
      'popularity': realm.popularity,
      'movementPoints': realm.movementPoints,
      // Snapshots for the report's year-on-year deltas: the previous
      // upkeep event carries last year's values, so no extra state field
      // is needed. Older events lack them and simply show no delta.
      'treasury': realm.treasury,
      'population': realm.population,
    },
  ));
}

/// Trade ships sent on an earlier turn (§9.2) come home at the start of
/// this realm's turn: credit each haul and post a `shipsReturned` notice
/// (its profit/loss is the turn-start "Benachrichtigung").
void _resolveShipReturns(GameState state, Realm realm, List<GameEvent> events) {
  if (realm.pendingShipReturns.isEmpty) return;
  final due = realm.pendingShipReturns
      .where((r) => r.returnYear <= state.year)
      .toList();
  if (due.isEmpty) return;
  realm.pendingShipReturns.removeWhere((r) => r.returnYear <= state.year);
  for (final r in due) {
    realm.treasury += r.returned;
    events.add(GameEvent(
      year: state.year,
      slot: realm.slot,
      type: 'shipsReturned',
      visibility: EventVisibility.owner,
      payload: {'invested': r.invested, 'returned': r.returned},
    ));
  }
}
