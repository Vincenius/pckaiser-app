import '../rng/rng.dart';
import '../actions/apply_action.dart' show deliverTroopGift;
import '../rules/dynasty.dart';
import '../rules/espionage.dart';
import '../rules/events.dart';
import '../rules/favourites.dart';
import '../rules/landfrieden.dart';
import '../rules/market.dart';
import '../rules/offices.dart';
import '../rules/population.dart';
import '../rules/victory.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import 'turn_upkeep.dart';

/// Result of a pipeline step: the new state plus the events the step
/// emitted (already appended to `state.events`).
class TurnResult {
  TurnResult(this.state, this.events);

  final GameState state;
  final List<GameEvent> events;
}

/// Cap on `state.events`: the state is deep-copied on every action and
/// serialized on every auto-save, so the log must stay bounded. 1,000
/// events cover many rounds of recap/feed history; older ones are dropped
/// at turn completion and counted in `prunedEventCount`.
const int maxRetainedEvents = 1000;

void _pruneEvents(GameState state) {
  final excess = state.events.length - maxRetainedEvents;
  if (excess <= 0) return;
  state.events.removeRange(0, excess);
  state.prunedEventCount += excess;
}

/// Starts the game (§6.1): rolls the world into year 1000 and runs the
/// first slot's upkeep. Call once on a fresh [GameState] from `newGame`.
TurnResult startGame(GameState state, Rng rng) {
  if (state.year != 999) {
    throw StateError('startGame expects a fresh year-999 state');
  }
  final next = state.copy();
  final events = <GameEvent>[];
  _startRound(next, rng, events);
  next.currentPlayer = _firstLivingSlot(next);
  _beginTurn(next, rng, events);
  next.rngSeed = rng.seed;
  next.events.addAll(events);
  _pruneEvents(next);
  return TurnResult(next, events);
}

/// Completes the current player's turn (§6.1 step 3) and advances to the
/// next living slot's upkeep — rolling the round (year, prices, world
/// phase) when control wraps. The local loop auto-saves after this call;
/// the server runs AI turns in between.
///
/// Returns with `state.currentPlayer` set to the next slot whose action
/// phase may begin — or with a `gameWon` event if the game is over.
TurnResult completeTurn(GameState state, Rng rng) {
  // Wars resolve INSIDE a turn (one global activeWar, §11): completing a
  // turn over an open war would leak it across turns and desync its
  // bookkeeping. The client disables "Zug beenden" at war; the V2 server
  // must reject such a submission — this is the engine-level backstop.
  if (state.activeWar != null) {
    throw StateError(
        'completeTurn: a war is still active — it must end (or its '
        'settlement finish) before the turn can complete');
  }
  // Nothing happens after the end of the game.
  if (gameEndOf(state) != null) return TurnResult(state, []);
  final next = state.copy();
  final events = <GameEvent>[];
  // Whatever AI action phase was parked on this turn is over now.
  next.aiTurnActed = false;
  final officesBefore = (
    next.kaiserId,
    next.sultanId,
    next.kurfuerstenIds.length,
  );

  // A troop gift left open through the recipient's own turn is taken: it
  // must not park unpaid men for years.
  for (final gift in [
    for (final d in next.pendingDecisions)
      if (d.type == 'troopTransfer' && d.decidingSlot == next.currentPlayer) d,
  ]) {
    deliverTroopGift(next, gift, events);
    next.pendingDecisions.remove(gift);
  }

  // End-of-turn for the active slot (§6.1 step 3): dynasty events,
  // pending assassinations, elimination checks.
  runDynastyPhase(next, next.currentPlayer, rng, events);
  resolveAssassinations(next, next.currentPlayer, rng, events);
  runEliminationChecks(next, next.currentPlayer, rng, events);

  if (_endedGame(next, rng, events)) return TurnResult(next, events);

  // Classic (§15.4): an office that fell vacant this turn is refilled at
  // once, not in the next year's office phase.
  if (next.isClassic &&
      (officesBefore.$1 != null && next.kaiserId == null ||
          officesBefore.$2 != null && next.sultanId == null ||
          next.kurfuerstenIds.length < officesBefore.$3)) {
    runOfficePhase(next, rng, events);
  }

  final previous = next.currentPlayer;
  next.currentPlayer = _nextLivingSlot(next, previous);
  if (next.currentPlayer <= previous) {
    _startRound(next, rng, events); // control wrapped: new year
    // The year's world events (earthquake, plague) can wipe out the slot
    // picked above, or the second-last rival: without this a dead slot got
    // the next turn and a win was only noticed a turn late (2026-12-04).
    if (_endedGame(next, rng, events)) return TurnResult(next, events);
    if (next.realm(next.currentPlayer).isVacant) {
      next.currentPlayer = _firstLivingSlot(next);
    }
  }
  _beginTurn(next, rng, events);

  next.rngSeed = rng.seed;
  next.events.addAll(events);
  _pruneEvents(next);
  return TurnResult(next, events);
}

/// Ends the game when a single dynasty is left (`gameWon`) or every slot is
/// vacant (`gameDraw`): emits the event, stores the RNG and the events, and
/// returns true. Otherwise returns false and changes nothing.
bool _endedGame(GameState next, Rng rng, List<GameEvent> events) {
  final winner = checkWinCondition(next);
  if (winner != null) {
    // A war that overran the last rival this turn already emitted `gameWon`
    // from the settlement (so a human sees the popup right after the war);
    // don't emit a second one when the turn then completes — even if other
    // events (a build, a report) landed in the log since.
    if (!next.events.any((e) => e.type == 'gameWon')) {
      events.add(GameEvent(
        year: next.year,
        slot: winner,
        type: 'gameWon',
        visibility: EventVisibility.public,
      ));
    }
  } else if (!next.realms.any((r) => !r.isVacant)) {
    // Total extinction (every slot vacant) ends the game in a draw instead
    // of crashing on the next-slot search.
    events.add(GameEvent(
      year: next.year,
      slot: 0,
      type: 'gameDraw',
      visibility: EventVisibility.public,
    ));
  } else {
    return false;
  }
  next.rngSeed = rng.seed;
  next.events.addAll(events);
  _pruneEvents(next);
  return true;
}

/// Round rollover (§6.1): year += 1, global market prices re-roll, world
/// events (§18, Phase 4), normalization pass (§8.3), per-year flags reset.
void _startRound(GameState state, Rng rng, List<GameEvent> events) {
  state.year++;
  rollMarketPrices(state, rng);
  // §18 world events; every cause of land loss (earthquake, bankruptcy
  // seizure, war teardown) vacates a landless realm inline via
  // checkLandLoss — no round sweep needed.
  runWorldEvents(state, rng, events);
  normalizeTowns(state);
  for (final realm in state.realms) {
    rehomeHouse(state, realm.slot, events);
  }
  // Re-seat any realm whose capital tile was lost this round (earthquake,
  // bankruptcy seizure); humans may then choose another one
  // with a `relocateCapital` decision.
  reseatLostCapitals(state, rng, events);
  advanceFavourites(state, events);
  runOfficePhase(state, rng, events); // Kurfürsten + elections (§17)
  advanceLandfrieden(state, events);

  for (final realm in state.realms) {
    // War weariness fades — but slowly: [wearinessDecayYears] consecutive
    // war-free years forgive ONE step of the escalating declaration penalty
    // and its recovery ceiling. "War-free" means the realm saw NO war at
    // all, defending included, exactly as it did while the defender still
    // carried `warThisYear` (aggressor-only since 2026-08-08; `lastWarYear`
    // is set for both sides). `state.year` was incremented above, so the
    // year that just ended is `year - 1`.
    if (realm.lastWarYear < state.year - 1) {
      realm.peaceYears++;
      if (realm.peaceYears >= wearinessDecayYears && realm.recentWars > 0) {
        realm.recentWars--;
        realm.peaceYears = 0;
      }
    } else {
      realm.peaceYears = 0;
    }
    realm.warThisYear = false; // wars: once per year per aggressor (§11.1)
  }

  // Orders against realms that went vacant (or merged away) can never
  // resolve — vacant slots take no turns — so drop them.
  state.assassinationOrders
      .removeWhere((o) => state.realm(o.targetSlot).isVacant);

  // A gift to a realm that has since turned AI still arrives; one to a realm
  // that is gone goes back to the sender.
  for (final gift in [
    for (final d in state.pendingDecisions)
      if (d.type == 'troopTransfer' &&
          (state.dynasty(d.decidingSlot).status != DynastyStatus.human ||
              state.realm(d.decidingSlot).isVacant))
        d,
  ]) {
    deliverTroopGift(state, gift, events);
    state.pendingDecisions.remove(gift);
  }

  // Decisions are only created for human dynasties; one whose slot has
  // since turned AI or vacant (strife, capture, merge) is never surfaced
  // again and would sit in the state forever — drop it. The rules treat
  // an unresolved decision as its default anyway. A `warDefense` choice
  // whose war has already ended is equally moot.
  state.pendingDecisions.removeWhere((d) =>
      state.dynasty(d.decidingSlot).status != DynastyStatus.human ||
      state.realm(d.decidingSlot).isVacant ||
      ((d.type == 'warDefense' || d.type == 'warPlan') &&
          state.activeWar == null));
}

/// Opens the turn of `state.currentPlayer`. A human defender whose upkeep
/// was brought forward by a war declaration ([runTurnUpkeep] in `startWar`)
/// must not collect the year twice.
void _beginTurn(GameState state, Rng rng, List<GameEvent> events) {
  final realm = state.realm(state.currentPlayer);
  if (realm.isVacant) return;
  if (realm.earlyUpkeepYear == state.year) {
    // Züge gained since (a realm merged in) would otherwise wait a year.
    realm.movementPoints += realm.bonusMovementPoints;
    realm.bonusMovementPoints = 0;
    return;
  }
  runTurnUpkeep(state, realm, rng, events);
}

int _firstLivingSlot(GameState state) {
  for (final realm in state.realms) {
    if (!realm.isVacant) return realm.slot;
  }
  throw StateError('no living realms');
}

/// Next non-vacant slot after [current], wrapping past the last slot.
int _nextLivingSlot(GameState state, int current) {
  for (var i = 1; i <= state.realmCount; i++) {
    final slot = (current + i - 1) % state.realmCount + 1;
    final realm = state.realm(slot);
    if (!realm.isVacant) return slot;
  }
  throw StateError('no living realms');
}
