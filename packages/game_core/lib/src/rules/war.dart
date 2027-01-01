import 'dart:math' as math;

import '../classic/classic_rules.dart';
import '../actions/apply_action.dart' show deliverTroopGift;
import '../actions/player_action.dart' show ActionException;
import '../l10n/messages.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/pending_decision.dart';
import '../state/person.dart';
import '../state/realm.dart';
import '../state/ruleset.dart';
import '../state/troop.dart';
import '../state/war.dart';
import '../turn/turn_upkeep.dart';
import 'dynasty.dart' as dyn;
import 'events.dart' show ensureRealmSeat;
import 'movement.dart';
import 'offices.dart' show endReign;
import 'population.dart' show cutGarrisonTroops;
import 'titles.dart' show switchTitleLadder;
import 'titles.dart' show regenderTitle;
import 'troops.dart';
import 'victory.dart';

/// §11.1: starts a war. Prunes empty units, snapshots positions, rolls the
/// first round's movement allowance.
ActiveWar startWar(GameState state, int attackerSlot, int defenderSlot, Rng rng,
    {List<GameEvent>? events}) {
  // A war must be winnable: the capital-occupation victory and the map's
  // seat flag both require the seat on OWN land. Saves from before
  // 2026-12-03 may hold a stale seat, so both are repaired up front.
  for (final slot in [attackerSlot, defenderSlot]) {
    ensureRealmSeat(state, slot, rng, events ?? <GameEvent>[]);
  }
  final humanDuel =
      state.dynasty(attackerSlot).status == DynastyStatus.human &&
          state.dynasty(defenderSlot).status == DynastyStatus.human;
  // `[DESIGNED 2026-12-03, user request]` Realms move in slot order, so a
  // defender behind the current player has not had this year's income and
  // levy yet. Bring its upkeep forward, or the attacker fights with one
  // turn more. Must run BEFORE `activeWar` is set: wartime taxes are unlike
  // peacetime ones, and the attacker collected in peace. Once per year: a
  // second attacker must not trigger another income and levy.
  final defender = state.realm(defenderSlot);
  if (humanDuel &&
      !state.isClassic &&
      defenderSlot > state.currentPlayer &&
      defender.earlyUpkeepYear != state.year) {
    runTurnUpkeep(state, defender, rng, events ?? <GameEvent>[]);
    defender.earlyUpkeepYear = state.year;
  }
  // No army grows once the rounds run, so open gifts arrive before. Between
  // two humans they stay a choice until then ([beginWarRounds]).
  // Before the starting orders below, which a gifted unit needs as well.
  if (!humanDuel) {
    _settleTroopGifts(
        state, attackerSlot, defenderSlot, events ?? <GameEvent>[]);
  }
  for (final slot in [attackerSlot, defenderSlot]) {
    final realm = state.realm(slot);
    // Fresh war, fresh §11.5 plunder budget for every army. (No empty-unit
    // pruning: a unit hits 0 men only through combat/desertion paths that
    // delete it on the spot.)
    for (final troop in realm.troops) {
      troop.plunderedThisRound = false;
      // `[FIX 2026-08-08]` Starting ORDERS for the war: the aggressor
      // marches, the defender holds. The stance only ever governs a side
      // fought by the autopilot (a live commander moves every unit by
      // hand), and `Troop.stance` defaults to holdPosition — so an
      // ATTACKER who handed the war to the computer without touching a
      // single stance used to leave its whole army standing at home for
      // all 20 rounds: no battle, no ground taken, a guaranteed
      // `warDraw` at winter. Both sides may still re-order every unit
      // individually during the preparation window.
      troop.stance =
          slot == attackerSlot ? TroopStance.attack : TroopStance.holdPosition;
    }
  }
  final war = ActiveWar(
    attackerSlot: attackerSlot,
    defenderSlot: defenderSlot,
  );
  _snapshotUnits(state, war);
  state.activeWar = war;
  // §11.1: the ATTACKER is locked into one war per year. `[DESIGNED
  // 2026-08-08, user feedback]` Until now the defender's flag was set too,
  // so being attacked silently burned your own war for the year: a player
  // attacked in year N could not answer by taking the field against anyone
  // — no counter-attack, no land grab to recover from the hit — although
  // they never chose that war. The original's rule ("Sie haben dieses Jahr
  // schon einmal Krieg geführt !", §11.1) reads as a cap on what a ruler
  // STARTS, and every other cost of war here is already aggressor-only
  // (popularity penalty, `recentWars`).
  state.realm(attackerSlot).warThisYear = true;
  // Classic: the year's war is spent for both sides.
  if (state.isClassic) state.realm(defenderSlot).warThisYear = true;
  // Both sides count as "at war this year" for the weariness decay; only
  // the ATTACKED side earns the AI's recovery grace (`lastDefendedYear`) —
  // an aggressor must not be able to shield itself from AI attack by
  // declaring wars (see the field docs in realm.dart).
  state.realm(attackerSlot).lastWarYear = state.year;
  state.realm(defenderSlot).lastWarYear = state.year;
  state.realm(defenderSlot).lastDefendedYear = state.year;
  // `[DESIGNED 2026-07-06, user-designed mechanic]` A war between two
  // HUMANS starts in a PREPARATION phase: both combatants choose (as a
  // `warPlan` decision) whether they command their side live or hand it to
  // the stance autopilot, and may re-set their units' stance. Live sides
  // may also propose duel start times (`war.planSlots`, 2026-07-08): the
  // earliest common proposal becomes the agreed start. The rounds begin
  // per `resolveWarPreparation`'s start rules (online with a live side:
  // the deadline = the scheduled start, else the turn-timer fallback;
  // nobody live → at once). Any other constellation starts the rounds
  // immediately.
  if (humanDuel) {
    war.phase = WarPhase.preparation;
    for (final (slot, role) in [
      (attackerSlot, 'attacker'),
      (defenderSlot, 'defender'),
    ]) {
      state.pendingDecisions.add(PendingDecision(
        id: 'warplan-$slot-${state.year}',
        type: 'warPlan',
        decidingSlot: slot,
        payload: {
          'attackerSlot': attackerSlot,
          'defenderSlot': defenderSlot,
          'role': role,
        },
      ));
    }
  } else {
    war.actingSlot = _firstHumanSide(state, war);
    _rollWarMoves(state, war, rng);
  }
  return war;
}

/// `[DESIGNED 2026-08-08, user feedback]` Years an ATTACKER must leave its
/// opponent alone once their war ends: the truce covers the REST of the
/// year the war ended in plus this many full years (1 → after a war ended
/// in 1015 the attacker may declare again in 1017). Without it the AI — which
/// hunts the weakest neighbour — simply re-declared on the realm it had
/// just beaten down, every single year, and the loser never got a turn to
/// rebuild. Not a shield: everyone ELSE may still declare, and since
/// 2026-12-03 (user feedback) the defender may strike back at once; that
/// counter-attack then binds the defender in turn.
const int truceYears = 1;

/// Whether [slot] is still bound by a truce with [otherSlot], and until
/// which year — null when [slot] may attack. One-sided: the entry is
/// written for the attacker at every war teardown ([_clearWar]).
int? truceUntil(GameState state, int slot, int otherSlot) {
  final until = state.realm(slot).truceUntilYear[otherSlot];
  if (until == null || until < state.year) return null;
  return until;
}

/// THE war teardown: records the attacker's post-war truce and
/// clears the war state. Every ending (ruler capture, negotiated peace,
/// winter draw, settled claim) goes through this — a path that just nulled
/// `activeWar` would silently skip the truce.
void _clearWar(GameState state, ActiveWar war) {
  // The classic rules know no truce.
  if (!state.isClassic) {
    state.realm(war.attackerSlot).truceUntilYear[war.defenderSlot] =
        state.year + truceYears;
  }
  state.activeWar = null;
}

/// Records where every unit of both sides stands — where it returns to
/// after the war.
void _snapshotUnits(GameState state, ActiveWar war) {
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    war.snapshots[slot] = [
      for (final t in state.realm(slot).troops)
        UnitSnapshot(name: t.name, x: t.x, y: t.y, unitId: t.id),
    ];
  }
}

/// Delivers every open troop gift from or to one of the two sides.
void _settleTroopGifts(GameState state, int slotA, int slotB,
    List<GameEvent> events) {
  final sides = {slotA, slotB};
  for (final gift in [
    for (final d in state.pendingDecisions)
      if (d.type == 'troopTransfer' &&
          (sides.contains(d.decidingSlot) ||
              sides.contains(d.payload['sourceSlot'])))
        d,
  ]) {
    deliverTroopGift(state, gift, events);
    state.pendingDecisions.remove(gift);
  }
}

/// Whether [slot] may mobilize: raise, train and relocate troops in the
/// preparation window of its own war. `[DESIGNED 2026-12-03, user request]`
/// Without it only the attacker could arm right before the war. Recruits need
/// no quarters here, see [breakUpFieldCamp].
bool mayMobilize(GameState state, int slot) {
  final war = state.activeWar;
  return war != null &&
      !state.isClassic &&
      war.phase == WarPhase.preparation &&
      war.isParticipant(slot);
}

/// Ends the preparation phase: rolls the first round's movement allowance
/// and hands the input to the first (non-delegated) human side. No-op
/// outside the preparation phase.
void beginWarRounds(GameState state, Rng rng, {List<GameEvent>? events}) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.preparation) return;
  _settleTroopGifts(state, war.attackerSlot, war.defenderSlot,
      events ?? <GameEvent>[]);
  war.phase = WarPhase.rounds;
  _snapshotUnits(state, war); // mobilization changed the armies
  war.actingSlot = _firstHumanSide(state, war);
  war.roundHandedOver = false;
  _rollWarMoves(state, war, rng);
}

/// Whether [slot]'s war input is played by a human: a human dynasty that
/// has NOT delegated this war to the computer (`war.autoSlots`, the
/// `warDefense` decision). Delegated sides behave like AI sides — moved by
/// the stance autopilot, never awaited.
bool warSideIsHuman(GameState state, ActiveWar war, int slot) =>
    state.dynasty(slot).status == DynastyStatus.human &&
    !war.autoSlots.contains(slot);

/// `[DESIGNED 2026-08-09, user request]` Records [slot]'s war-start plan
/// during the preparation window — the ONE place the `warPlan` decision
/// answer and the revising [WarPrepPlan] action share:
///  - `auto` hands this war to the stance autopilot — a delegated side
///    never schedules, but its stored offer is KEPT so switching back to
///    live command restores the appointment instead of silently dropping
///    it ([recomputeWarStart] ignores the offer for as long as the side is
///    delegated),
///  - `auto: false` commands the side live; [slots] (epoch ms UTC on full
///    hours) REPLACES its proposal, null leaves the stored one alone.
/// Marks the side as having answered (`war.planAnsweredSlots`, visible to
/// the opponent) and re-derives the agreed start ([recomputeWarStart]), so
/// a revision immediately moves the appointment.
void setWarPrepPlan(GameState state, ActiveWar war, int slot,
    {required bool auto, List<int>? slots}) {
  // A plan submitted as a [WarPrepPlan] revision IS the answer to a still
  // pending `warPlan` prompt. Leaving that decision open would let the
  // preparation deadline default the side to the autopilot
  // (`resolveWarPreparation`'s force pass) even though it just declared
  // itself live — and would block the non-forced start meanwhile.
  state.pendingDecisions
      .removeWhere((d) => d.type == 'warPlan' && d.decidingSlot == slot);
  if (auto) {
    war.autoSlots.add(slot);
  } else {
    // Switching BACK to live command is the point of the revision (user
    // request): a player who delegated — or was defaulted to the
    // autopilot by an earlier deadline pass — may take the field again as
    // long as the war has not started.
    war.autoSlots.remove(slot);
    if (slots != null) {
      if (slots.isEmpty) {
        war.planSlots.remove(slot);
      } else {
        war.planSlots[slot] = slots.toSet().toList()..sort();
      }
    }
  }
  war.planAnsweredSlots.add(slot);
  recomputeWarStart(state, war);
}

/// Re-derives `war.scheduledStartMs` from the current proposals once every
/// side has answered:
///  - BOTH live: the earliest instant both offered, or null when they have
///    not agreed — then the caller's fallback deadline governs. A revision
///    that widens the offers can still create an appointment, and one that
///    narrows them withdraws it.
///  - exactly ONE live side (`[DESIGNED 2026-10-04, user request]`): the
///    delegated side has no say, so the live side's own offers set the
///    start — the instant already set while the live side still offers it
///    (a side delegating AFTER an agreement keeps the appointment the live
///    opponent planned for, `[DESIGNED 2026-08-09]`), else its earliest
///    offer, else null (fallback deadline).
///  - nobody live: left alone — the war fast-forwards anyway.
void recomputeWarStart(GameState state, ActiveWar war) {
  final sides = [war.attackerSlot, war.defenderSlot];
  final answered = sides.every((s) =>
      war.planAnsweredSlots.contains(s) ||
      state.dynasty(s).status != DynastyStatus.human);
  if (!answered) return;
  final live = sides.where((s) => warSideIsHuman(state, war, s)).toList();
  if (live.isEmpty) return;
  if (live.length == 1) {
    war.scheduledStartMs = soleLiveWarStart(war, live.single);
    return;
  }
  final common = (war.planSlots[war.attackerSlot] ?? const <int>[])
      .toSet()
      .intersection((war.planSlots[war.defenderSlot] ?? const <int>[]).toSet())
      .toList()
    ..sort();
  war.scheduledStartMs = common.isEmpty ? null : common.first;
}

/// The start [liveSlot] gets as the SOLE live side of [war]'s preparation
/// (the opponent delegated): the instant already set while [liveSlot]
/// still offers it, else its earliest offer, else null (fallback
/// deadline). ONE definition for [recomputeWarStart] and the client's
/// "what happens if I hand over" preview.
int? soleLiveWarStart(ActiveWar war, int liveSlot) {
  final offers = war.planSlots[liveSlot] ?? const <int>[];
  final current = war.scheduledStartMs;
  if (current != null && offers.contains(current)) return current;
  return offers.isEmpty ? null : offers.reduce(math.min);
}

/// `[DESIGNED 2026-10-04, user request]` Whether [slot] may start its war
/// right now ([StartWarNow]): the preparation runs, both plans are in,
/// [slot] commands live and its opponent let the computer command.
bool canStartWarNow(GameState state, int slot) {
  final war = state.activeWar;
  if (war == null ||
      war.phase != WarPhase.preparation ||
      !war.isParticipant(slot) ||
      state.pendingDecisions.any((d) => d.type == 'warPlan')) {
    return false;
  }
  return warSideIsHuman(state, war, slot) &&
      !warSideIsHuman(state, war, war.opponentOf(slot));
}

/// The acting order of the CURRENT war round, `[DESIGNED 2026-07-19]`:
/// initiative alternates — the attacker opens the even rounds (round 0,
/// the declaration round, as in the original), the defender the odd ones.
/// Before, the attacker moved first in every one of the 20 rounds, which
/// summed to a real edge (and decided the both-occupy-capitals tie). Since
/// 2026-12-03 this orders only the COMPUTER-played sides: two live humans
/// always go attacker, then defender ([_firstHumanSide]).
/// Classic: the attacker opens every round.
List<int> warRoundOrder(ActiveWar war,
        {Ruleset ruleset = Ruleset.modern}) =>
    ruleset == Ruleset.classic || war.round.isEven
    ? [war.attackerSlot, war.defenderSlot]
    : [war.defenderSlot, war.attackerSlot];

/// The human war side that opens every round: the attacker, or the only
/// human side. Null in a pure AI (or fully delegated) war. Fixed rather than
/// alternating (2026-12-03, user request): an alternating opener made the
/// side that ended a round also open the next one, so it had to end its
/// moves twice in a row.
int? _firstHumanSide(GameState state, ActiveWar war) {
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    if (warSideIsHuman(state, war, slot)) return slot;
  }
  return null;
}

/// `[DESIGNED 2026-08-24, user request]` Which side will move FIRST once
/// the rounds begin — the answer the preparation window shows next to the
/// agreed start ("{realm} zieht zuerst"), so a player who booked an
/// appointment knows whether the opening move is theirs. It is exactly
/// what [beginWarRounds] will pick: the first LIVE side — the
/// attacker opens, unless they handed their side to the autopilot. Null when no side is played
/// live (the war then fast-forwards without anyone moving).
///
/// Valid during the preparation window as well as mid-war; it reads the
/// CURRENT plan, so it follows every revision (a side switching to the
/// autopilot moves the opening to its opponent).
int? warFirstActingSlot(GameState state) {
  final war = state.activeWar;
  if (war == null) return null;
  return _firstHumanSide(state, war);
}

/// The war side whose interactive input is awaited right now, or null
/// (no war, or no human has to act). Drives the local seat AND the
/// server's awaited player (ARCHITECTURE.md "Human-vs-human wars
/// online"): during war rounds it is `war.actingSlot` (falling back to
/// the first human side for pre-HvH saves), in the claim settlement the
/// human winner.
int? warActingSlot(GameState state) {
  final war = state.activeWar;
  if (war == null) return null;
  if (war.phase == WarPhase.preparation) {
    // Awaited is whoever still owes their warPlan answer (attacker first);
    // null once all have answered — the war then waits for its start
    // (early-start rules / the online deadline, `resolveWarPreparation`).
    for (final slot in [war.attackerSlot, war.defenderSlot]) {
      if (state.dynasty(slot).status == DynastyStatus.human &&
          state.pendingDecisions
              .any((d) => d.type == 'warPlan' && d.decidingSlot == slot)) {
        return slot;
      }
    }
    return null;
  }
  if (war.phase == WarPhase.settlement) {
    final winner = war.winnerSlot;
    return winner != null && warSideIsHuman(state, war, winner) ? winner : null;
  }
  final acting = war.actingSlot;
  if (acting != null && warSideIsHuman(state, war, acting)) {
    return acting;
  }
  return _firstHumanSide(state, war);
}

/// Whether [slot] ending its war-round half right now would HAND OVER to
/// the other side instead of ending the round — true only in a both-human
/// war whose one per-round handover has not happened yet. The pure
/// predicate behind [handWarRoundOver].
bool willHandOverRound(GameState state, int slot) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.rounds) return false;
  if (war.roundHandedOver) return false;
  return warSideIsHuman(state, war, war.attackerSlot) &&
      warSideIsHuman(state, war, war.defenderSlot);
}

/// Human-vs-human round handover: in a war where BOTH sides are live
/// humans, the FIRST side to finish its half passes the input to the other
/// instead of ending the round (`war.roundHandedOver`). Returns true when
/// the handover happened (the caller must NOT advance the round then). All
/// other constellations — an AI/delegated opponent, or the second side
/// finishing once the handover already occurred — return false: the round
/// really ends. Keying on `roundHandedOver` (rather than recomputing the
/// opener from [warRoundOrder]) keeps this in step with `war.actingSlot`,
/// including for saves migrated across the initiative-alternation change.
bool handWarRoundOver(GameState state, int slot) {
  if (!willHandOverRound(state, slot)) return false;
  final war = state.activeWar!;
  war.actingSlot = war.opponentOf(slot);
  war.roundHandedOver = true;
  return true;
}

/// `[DESIGNED]` war-round movement allowance (§11.2 / §27): each unit gets
/// the owner's normal movement roll per war round, Kavallerie
/// [cavalryWarMoves] more (modern).
void _rollWarMoves(GameState state, ActiveWar war, Rng rng) {
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    final realm = state.realm(slot);
    war.movesLeft[slot] = [
      for (final troop in realm.troops)
        rollRealmMovement(state, realm, rng) +
            (!state.isClassic && troop.troopClass == TroopClass.kavallerie
                ? cavalryWarMoves
                : 0),
    ];
  }
}

/// `[DESIGNED 2026-08-24, user request]` Morale multiplier a realm's units
/// carry into battle: `1 + (popularity − 50)/50 × bonus`, clamped at 1 for
/// any mood at or below 50. [defending] — the side HOLDING the contested
/// tile, i.e. the one being marched upon — picks the larger
/// [combatDefencePopularityBonus]. See the constants for the why and the
/// sizing; exposed so the client can show the same number it fights with.
double moraleFactor(GameState state, int slot, {required bool defending}) {
  if (state.isClassic) return 1.0;
  final above = state.realm(slot).popularity - 50;
  if (above <= 0) return 1.0;
  final bonus =
      defending ? combatDefencePopularityBonus : combatAttackPopularityBonus;
  return 1 + above / 50 * bonus;
}

/// Per-tile combat between two opposing units. Returns the events.
///
/// [DEVIATION from §11.3] The original's formula made tile defense
/// MULTIPLY the occupant's own losses (a Burg tripled your casualties)
/// and open ground meant zero casualties ever — wars degenerated into
/// walking races to the capital.
///
/// `[BALANCE 2026-07-21, user-designed]` A SYMMETRIC strength exchange:
/// size is irrelevant, only strength decides. A unit's effective strength
/// is men × per-man power (§10.1, exactly the number the client displays)
/// times these modifiers:
///  - fortification: +15% on a Burg tile, +25% on a Palast, whoever owns
///    it (confirmed 2026-12-03: a captured enemy castle protects too);
///  - Artillerie besieges: a fortified ENEMY keeps only half its
///    fortification bonus against the guns, and the guns fire ×1.1 at it;
///  - Schere-Stein-Papier, ×1.15 against the countered class:
///    Infanterie schlägt Kavallerie, Kavallerie schlägt Artillerie,
///    Artillerie schlägt Infanterie;
///  - Kavallerie: ×[cavalryOpenFieldFactor] while neither unit stands on a
///    Burg or Palast, ×[cavalryFortDefenceFactor] when attacked on one;
///  - MORALE `[DESIGNED 2026-08-24, user request]`: a well-loved ruler's
///    men fight harder — `1 + (popularity − 50)/50 × bonus`, above 50 only
///    and larger for the side holding the tile ([moraleFactor]);
///  - one shared fortune roll, [0.75, 1.25) vs its mirror.
///
/// Casualties: each side loses its OWN men scaled by the ENEMY's share of
/// the combined strength — `men × enemyEff / (ownEff + enemyEff)`. So two
/// EQUAL-QUALITY units always lose the same absolute number of men — a
/// 1000-stack and a 100-unit both lose ~91 — no matter their sizes; only
/// quality, fortification and Schere-Stein-Papier tilt the trade, never
/// raw headcount. The side ahead on effective strength counts the battle
/// as won. A remnant under 5 men is wiped; if both sides would be wiped
/// the stronger keeps one man, so exactly one side can ever fall.
/// Side A is the MOVER (the unit stepping onto the tile, or landing on
/// it), side B the unit already standing there — every call site passes
/// them that way round, and [moraleFactor] gives B the defender's share.
List<GameEvent> resolveCombat(
    GameState state, int slotA, Troop a, int slotB, Troop b, Rng rng) {
  final int lossesA;
  final int lossesB;
  final bool aWins;
  if (state.isClassic) {
    (lossesA, lossesB) = classicCombatLosses(state, a, b, rng);
    // The original names no winner; for the report the side with fewer
    // losses won, a tie means the defender held.
    aWins = lossesA < a.men && lossesB > lossesA;
  } else {
    (lossesA, lossesB, aWins) = _modernCombat(state, slotA, a, slotB, b, rng);
  }

  final destroyedA = lossesA >= a.men;
  final destroyedB = lossesB >= b.men;
  _applyLosses(state, slotA, a, lossesA);
  _applyLosses(state, slotB, b, lossesB);

  // Running war tally for the end-of-war overview (events are transient);
  // the winner's tally also feeds the war score (`warScoreBattleBonus`).
  final war = state.activeWar;
  if (war != null && war.isParticipant(slotA) && war.isParticipant(slotB)) {
    war.battles++;
    war.attackerMenLost += slotA == war.attackerSlot ? lossesA : lossesB;
    war.defenderMenLost += slotA == war.attackerSlot ? lossesB : lossesA;
    final winnerSlot = aWins ? slotA : slotB;
    winnerSlot == war.attackerSlot
        ? war.attackerBattlesWon++
        : war.defenderBattlesWon++;
  }

  return [
    GameEvent(
      year: state.year,
      slot: slotA,
      type: 'battle',
      // Unit names and losses betray army strength, which outsiders may
      // only learn through spies — so only the two fighting sides see it.
      visibility: EventVisibility.participants,
      participants: [slotA, slotB],
      payload: {
        'attackerUnit': a.name,
        'defenderUnit': b.name,
        'attackerLosses': lossesA,
        'defenderLosses': lossesB,
        'defenderSlot': slotB,
        'attackerWon': aWins,
        'attackerDestroyed': destroyedA,
        'defenderDestroyed': destroyedB,
        'x': b.x,
        'y': b.y,
      },
    ),
  ];
}

/// The modern casualty formula, see [resolveCombat]: losses of A and B and
/// whether A won.
(int, int, bool) _modernCombat(
    GameState state, int slotA, Troop a, int slotB, Troop b, Rng rng) {
  bool fortified(Troop t) => switch (state.map.buildingAt(t.x, t.y)) {
        Building.burg || Building.palast => true,
        _ => false,
      };

  // Fortification bonus of the tile a unit stands on; Artillerie's guns
  // halve the enemy's bonus.
  double fortFactor(Troop t, Troop enemy) {
    final bonus = switch (state.map.buildingAt(t.x, t.y)) {
      Building.burg => 0.15,
      Building.palast => 0.25,
      _ => 0.0,
    };
    return 1 + (enemy.troopClass == TroopClass.artillerie ? bonus / 2 : bonus);
  }

  // Schere-Stein-Papier (×1.15 vs the countered class) plus the ×1.1
  // Artillerie siege bonus against a fortified enemy.
  double attackFactor(Troop t, Troop enemy) {
    const counters = [
      TroopClass.kavallerie, // Infanterie schlägt Kavallerie
      TroopClass.artillerie, // Kavallerie schlägt Artillerie
      TroopClass.infanterie, // Artillerie schlägt Infanterie
    ];
    var factor = counters[t.troopClass] == enemy.troopClass ? 1.15 : 1.0;
    if (t.troopClass == TroopClass.artillerie && fortified(enemy)) {
      factor *= 1.1;
    }
    return factor;
  }

  double cavalryFactor(Troop t, Troop enemy, {required bool defending}) {
    if (t.troopClass != TroopClass.kavallerie) return 1.0;
    if (defending && fortified(t)) return cavalryFortDefenceFactor;
    return fortified(t) || fortified(enemy) ? 1.0 : cavalryOpenFieldFactor;
  }

  final moraleA = moraleFactor(state, slotA, defending: false);
  final moraleB = moraleFactor(state, slotB, defending: true);

  final r = rng.nextReal();
  final fortuneA = 0.75 + r / 2;
  final fortuneB = 1.25 - r / 2;
  final effA = troopStrength(a) *
      fortFactor(a, b) *
      attackFactor(a, b) *
      cavalryFactor(a, b, defending: false) *
      moraleA *
      fortuneA;
  final effB = troopStrength(b) *
      fortFactor(b, a) *
      attackFactor(b, a) *
      cavalryFactor(b, a, defending: true) *
      moraleB *
      fortuneB;
  final aWins = effA >= effB;
  final total = effA + effB;

  // Symmetric strength exchange: each side loses its OWN men scaled by the
  // ENEMY's share of the combined effective strength, so two equal-quality
  // units lose the same absolute number regardless of size (1000 vs 100 →
  // both ~91). No headcount is a factor beyond each unit's own size.
  var lossesA = math.min(a.men, (a.men * effB / total).round());
  var lossesB = math.min(b.men, (b.men * effA / total).round());
  // A remnant under 5 men is wiped — no endless 1-man tail fights.
  if (a.men - lossesA < 5) lossesA = a.men;
  if (b.men - lossesB < 5) lossesB = b.men;
  // Exactly one side can ever be wiped, never both: if both remnants fell,
  // the effectively stronger side keeps one man (the mover/defender callers
  // rely on this to tell annihilation from a held tile).
  if (lossesA >= a.men && lossesB >= b.men) {
    if (aWins) {
      lossesA = a.men - 1;
    } else {
      lossesB = b.men - 1;
    }
  }
  return (lossesA, lossesB, aWins);
}

void _applyLosses(GameState state, int slot, Troop troop, int losses) {
  if (losses <= 0) return;
  final realm = state.realm(slot);
  releaseGarrison(realm, troop.removeMen(losses));
  if (troop.men <= 0) {
    // `movesLeft` is parallel to the troop list — drop the dead unit's
    // entry too, or every later unit would read its neighbor's budget.
    final index = realm.troops.indexOf(troop);
    final moves = state.activeWar?.movesLeft[slot];
    if (moves != null && index >= 0 && index < moves.length) {
      moves.removeAt(index);
    }
    realm.troops.remove(troop);
  }
}

/// §11.4 conquest transfer: the tile changes owner; the winner also takes
/// a treasury and harvest share, doubled on the loser's capital. Town
/// tiles move their town object between the realms.
void transferTile(
    GameState state, int x, int y, int winnerSlot, List<GameEvent> events) {
  final map = state.map;
  final loserSlot = map.ownerAt(x, y);
  if (loserSlot == World.niemand || loserSlot == winnerSlot) return;
  final winner = state.realm(winnerSlot);
  final loser = state.realm(loserSlot);
  final building = map.buildingAt(x, y);

  // Treasury/harvest shares (T1 by building 0..7, T2 by building 0..8).
  const t1 = [0, 0, 1, 2, 3, 5, 6, 3];
  const t2 = [0, 0, 1, 2, 3, 0, 0, 2, 6];
  var sum1 = 0;
  var sum2 = 0;
  for (var i = 0; i < map.terrain.length; i++) {
    if (map.owner[i] != loserSlot) continue;
    final b = map.building[i];
    if (b < t1.length) sum1 += t1[b];
    sum2 += t2[b];
  }
  final isCapital = loser.capitalX == x && loser.capitalY == y;
  final factor = isCapital ? 2 : 1;
  // No share of an EMPTY (or indebted) treasury — the winner must never
  // inherit a share of the loser's DEBT.
  if (sum1 > 0 && building < t1.length && loser.treasury > 0) {
    // Clamp to the loser's purse: a high-value capital tile (factor 2) can
    // compute a share larger than the whole treasury — the winner must
    // never take more money than the loser has, so war can't push a
    // treasury negative.
    final share = math.min(
        loser.treasury, loser.treasury * t1[building] * factor ~/ sum1);
    loser.treasury -= share;
    winner.treasury += share;
  }
  if (sum2 > 0) {
    // Clamp like the treasury share above: a high-value capital tile
    // (factor 2) can compute a share larger than the whole stock, which
    // would drive the loser's harvest negative.
    final grainShare = math.min(
        loser.grainHarvest, loser.grainHarvest * t2[building] * factor ~/ sum2);
    final cattleShare = math.min(loser.livestockHarvest,
        loser.livestockHarvest * t2[building] * factor ~/ sum2);
    loser.grainHarvest -= grainShare;
    loser.livestockHarvest -= cattleShare;
    winner.grainHarvest += grainShare;
    winner.livestockHarvest += cattleShare;
  }

  map.owner[map.index(x, y)] = winnerSlot;
  loser.tileCount[building]--;
  winner.tileCount[building]++;

  final townIndex = loser.towns.indexWhere((t) => t.x == x && t.y == y);
  if (townIndex >= 0) {
    final town = loser.towns.removeAt(townIndex);
    loser.population -= town.population;
    loser.troopCapacity -= town.troopCapacity;
    // The lost garrison leaves the loser's garrison-counted units
    // (`armySize` follows the units by derivation).
    cutGarrisonTroops(loser, town.garrison);
    town.garrison = 0; // the defenders are gone with the realm
    winner.towns.add(town);
    winner.population += town.population;
    winner.troopCapacity += town.troopCapacity;
  }

  // Running war tally for the end-of-war overview.
  final war = state.activeWar;
  if (war != null &&
      war.isParticipant(winnerSlot) &&
      war.isParticipant(loserSlot)) {
    winnerSlot == war.attackerSlot
        ? war.attackerTilesTaken++
        : war.defenderTilesTaken++;
  }

  events.add(GameEvent(
    year: state.year,
    slot: winnerSlot,
    type: 'tileConquered',
    visibility: EventVisibility.public,
    payload: {'x': x, 'y': y, 'building': building, 'from': loserSlot},
  ));
}

/// §12 post-war coercion, checked in order. Convert-or-die and forced
/// marriage exclude each other (religions differ vs. match); Kaiser
/// abdication and the Kurfürst seat strip are independent checks on top.
/// Every applicable option fires, like the original ("prompt per
/// applicable option"). AI victors auto-execute; a human victor gets one
/// `coercion` decision per option (default: apply). A human loser facing
/// convert-or-die gets their own decision; an AI loser flips a coin.
void runCoercion(GameState state, int victorSlot, Person capturedRuler, Rng rng,
    List<GameEvent> events) {
  final victorRealm = state.realm(victorSlot);
  final victor = state.person(victorRealm.rulerId);
  if (victor == null) return;
  final victorReligion = state.dynasty(victor.dynasty).religion;
  final loserDynasty = state.dynasty(capturedRuler.dynasty);

  final options = <String>[];
  if (loserDynasty.religion != victorReligion) {
    options.add('convertOrDie');
  } else if (victor.isMale &&
      victor.spouseId == null &&
      capturedRuler.spouseId == null &&
      victor.gender != capturedRuler.gender &&
      victor.age >= 14 &&
      capturedRuler.age >= 14 &&
      (victor.age - capturedRuler.age).abs() < 10) {
    options.add('forcedMarriage');
  }
  if (state.kaiserId == capturedRuler.id) options.add('abdication');
  if (state.kurfuerstenIds.contains(capturedRuler.id)) {
    options.add('stripSeat');
  }
  if (options.isEmpty) return;

  final humanVictor =
      state.dynasty(victor.dynasty).status == DynastyStatus.human;
  for (final option in options) {
    if (humanVictor) {
      state.pendingDecisions.add(PendingDecision(
        // The victor is part of the id: in the modern rules a defender can
        // be attacked twice a year, so two victors may capture the same
        // ruler while the first prompt is still open. With equal ids the
        // second victor's answer found the first one's decision and was
        // rejected as not theirs.
        id: 'coercion-${capturedRuler.id}-${victor.id}-${state.year}-$option',
        type: 'coercion',
        decidingSlot: victor.dynasty,
        payload: {
          'option': option,
          'victorId': victor.id,
          'capturedRulerId': capturedRuler.id,
        },
      ));
    } else {
      applyCoercion(state, option, victor, capturedRuler, rng, events);
      // An executed ruler (refused conversion) needs no further coercion —
      // succession already cleared their offices.
      if (!state.persons.containsKey(capturedRuler.id)) break;
    }
  }
}

/// Executes a coercion option (§12).
void applyCoercion(GameState state, String option, Person victor,
    Person capturedRuler, Rng rng, List<GameEvent> events) {
  switch (option) {
    case 'convertOrDie':
      final loserDynasty = state.dynasty(capturedRuler.dynasty);
      final victorDynasty = state.dynasty(victor.dynasty);
      // A classic capture has already handed the loser's house to the
      // victor's player: nobody else is left to ask, so it rolls like an AI.
      final victorPlaysLoser = victorDynasty.status == DynastyStatus.human &&
          loserDynasty.humanPlayer == victorDynasty.humanPlayer;
      if (loserDynasty.status == DynastyStatus.human && !victorPlaysLoser) {
        state.pendingDecisions.add(PendingDecision(
          id: 'convert-${capturedRuler.id}-${victor.id}-${state.year}',
          type: 'convertOrDie',
          decidingSlot: capturedRuler.dynasty,
          payload: {
            'capturedRulerId': capturedRuler.id,
            'religion': state.dynasty(victor.dynasty).religion,
          },
        ));
        return;
      }
      applyConvertOrDie(
          state,
          capturedRuler,
          state.dynasty(victor.dynasty).religion,
          rng.nextInt(2) == 0,
          rng,
          events);

    case 'forcedMarriage':
      // The answer may come late: both must still be free to marry.
      if (victor.spouseId != null ||
          capturedRuler.spouseId != null ||
          victor.dynasty == capturedRuler.dynasty ||
          state.dynasty(victor.dynasty).religion !=
              state.dynasty(capturedRuler.dynasty).religion) {
        break;
      }
      dyn.marry(state, victor, capturedRuler, events);
      events.add(GameEvent(
        year: state.year,
        slot: victor.dynasty,
        type: 'forcedMarriage',
        visibility: EventVisibility.public,
        payload: {'victor': victor.name, 'spouse': capturedRuler.name},
      ));

    case 'abdication':
      // A pending decision can outlive the capture (succession or an
      // election may crown someone else first) — only the captured
      // ruler's own crown is forfeit, never a successor's.
      if (state.kaiserId != capturedRuler.id) break;
      state.kaiserId = null;
      endReign(state.kaiserChronicle, capturedRuler.id, state.year);
      events.add(GameEvent(
        year: state.year,
        slot: capturedRuler.dynasty,
        type: 'forcedAbdication',
        visibility: EventVisibility.public,
        payload: {'name': capturedRuler.name},
      ));

    case 'stripSeat':
      state.kurfuerstenIds.remove(capturedRuler.id);
      events.add(GameEvent(
        year: state.year,
        slot: capturedRuler.dynasty,
        type: 'kurfuerstStripped',
        visibility: EventVisibility.public,
        payload: {'name': capturedRuler.name},
      ));
  }
}

/// Resolves the captured ruler's convert-or-die answer (§12.1).
void applyConvertOrDie(GameState state, Person capturedRuler, int religion,
    bool accepts, Rng rng, List<GameEvent> events) {
  final dynasty = state.dynasty(capturedRuler.dynasty);
  if (accepts) {
    dynasty.religion = religion;
    if (religion == Religion.moslemisch) {
      for (final id in List.of(state.kurfuerstenIds)) {
        if (state.persons[id]?.dynasty == dynasty.index) {
          state.kurfuerstenIds.remove(id);
        }
      }
    }
    // Like every other conversion, the dynasty's home realm switches
    // onto the right title ladder (§4/§16.1) and religiously
    // incompatible marriages dissolve (§14.4). Only the HOME slot's
    // ladder switches: the promotion check (§16.2) keys the ladder off
    // the slot dynasty's religion, so an aliased realm (ruled by a
    // member of this dynasty but belonging to an unconverted slot
    // dynasty) must keep its ladder — switching it would strand the
    // title where its own ladder never promotes.
    switchTitleLadder(state.realm(dynasty.index), religion);
    dyn.divorceIncompatibleCouples(state, dynasty.index, events);
    events.add(GameEvent(
      year: state.year,
      slot: dynasty.index,
      type: 'dynastyConverted',
      visibility: EventVisibility.public,
      payload: {'religion': religion},
    ));
  } else {
    events.add(GameEvent(
      year: state.year,
      slot: dynasty.index,
      type: 'execution',
      visibility: EventVisibility.public,
      payload: {'name': capturedRuler.name},
    ));
    dyn.handleDeath(state, capturedRuler, rng, events);
  }
}

/// Whether [slot] stands on the enemy's royal seat with at least one unit
/// AND that seat tile is still enemy-owned (stale capital coordinates of
/// an already-conquered tile never count). The building block of
/// [capitalOccupier]; the war UI uses it to tell a mutual occupation from
/// a one-sided one.
bool holdsEnemyCapital(GameState state, ActiveWar war, int slot) {
  final enemySlot = war.opponentOf(slot);
  final enemy = state.realm(enemySlot);
  return state.map.ownerAt(enemy.capitalX, enemy.capitalY) == enemySlot &&
      state
          .realm(slot)
          .troops
          .any((t) => t.x == enemy.capitalX && t.y == enemy.capitalY);
}

/// The war side holding the enemy's (still enemy-owned) capital tile with
/// at least one unit, or null.
///
/// `[DESIGNED 2026-08-26, user request]` When BOTH sides stand on each
/// other's seat, the side that armed its capture FIRST keeps it
/// (`heldCapitalSlot`) — a counter-occupation cannot steal the capture,
/// only dislodging the occupier from the seat can stop it. Before that
/// (both stepped on in the same round) the higher war score decides, an
/// exact tie going to the attacker, who opened the war.
///
/// The old rule let the higher war score take the occupier role at ANY
/// time: a defender who seized the seat first and held it lost the war to
/// an attacker who simply marched onto their seat in the response round
/// and outscored them — first-come counted for nothing and there is no
/// draw on this path (user report 2026-08-26). Priority for the armed side
/// also keeps the tie-break STABLE across rounds, which `endWarRound`
/// needs: it seals a capture only when the same side occupies at two
/// consecutive round ends, so a criterion that flipped every round (e.g.
/// off the alternating [warRoundOrder]) could never seal. Surfaced to the
/// war UI ("end the round to seal the victory").
int? capitalOccupier(GameState state, ActiveWar war) {
  final attacker = holdsEnemyCapital(state, war, war.attackerSlot);
  final defender = holdsEnemyCapital(state, war, war.defenderSlot);
  if (attacker && defender) {
    // Whoever armed first stays the occupier — and, both still standing,
    // seals at this very round end.
    if (war.heldCapitalSlot == war.attackerSlot ||
        war.heldCapitalSlot == war.defenderSlot) {
      return war.heldCapitalSlot;
    }
    // Nobody armed yet (simultaneous seizure): the war score decides.
    final attackerScore = warScore(state, war.attackerSlot);
    final defenderScore = warScore(state, war.defenderSlot);
    if (attackerScore != defenderScore) {
      return attackerScore > defenderScore
          ? war.attackerSlot
          : war.defenderSlot;
    }
    return war.attackerSlot;
  }
  if (attacker) return war.attackerSlot;
  if (defender) return war.defenderSlot;
  return null;
}

/// Whether [slot] occupies EVERY key point of [enemySlot]: each enemy
/// tile carrying a STRONGHOLD (Stadt, Burg, Palast) — and the enemy seat,
/// whatever stands there — holds at least one of [slot]'s units. Dörfer,
/// Märkte and Häfen are NOT key points (user rule 2026-07-13; they are
/// worth war-score points but need not be garrisoned), nor are fields
/// (Kornfeld/Weide) or bare land. Only this total occupation lets a ruler
/// capture take the WHOLE realm ([_endWarByCapitalOccupation]); a lone
/// capital capture wins on points (claim settlement). A rump state whose
/// only key point is its seat falls with that one tile.
bool occupiesAllKeyPoints(GameState state, int slot, int enemySlot) {
  final map = state.map;
  final troops = state.realm(slot).troops;
  bool occupied(int x, int y) => troops.any((t) => t.x == x && t.y == y);

  final enemy = state.realm(enemySlot);
  if (map.ownerAt(enemy.capitalX, enemy.capitalY) == enemySlot &&
      !occupied(enemy.capitalX, enemy.capitalY)) {
    return false;
  }
  for (var i = 0; i < map.terrain.length; i++) {
    if (map.owner[i] != enemySlot) continue;
    if (!Building.isSeat(map.building[i])) continue;
    if (!occupied(i % map.width, i ~/ map.width)) return false;
  }
  return true;
}

/// The share band a settlement claim is capped to (see [_cappedClaim]),
/// rolled per war end. (Briefly lowered to 25–45 % on 2026-08-08 to slow
/// conquest down; reverted the same day — the pace of a game is regulated
/// through the INTERNAL cost of warring, not by making won wars pay less.)
const int warClaimShareMin = 50;
const int warClaimShareMax = 80;

/// Total settlement worth below which a loser is annexed WHOLE
/// ([_cappedClaim]) — less than a single Burg.
const int smallRealmValue = 5000;

/// The settlement claim is capped at a share of the loser's total
/// territory settlement value. War scores grow with army strength
/// squared, so any sizeable army's claim used to dwarf the loser's whole
/// realm — the winner could annex every reachable tile and the cash
/// remainder bankrupted the loser on top. With the cap, one lost war
/// never costs the whole realm (the last tile is never affordable), so
/// a losing party is never erased by a single war.
///
/// The cap share is ROLLED per war end ([warClaimShareMin] …
/// [warClaimShareMax] %, rather than a flat share, which made every victory
/// against a similar-sized realm pay out the same, predictable claim).
///
/// SMALL REALMS: the cap only shields sizeable realms. A loser worth less
/// than [smallRealmValue] all told is taken WHOLE once its seat has fallen,
/// so a tiny rump state can always be finished off. On points
/// ([onPoints], a winter end) the lead still has to pay for every tile:
/// a narrow win must not swallow a realm.
///
/// FLOOR: above that, a clear victory can still always claim at least the
/// single cheapest loser tile bordering the winner. Against a realm ground
/// down to a few cheap fragments the capped share of the remaining value can
/// fall BELOW the cheapest tile, so the winner could take nothing of what
/// they fought for. The floor fixes that; the cap still keeps a sizeable
/// realm from being swallowed whole in one war.
int _cappedClaim(
    GameState state, int winnerSlot, int loserSlot, int claim, Rng rng,
    {bool onPoints = false}) {
  final map = state.map;
  var total = 0;
  for (var i = 0; i < map.terrain.length; i++) {
    if (map.owner[i] == loserSlot) {
      total += settlementTileValue(state, map.building[i]);
    }
  }
  // A small realm — worth less than [smallRealmValue] all told — can be
  // taken WHOLE: the anti-swallow cap only shields sizeable realms.
  if (total < smallRealmValue) {
    return onPoints ? math.min(claim, total) : total;
  }
  final sharePercent =
      warClaimShareMin + rng.nextInt(warClaimShareMax - warClaimShareMin + 1);
  final capped = math.min(claim, total * sharePercent ~/ 100);
  final cheapestBorder =
      _cheapestBorderingLoserTile(state, winnerSlot, loserSlot);
  // The floor only restores what the anti-swallow CAP took away: a war
  // score that already earned the cheapest bordering tile stays claimable.
  // It must never lift a marginal score (e.g. 50) up to an expensive lone
  // border tile — the leftover claim is also payable in cash, so that
  // would extract 100× the earned score from the loser's treasury.
  if (cheapestBorder != null &&
      capped < cheapestBorder &&
      claim >= cheapestBorder) {
    return cheapestBorder;
  }
  return capped;
}

/// The lowest [settlementTileValue] among the loser's tiles that border the
/// winner's land (the only tiles the settlement can ever annex), or null
/// when the loser holds no bordering tile. Used to floor the war claim so a
/// victory is never too small to take a single remaining part.
int? _cheapestBorderingLoserTile(
    GameState state, int winnerSlot, int loserSlot) {
  final map = state.map;
  int? cheapest;
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      if (map.ownerAt(x, y) != loserSlot) continue;
      if (!map.bordersSlot(x, y, winnerSlot)) continue;
      final value = settlementTileValue(state, map.buildingAt(x, y));
      if (cheapest == null || value < cheapest) cheapest = value;
    }
  }
  return cheapest;
}

/// Ruler capture, resolved at ROUND END (§11.2): the captor holds the
/// enemy capital when the round ends. The captured ruler is coerced (§12).
/// The victory's SCOPE follows the occupation (user rule 2026-07-13):
///  - The captor occupies EVERY key point of the loser at that moment
///    ([occupiesAllKeyPoints]: all Stadt/Burg/Palast tiles, seat included
///    — several armies at work) → the loser's ENTIRE territory is annexed
///    into the captor's own realm, tile by tile through the §11.4 conquest
///    transfer — no claim settlement, no §19 ruler aliasing. The loser is
///    landless afterwards and the slot is vacated ([checkLandLoss]).
///  - Only the capital is held → the war is won on points: the captor
///    SELECTS loser tiles in the claim settlement, against a claim of
///    their war score (which includes the +3,000 capital bonus; capped —
///    see [_cappedClaim], but always at least the capital tile).
void _endWarByCapitalOccupation(
    GameState state, int captorSlot, Rng rng, List<GameEvent> events) {
  final war = state.activeWar!;
  final loserSlot = war.opponentOf(captorSlot);
  final loser = state.realm(loserSlot);
  final captor = state.realm(captorSlot);
  final capturedRuler = state.person(loser.rulerId);

  events.add(GameEvent(
    year: state.year,
    slot: captorSlot,
    type: 'rulerCaptured',
    visibility: EventVisibility.public,
    payload: {
      'loserSlot': loserSlot,
      'ruler': capturedRuler?.name,
      'loserHuman': state.dynasty(loserSlot).status == DynastyStatus.human,
    },
  ));

  if (occupiesAllKeyPoints(state, captorSlot, loserSlot)) {
    // Total conquest (user rule 2026-07-13, replaces the §19 slot aliasing
    // of 2026-07-10): the loser's whole territory joins the WINNER'S realm
    // — the winner never "inherits" the loser's slot as a second realm to
    // play. Every tile moves through the §11.4 conquest transfer (towns,
    // population, treasury/harvest shares included); the per-tile
    // `tileConquered` events are discarded — the `warWon (conquered)`
    // event tells the story without ~50 feed lines of noise.
    final loserWasHuman =
        state.dynasty(loserSlot).status == DynastyStatus.human;
    final map = state.map;
    final discard = <GameEvent>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.ownerAt(x, y) == loserSlot) {
          transferTile(state, x, y, captorSlot, discard);
        }
      }
    }
    // Land, towns and shares moved above; the leftover treasury and
    // harvest stock follow the conquered realm too. Debt is never
    // inherited (matches transferTile's rule).
    if (loser.treasury > 0) {
      captor.treasury += loser.treasury;
      loser.treasury = 0;
    }
    if (loser.grainHarvest > 0) {
      captor.grainHarvest += loser.grainHarvest;
      loser.grainHarvest = 0;
    }
    if (loser.livestockHarvest > 0) {
      captor.livestockHarvest += loser.livestockHarvest;
      loser.livestockHarvest = 0;
    }

    // Emitted AFTER the transfers so the summary's tile tally includes
    // the annexation sweep.
    events.add(GameEvent(
      year: state.year,
      slot: captorSlot,
      type: 'warWon',
      visibility: EventVisibility.public,
      payload: {
        'conquered': true,
        'loserSlot': loserSlot,
        'summary': war.summary(),
      },
    ));

    // The teardown vacates the landless loser (public `realmOverrun`
    // popup, checkLandLoss). The defeat reason is refined to
    // 'rulerCaptured' AFTER it (checkLandLoss stamps the generic
    // 'realmOverrun') — the ruler's capture is what actually fell the realm.
    _returnTroops(state, war, rng, events);
    _clearWar(state, war);
    if (loserWasHuman) state.humanLossReason = 'rulerCaptured';

    // The war state is gone before the coercion decisions land so their
    // prompts resolve outside any war screen. The Kurfürst strip already
    // happened in checkLandLoss, so only convert-or-die, forced marriage
    // and a Kaiser's abdication remain relevant here.
    if (capturedRuler != null) {
      runCoercion(state, captorSlot, capturedRuler, rng, events);
    }
    _surfaceMidTurnWin(state, captorSlot, events);
    return;
  }

  // The claim covers at least the loser's capital tile (overriding the
  // anti-swallow cap if needed): the captor held that very tile to win —
  // a quick war against a depleted enemy yields a tiny war score, and
  // the winner could otherwise never take the seat they conquered.
  final claim = math.max(
      _cappedClaim(
          state, captorSlot, loserSlot, warScore(state, captorSlot), rng),
      settlementTileValue(
          state, state.map.buildingAt(loser.capitalX, loser.capitalY)));
  events.add(GameEvent(
    year: state.year,
    slot: captorSlot,
    type: 'warWon',
    visibility: EventVisibility.public,
    payload: {
      'claim': claim,
      'loserSlot': loserSlot,
      'summary': war.summary(),
    },
  ));

  war.phase = WarPhase.settlement;
  war.winnerSlot = captorSlot;
  war.remainingClaim = claim;
  war.actingSlot = captorSlot; // the settlement awaits the winner

  if (capturedRuler != null) {
    runCoercion(state, captorSlot, capturedRuler, rng, events);
  }
  if (!warSideIsHuman(state, war, captorSlot)) {
    autoSettleClaim(state, rng, events);
  }
}

/// Advances a war round (§11.2): applies the AI peace placeholders,
/// checks mutual peace and winter, and otherwise rolls the next round.
/// (AI unit movement is NOT part of this function — drivers must go
/// through `endWarRoundFor`/`endWarRoundWithAi` in ai_turn.dart, which
/// run `runAiWarMovement` for the AI sides first.)
///
/// Before anything else, a side holding the enemy capital across TWO
/// consecutive round ends — i.e. through the opponent's full response
/// round — wins the war right here ([_endWarByCapitalOccupation]). The
/// first round end only ARMS the capture (`war.heldCapitalSlot`, public
/// `capitalHeld` event); an opponent with no troops left cannot respond,
/// so the capture resolves immediately. The response that counts is
/// RETAKING the seat: marching onto the armed side's own seat in return
/// does not unseat them ([capitalOccupier] keeps the side that armed
/// first), it only means both rulers fall on the same round end — the
/// first occupier's.
void endWarRound(GameState state, Rng rng, List<GameEvent> events) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.rounds) return;

  // Both seats were repaired at startWar and nothing mid-war can strip a
  // seat tile (transfers only happen at settlement; plunder never touches
  // Stadt/Burg/Palast ownership), so the occupation check below always
  // finds two valid seats — no per-round re-repair needed.
  // Classic captures resolve on arrival ([captureRulerOnArrival]); a unit
  // can only stand here already when plunder moved the seat under it.
  if (state.isClassic) {
    for (final slot in warRoundOrder(war, ruleset: state.ruleset)) {
      if (!holdsEnemyCapital(state, war, slot)) continue;
      final enemy = state.realm(war.opponentOf(slot));
      captureRulerOnArrival(
          state, slot, enemy.capitalX, enemy.capitalY, rng, events);
      return;
    }
  }
  final captor = state.isClassic ? null : capitalOccupier(state, war);
  if (captor != null &&
      (captor == war.heldCapitalSlot ||
          state.realm(war.opponentOf(captor)).troops.isEmpty)) {
    _endWarByCapitalOccupation(state, captor, rng, events);
    return;
  }
  if (captor != null && captor != war.heldCapitalSlot) {
    events.add(GameEvent(
      year: state.year,
      slot: captor,
      type: 'capitalHeld',
      visibility: EventVisibility.public,
      payload: {'loserSlot': war.opponentOf(captor)},
    ));
  }
  war.heldCapitalSlot = captor;

  // AI peace decisions (§11.2, incl. the original's dead-check quirk: an
  // AI attacker wants peace as soon as its units are back on/at their
  // pre-war spots). Delegated human sides negotiate like AI sides.
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    if (warSideIsHuman(state, war, slot)) continue;
    war.setWantsPeace(slot, _aiWantsPeace(state, war, slot));
  }

  // Winter fires when the 20th round ENDS (`round` is 0-based, so >= 19).
  // The war UI counts "Runde X/20", so the end must land on round 20, not
  // one round later.
  final winterReached = war.round >= 19;
  // Mutual peace takes precedence over winter: a peace BOTH sides agreed
  // to on the last round is still the negotiated white peace they were
  // promised (status quo ante) — not winter's score arbitration.
  final peace = war.attackerWantsPeace && war.defenderWantsPeace;
  // Classic: even an agreed peace is settled on points (§11.2).
  if (peace && state.isClassic) {
    resolveWarEnd(state, rng, events);
    return;
  }
  if (peace) {
    events.add(GameEvent(
      year: state.year,
      slot: 0,
      type: 'peaceAgreed',
      visibility: EventVisibility.public,
      participants: [war.attackerSlot, war.defenderSlot],
      payload: {'summary': war.summary()},
    ));
    _returnTroops(state, war, rng, events);
    _clearWar(state, war);
    return;
  }
  if (!winterReached) {
    // The wish resets with the round, so without this line a refused offer
    // just vanished and the player never learned the computer said no.
    for (final slot in [war.attackerSlot, war.defenderSlot]) {
      final enemy = war.opponentOf(slot);
      if (!war.wantsPeace(slot) ||
          war.wantsPeace(enemy) ||
          warSideIsHuman(state, war, enemy)) {
        continue;
      }
      events.add(GameEvent(
        year: state.year,
        slot: enemy,
        type: 'peaceDeclined',
        visibility: EventVisibility.participants,
        participants: [slot],
        payload: {'to': slot},
      ));
    }
  }
  if (winterReached) {
    events.add(GameEvent(
      year: state.year,
      slot: 0,
      type: 'winterEndsWar',
      visibility: EventVisibility.public,
      payload: {
        'attackerSlot': war.attackerSlot,
        'defenderSlot': war.defenderSlot,
      },
    ));
    resolveWarEnd(state, rng, events);
    return;
  }

  war.round++;
  war.steps.removeWhere((s) => s.round < war.round - 1);
  war.peaceWishedLastRound
    ..clear()
    ..addAll([
      for (final slot in [war.attackerSlot, war.defenderSlot])
        if (war.wantsPeace(slot)) slot,
    ]);
  war.attackerWantsPeace = false;
  war.defenderWantsPeace = false;
  // §11.5: every army may plunder once per round — new round, new budget.
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    for (final troop in state.realm(slot).troops) {
      troop.plunderedThisRound = false;
    }
  }
  war.actingSlot = _firstHumanSide(state, war);
  war.roundHandedOver = false;
  _rollWarMoves(state, war, rng);
}

/// Pairs each troop with its snapshot: by STABLE UNIT ID first (the
/// identity that survives every list reshape), by name for legacy
/// snapshots without ids (pre-id saves, hand-built test units — names
/// repeat, so each snapshot is claimed at most once, in list order).
/// Entries are null for troops without a snapshot.
List<UnitSnapshot?> matchedSnapshots(
    List<Troop> troops, List<UnitSnapshot> snapshots) {
  final used = List<bool>.filled(snapshots.length, false);
  final result = List<UnitSnapshot?>.filled(troops.length, null);
  // Pass 1: stable ids.
  for (var t = 0; t < troops.length; t++) {
    final id = troops[t].id;
    if (id == 0) continue;
    for (var i = 0; i < snapshots.length; i++) {
      if (!used[i] && snapshots[i].unitId == id) {
        used[i] = true;
        result[t] = snapshots[i];
        break;
      }
    }
  }
  // Pass 2: legacy name matching for whatever has no id pairing.
  for (var t = 0; t < troops.length; t++) {
    if (result[t] != null) continue;
    for (var i = 0; i < snapshots.length; i++) {
      if (!used[i] &&
          snapshots[i].unitId == 0 &&
          snapshots[i].name == troops[t].name) {
        used[i] = true;
        result[t] = snapshots[i];
        break;
      }
    }
  }
  return result;
}

/// Whether [slot]'s AI would currently agree to peace (§11.2 AI peace
/// rules). Surfaced to the war UI so a human knows that wishing for
/// peace and ending the round would actually end the war.
bool aiWouldAcceptPeace(GameState state, int slot) {
  final war = state.activeWar;
  if (war == null || !war.isParticipant(slot)) return false;
  return _aiWantsPeace(state, war, slot);
}

bool _aiWantsPeace(GameState state, ActiveWar war, int slot) {
  final realm = state.realm(slot);
  final snapshots = war.snapshots[slot] ?? const [];
  // Home test: every unit stands on ITS OWN snapshotted pre-war position —
  // paired by stable unit id ([matchedSnapshots]; legacy snapshots without
  // ids pair by name).
  final matched = matchedSnapshots(realm.troops, snapshots);
  var allHome = true;
  for (var i = 0; i < realm.troops.length; i++) {
    final snapshot = matched[i];
    if (snapshot == null ||
        snapshot.x != realm.troops[i].x ||
        snapshot.y != realm.troops[i].y) {
      allHome = false;
      break;
    }
  }
  if (slot == war.attackerSlot) return allHome;

  // AI defender: home AND the war is decided.
  final attacker = state.realm(war.attackerSlot);
  final decidedScore =
      state.isClassic ? classicWarDecidedScore : warDecidedScore;
  final decided = warScore(state, war.attackerSlot) >= decidedScore ||
      realm.troops.length > 2 * attacker.troops.length ||
      attacker.troops.isEmpty;
  return allHome && decided;
}

/// War-score bonus per battle won (2026-07-19): ten won battles weigh
/// like an occupied Markt (2,500) — fighting well counts, but holding
/// valuable ground counts more.
const int warScoreBattleBonus = 250;

/// War-score bonus for standing on the enemy capital (§11.2, unchanged).
const int warScoreCapitalBonus = 3000;

/// War score at which an AI defender treats the war as decided against it
/// and will accept peace (2026-07-20). Calibrated to the reworked
/// [warScore] scale — a held village (`Building.value` Dorf = 1000), a
/// couple of occupied fields plus a won battle, or two won battles. The
/// old gate was a hardcoded `>= 1000` that predated the score rework (when
/// scores ran two orders of magnitude larger) and effectively never
/// tripped afterwards, so AI defenders stopped conceding lost wars.
const int warDecidedScore = 500;

/// §11.2 war score for a side, `[REWORKED 2026-07-19, user-designed]`:
/// "you get what you hold" — Σ `Building.value` over the DISTINCT enemy
/// tiles occupied by own units (a stack counts its tile once), plus
/// [warScoreCapitalBonus] for the enemy capital and [warScoreBattleBonus]
/// per battle won. The old formula multiplied average and unit strength
/// into the tile value — quadratic in army strength, so a big army was
/// rewarded twice (it wins the battles AND outscores per tile) and a
/// doomstack parked on one Kornfeld could outscore real conquest. Strength
/// now decides battles only; the score is denominated directly in tile
/// worth, so a claim reads as "what the winner actually held".
int warScore(GameState state, int slot) {
  final war = state.activeWar;
  if (war == null) return 0;
  final enemySlot = war.opponentOf(slot);
  if (state.isClassic) return classicWarScore(state, slot, enemySlot);
  final realm = state.realm(slot);
  final enemy = state.realm(enemySlot);

  // A side with no troops left holds no ground and cannot fight on: its war
  // is lost regardless of battles won earlier, so it scores nothing (it must
  // never win the winter arbitration off stale battle bonuses).
  if (realm.troops.isEmpty) return 0;

  var score = war.battlesWonBy(slot) * warScoreBattleBonus;
  final occupied = <int>{};
  for (final troop in realm.troops) {
    if (state.map.ownerAt(troop.x, troop.y) != enemySlot) continue;
    // Only held LAND counts. A unit parked on an enemy Hafen's water tile
    // (reachable in one step via the enemy-harbor embark rule) is squatting
    // at sea, not holding ground — it must not score the harbor's value.
    if (!state.map.isLandAt(troop.x, troop.y)) continue;
    if (!occupied.add(state.map.index(troop.x, troop.y))) continue;
    score += Building.value[state.map.buildingAt(troop.x, troop.y)];
    if (troop.x == enemy.capitalX && troop.y == enemy.capitalY) {
      score += warScoreCapitalBonus;
    }
  }
  return score;
}

/// End-of-war resolution for winter endings (§11.2): the leading side
/// wins and opens the claim settlement (interactive for humans,
/// automatic for AI); equal scores end in a draw.
void resolveWarEnd(GameState state, Rng rng, List<GameEvent> events) {
  final war = state.activeWar!;
  final scoreAttacker = warScore(state, war.attackerSlot);
  final scoreDefender = warScore(state, war.defenderSlot);

  if (scoreAttacker == scoreDefender) {
    events.add(GameEvent(
      year: state.year,
      slot: 0,
      type: 'warDraw',
      visibility: EventVisibility.public,
      payload: {'summary': war.summary()},
    ));
    _returnTroops(state, war, rng, events);
    _clearWar(state, war);
    return;
  }

  final winnerSlot =
      scoreAttacker > scoreDefender ? war.attackerSlot : war.defenderSlot;
  final loserSlot = war.opponentOf(winnerSlot);
  // `[DESIGNED 2026-12-23, user request]` The winner claims the LEAD, not the
  // whole score: a narrow win brings little, and the loser's own gains count.
  // A captured seat still claims the full score ([_endWarByCapitalOccupation]).
  final claim = state.isClassic
      ? math.max(scoreAttacker, scoreDefender)
      : _cappedClaim(state, winnerSlot, loserSlot,
          (scoreAttacker - scoreDefender).abs(), rng,
          onPoints: true);

  events.add(GameEvent(
    year: state.year,
    slot: winnerSlot,
    type: 'warWon',
    visibility: EventVisibility.public,
    payload: {
      'claim': claim,
      'loserSlot': loserSlot,
      'summary': war.summary(),
    },
  ));

  if (state.isClassic && _isClassicDecisive(state, loserSlot, claim)) {
    for (final troop in state.realm(winnerSlot).troops) {
      if (state.map.ownerAt(troop.x, troop.y) == loserSlot) {
        transferTile(state, troop.x, troop.y, winnerSlot, events);
      }
    }
    ensureRealmSeat(state, loserSlot, rng, events);
    _returnTroops(state, war, rng, events);
    _clearWar(state, war);
    _surfaceMidTurnWin(state, winnerSlot, events);
    return;
  }

  // Victory → claim settlement: the winner chooses which tiles to take
  // (humans tap, AIs auto-settle).
  war.phase = WarPhase.settlement;
  war.winnerSlot = winnerSlot;
  war.remainingClaim = claim;
  war.actingSlot = winnerSlot; // the settlement awaits the winner
  if (!warSideIsHuman(state, war, winnerSlot)) {
    autoSettleClaim(state, rng, events);
  }
}

/// Classic decisive victory (§11.2): the claim reaches the share of the
/// loser's territory value that converts every occupied tile.
bool _isClassicDecisive(GameState state, int loserSlot, int claim) {
  var value = 0;
  for (var i = 0; i < state.map.owner.length; i++) {
    if (state.map.owner[i] == loserSlot) {
      value += Building.value[state.map.building[i]];
    }
  }
  return claim >= (value * classicDecisiveShare).round();
}

/// Classic ruler capture (§11.2): a unit of [captorSlot] that reaches the
/// enemy capital ([x],[y]) ends the war at once. The captor takes over the
/// loser's whole slot (§19 aliasing), then coercion follows (§12). No-op in
/// the modern rules and on any other tile.
void captureRulerOnArrival(GameState state, int captorSlot, int x, int y,
    Rng rng, List<GameEvent> events) {
  final war = state.activeWar;
  if (!state.isClassic || war == null) return;
  final loserSlot = war.opponentOf(captorSlot);
  final loser = state.realm(loserSlot);
  if (x != loser.capitalX ||
      y != loser.capitalY ||
      state.map.ownerAt(x, y) != loserSlot) {
    return;
  }
  final capturedRuler = state.person(loser.rulerId);
  final loserWasHuman = state.dynasty(loserSlot).status == DynastyStatus.human;
  events.add(GameEvent(
    year: state.year,
    slot: captorSlot,
    type: 'rulerCaptured',
    visibility: EventVisibility.public,
    payload: {
      'loserSlot': loserSlot,
      'ruler': capturedRuler?.name,
      'loserHuman': loserWasHuman,
    },
  ));
  events.add(GameEvent(
    year: state.year,
    slot: captorSlot,
    type: 'warWon',
    visibility: EventVisibility.public,
    payload: {
      'conquered': true,
      'loserSlot': loserSlot,
      'summary': war.summary(),
    },
  ));

  loser.rulerId = state.realm(captorSlot).rulerId;
  dyn.alignSlotControl(state, loserSlot, loser.rulerId);
  regenderTitle(state, loser);
  // After the control flip, which would record 'realmInherited'.
  if (loserWasHuman) state.humanLossReason = 'rulerCaptured';
  // §17.2: a ruler without land loses the elector's seat.
  if (capturedRuler != null &&
      !state.realms.any((r) => r.rulerId == capturedRuler.id)) {
    state.kurfuerstenIds.remove(capturedRuler.id);
  }
  _returnTroops(state, war, rng, events);
  _clearWar(state, war);
  if (capturedRuler != null) {
    runCoercion(state, captorSlot, capturedRuler, rng, events);
  }
  _surfaceMidTurnWin(state, captorSlot, events);
}

/// What a loser tile costs against the settlement claim. Bare land
/// (building value 0) costs 100 T like a Kornfeld — were it free, any
/// limited victory could strip the loser of every reachable empty tile
/// without spending the claim.
int settlementTileValue(GameState state, int building) {
  final value = Building.value[building];
  if (value == 0 && !state.isClassic) return 100;
  return value;
}

/// Auto-annex pass over the open settlement, `[REWORKED 2026-07-19, user
/// request]`: a WAVE from the winner's border. The loser tiles adjacent
/// to the winner's land are seeded in reading order (top-left → bottom-
/// right), then processed breadth-first — every annexed tile extends the
/// wave to its loser-owned neighbors, so a PARTIAL claim grows one
/// compact, connected area from the border instead of scattering (the
/// old pass re-scanned the whole map in index order after each annex).
/// An unaffordable tile simply stops the wave there: the tiles behind it
/// are unreachable anyway (annexes must border winner land), and the
/// claim only shrinks, so a skipped tile can never become affordable
/// later. Shared by the AI auto-settle and the client's auto-annex
/// button ("Ganzes Land übernehmen" / "Auto-Annexion",
/// `SettlementTakeAll`).
void annexAffordableTiles(GameState state, List<GameEvent> events) {
  final war = state.activeWar!;
  final winnerSlot = war.winnerSlot!;
  final loserSlot = war.opponentOf(winnerSlot);
  final map = state.map;

  final queued = List<bool>.filled(map.terrain.length, false);
  final queue = <int>[];
  // Seed: every loser tile on the winner's border, in reading order.
  for (var i = 0; i < map.terrain.length; i++) {
    if (map.owner[i] != loserSlot) continue;
    if (map.bordersSlot(i % map.width, i ~/ map.width, winnerSlot)) {
      queued[i] = true;
      queue.add(i);
    }
  }
  for (var head = 0; head < queue.length; head++) {
    final i = queue[head];
    final x = i % map.width;
    final y = i ~/ map.width;
    final value = settlementTileValue(state, map.building[i]);
    if (value > war.remainingClaim) continue; // the wave breaks here
    transferTile(state, x, y, winnerSlot, events);
    war.remainingClaim -= value;
    // The annexed tile carries the wave to its loser-owned neighbors —
    // enqueued only now, so they are guaranteed to border winner land.
    for (final (nx, ny) in map.neighborsOf(x, y)) {
      final ni = map.index(nx, ny);
      if (!queued[ni] && map.owner[ni] == loserSlot) {
        queued[ni] = true;
        queue.add(ni);
      }
    }
  }
}

/// Plans which of [selected] loser tiles the winner would annex in the open
/// settlement — [annexAffordableTiles]' border-outward wave restricted to
/// the selected set, as a DRY RUN (state is never mutated). Returns the
/// tiles in a valid annex ORDER (each one borders winner land at its turn),
/// affordable within the remaining claim; selected tiles that are
/// unreachable from the winner's border (reachable only through
/// non-selected tiles) or unaffordable are left out. Drives the client's
/// drag-select-to-annex: the returned list is exactly what a
/// `SettlementAnnexMany` of it will annex — valid, ordered, best-effort.
List<({int x, int y})> planSettlementAnnexSelection(
    GameState state, Iterable<int> selected) {
  final war = state.activeWar;
  if (war == null ||
      war.phase != WarPhase.settlement ||
      war.winnerSlot == null) {
    return const [];
  }
  final winnerSlot = war.winnerSlot!;
  final loserSlot = war.opponentOf(winnerSlot);
  final map = state.map;
  // Only the loser's own tiles can ever be annexed — drop anything else.
  final sel = <int>{
    for (final i in selected)
      if (i >= 0 && i < map.terrain.length && map.owner[i] == loserSlot) i,
  };
  if (sel.isEmpty) return const [];

  // Virtual ownership: the wave grows the winner's border as it annexes,
  // without touching real state (this is a preview + order planner).
  final owner = List<int>.of(map.owner);
  bool bordersWinner(int i) {
    for (final (nx, ny) in map.neighborsOf(i % map.width, i ~/ map.width)) {
      if (owner[map.index(nx, ny)] == winnerSlot) return true;
    }
    return false;
  }

  var claim = war.remainingClaim;
  final planned = <({int x, int y})>[];
  final queued = <int>{};
  final queue = <int>[];
  // Seed: selected tiles already bordering the winner, in reading order.
  for (final i in sel.toList()..sort()) {
    if (bordersWinner(i)) {
      queued.add(i);
      queue.add(i);
    }
  }
  for (var head = 0; head < queue.length; head++) {
    final i = queue[head];
    final value = settlementTileValue(state, map.building[i]);
    if (value > claim) continue; // unaffordable — the wave breaks here
    claim -= value;
    owner[i] = winnerSlot;
    planned.add((x: i % map.width, y: i ~/ map.width));
    // The annexed tile carries the wave to its selected loser-owned
    // neighbors — enqueued only now, so they now border winner land.
    for (final (nx, ny) in map.neighborsOf(i % map.width, i ~/ map.width)) {
      final ni = map.index(nx, ny);
      if (!queued.contains(ni) && sel.contains(ni)) {
        queued.add(ni);
        queue.add(ni);
      }
    }
  }
  return planned;
}

/// §11.2 claim settlement, AI path `[APPROX]`: greedily annex affordable
/// loser tiles adjacent to own land, then take the remainder in cash.
void autoSettleClaim(GameState state, Rng rng, List<GameEvent> events) {
  annexAffordableTiles(state, events);
  finishSettlement(state, rng, events);
}

/// Ends the settlement ("F" — fertig): the unspent claim converts 1:1 into
/// Taler from the loser's treasury — but capped at what the loser actually
/// owns. War must never drive a treasury negative: a bankrupt loser would
/// otherwise be soft-locked out of paying for anything afterwards (e.g. an
/// election bribe prompt) and could lose far more than they ever had.
void finishSettlement(GameState state, Rng rng, List<GameEvent> events) {
  final war = state.activeWar!;
  final winnerSlot = war.winnerSlot!;
  final loserSlot = war.opponentOf(winnerSlot);
  if (war.remainingClaim > 0) {
    final loser = state.realm(loserSlot);
    // Classic: the payment may push the loser into debt.
    final paid = state.isClassic
        ? war.remainingClaim
        : math.max(0, math.min(war.remainingClaim, loser.treasury));
    loser.treasury -= paid;
    state.realm(winnerSlot).treasury += paid;
    events.add(GameEvent(
      year: state.year,
      slot: winnerSlot,
      type: 'claimPaidOut',
      visibility: EventVisibility.public,
      payload: {'amount': paid, 'from': loserSlot},
    ));
  }
  // The settlement routinely annexes the loser's capital tile (a capital
  // occupation even forces it into the claim). Repair the seat NOW, not at
  // the next year start: the map flag stays correct and a follow-up war
  // the same year finds a valid seat. A human loser with a choice of tiles
  // may still move it (relocateCapital decision).
  ensureRealmSeat(state, loserSlot, rng, events);
  // Teardown: troops return home (annexed snapshot tiles fall back to
  // owned ground) and a landless loser is vacated.
  _returnTroops(state, war, rng, events);
  _clearWar(state, war);
  _surfaceMidTurnWin(state, winnerSlot, events);
}

/// A war that overruns the last rival leaves the winner as sole ruler.
/// Surface the victory the instant the enemy's land is gone — for a HUMAN
/// winner, so the popup appears right after the war instead of only at
/// their next "Zug beenden". AI-vs-AI victories resolve at the normal
/// end-of-turn win check (completeTurn); a war can only ever annex tiles
/// here (settlement or total conquest), so these are the mid-turn paths
/// that can produce a sole ruler.
void _surfaceMidTurnWin(
    GameState state, int winnerSlot, List<GameEvent> events) {
  if (state.dynasty(winnerSlot).status == DynastyStatus.human &&
      !state.events.any((e) => e.type == 'gameWon') &&
      !events.any((e) => e.type == 'gameWon')) {
    final champion = checkWinCondition(state);
    if (champion != null) {
      events.add(GameEvent(
        year: state.year,
        slot: champion,
        type: 'gameWon',
        visibility: EventVisibility.public,
      ));
    }
  }
}

/// War teardown, run exactly once by every war-ending path (peace, draw,
/// winter settlement, total conquest): every surviving unit returns to its
/// snapshotted pre-war position (§11.2) — clamped to still-owned ground,
/// since a snapshot tile may have been annexed in the settlement — and a
/// landless side is vacated ([checkLandLoss]; since 2026-07-19 plunder
/// only devastates fields instead of erasing them, so mid-war land loss
/// can no longer happen — the check still guards the settlement paths).
void _returnTroops(
    GameState state, ActiveWar war, Rng rng, List<GameEvent> events) {
  final map = state.map;
  for (final slot in [war.attackerSlot, war.defenderSlot]) {
    final realm = state.realm(slot);
    final snapshots = war.snapshots[slot] ?? const [];
    final matched = matchedSnapshots(realm.troops, snapshots);
    int? homeX, homeY; // lazily resolved fallback for lost snapshot tiles
    for (var i = 0; i < realm.troops.length; i++) {
      final snapshot = matched[i];
      final x = snapshot?.x ?? realm.troops[i].x;
      final y = snapshot?.y ?? realm.troops[i].y;
      if (map.ownerAt(x, y) == realm.slot) {
        realm.troops[i].x = x;
        realm.troops[i].y = y;
        continue;
      }
      // Home base gone: the capital, or the first owned tile when the
      // capital itself was lost. A landless realm keeps positions as they
      // are — checkLandLoss below clears its troops anyway.
      if (homeX == null) {
        if (map.ownerAt(realm.capitalX, realm.capitalY) == realm.slot) {
          homeX = realm.capitalX;
          homeY = realm.capitalY;
        } else {
          outer:
          for (var y = 0; y < map.height; y++) {
            for (var x = 0; x < map.width; x++) {
              if (map.ownerAt(x, y) == realm.slot) {
                homeX = x;
                homeY = y;
                break outer;
              }
            }
          }
        }
        if (homeX == null) break;
      }
      realm.troops[i].x = homeX;
      realm.troops[i].y = homeY!;
    }
    checkLandLoss(state, realm, events);
    // After the land check: a realm that just fell has no camp to report.
    final sentHome = state.isClassic ? 0 : breakUpFieldCamp(realm, rng);
    if (sentHome > 0) {
      events.add(GameEvent(
        year: state.year,
        slot: slot,
        type: 'fieldCampBrokenUp',
        visibility: EventVisibility.owner,
        payload: {'men': sentHome},
      ));
    }
  }
  state.rebuildTroopMarkers();
}

/// A ruler who lost all land loses any Kurfürst seat (§17.2). Losing the
/// LAST tile also emits a public `realmOverrun` event — both war sides
/// get an explicit "everything was won/lost" popup in the client instead
/// of having to read it off the map.
///
/// The loser's realm is eliminated: `rulerId` set to null so the slot is
/// vacant and no longer participates in turns or the win-condition check.
/// Without this a "zombie realm" with no tiles stays in the turn order;
/// when the human player's own ruler later dies with no heirs, the only
/// surviving ruler is the zombie's — it inherits the human slot, converts
/// it to AI control, and `advanceUntilHuman` fires `humansDefeated`. It
/// would ALSO keep [checkWinCondition] from ever firing — a landless rival
/// counts as a living ruler, so the last player standing never "owns
/// everything". Called at every cause of land loss: the war teardown
/// (`_returnTroops` — settlement and conquest; plunder no longer destroys
/// tiles since 2026-07-19), the earthquake, the bankruptcy seizure and the
/// voluntary tile handover (`TransferTile`, 2026-08-13 — a realm whose seat
/// tile is already in foreign hands can give away its last field).
/// No-op for a realm that still owns land or is already vacant, so
/// repeated calls are safe.
void checkLandLoss(GameState state, Realm loser, List<GameEvent> events) {
  if (loser.isVacant) return;
  final owned = loser.tileCount.fold(0, (a, b) => a + b);
  if (owned > 0) return;
  if (loser.rulerId != null) {
    state.kurfuerstenIds.remove(loser.rulerId);
  }
  events.add(GameEvent(
    year: state.year,
    slot: loser.slot,
    type: 'realmOverrun',
    visibility: EventVisibility.public,
    // Whether a HUMAN player just lost their last land — the client shows
    // a prominent popup to everyone for that (a strong, story-worthy event).
    payload: {
      'human': state.dynasty(loser.slot).status == DynastyStatus.human,
    },
  ));
  // Vacate the slot so it no longer appears in turn order or living-ruler
  // lists. Troops are cleared because a realm with no land has no base to
  // return to; the map markers are refreshed to match.
  loser.rulerId = null;
  loser.troops.clear();
  loser.ships.clear();
  final dynasty = state.dynasty(loser.slot);
  state.noteHumanSeatLost(loser.slot, 'realmOverrun');
  dynasty.status = DynastyStatus.ai;
  dynasty.humanPlayer = null;
  dyn.rehomeHouse(state, loser.slot, events);
  state.rebuildTroopMarkers();
}

/// Minimum unit strength to plunder at all (2026-07-19): 1 — ten regular
/// levies. Splitting an army into 1-man chaff used to multiply plunder
/// (each splinter counts as its own "army" for §11.5's once-per-round).
const double minPlunderStrength = 1;

/// Plunder reach per point of unit strength (2026-07-19): loot caps at
/// 10 T × strength, killed civilians and burned quarters at 5 × strength.
/// A 100-man regular unit (strength 10) loots up to 100 T and kills up to
/// 50 — a real army sacks a town, a splinter merely raids it.
const int plunderLootPerStrength = 10;
const int plunderKillsPerStrength = 5;

/// How long a plundered Kornfeld/Weide lies fallow (2026-07-19): the
/// plunder year plus two more; it yields again in year + 3.
const int fieldDevastationYears = 3;

/// Why [slot] cannot plunder the enemy tile ([x],[y]) this war round, as a
/// `coreMessage` key, or null when a plunder there would succeed. THE shared
/// gate: `applyWarPlunder` throws it and the war panel greys/hints its
/// plunder button off it, so the button can never block a plunder the engine
/// would allow (a second unspent army on the tile) nor offer one it then
/// rejects (an under-strength lone unit). Mirrors the tile-scoped rule — the
/// STRONGEST not-yet-spent unit on the tile carries the plunder and must
/// meet [minPlunderStrength].
String? warPlunderBlocker(GameState state, int slot, int x, int y) {
  final war = state.activeWar;
  if (war == null || war.phase != WarPhase.rounds || !war.isParticipant(slot)) {
    return 'notYourWarEnemy';
  }
  final map = state.map;
  if (!map.inBounds(x, y) || map.buildingAt(x, y) == Building.none) {
    return 'nothingHere';
  }
  if (map.ownerAt(x, y) == slot) return 'plunderOwnLand';
  if (map.ownerAt(x, y) != war.opponentOf(slot)) return 'notYourWarEnemy';
  if (state.isClassic &&
      state.realm(slot).troops.any((t) => t.plunderedThisRound)) {
    return 'sideAlreadyPlundered';
  }
  Troop? unit;
  for (final t in state.realm(slot).troops) {
    if (t.x != x || t.y != y || t.plunderedThisRound) continue;
    if (unit == null || troopStrength(t) > troopStrength(unit)) unit = t;
  }
  if (unit == null) {
    // Distinguish "no unit reached the tile" from "all present units spent".
    final anyHere = state.realm(slot).troops.any((t) => t.x == x && t.y == y);
    return anyHere ? 'armyAlreadyPlundered' : 'noTroopsOnTile';
  }
  if (!state.isClassic && troopStrength(unit) < minPlunderStrength) return 'troopTooWeakToPlunder';
  return null;
}

/// §11.5 plunder during war rounds, once per ARMY per round (the per-unit
/// flag lives on [Troop.plunderedThisRound], checked in `applyWarPlunder`).
///
/// `[BALANCE 2026-07-19, user-designed]` Plunder scales with the acting
/// [unit]'s strength ([minPlunderStrength], [plunderLootPerStrength]) —
/// before, a 1-man splinter looted and razed like a full army, so chaff
/// spam out-plundered real conquest. And fields are DEVASTATED, not
/// erased: the tile keeps owner and building but yields nothing until
/// [fieldDevastationYears] have passed (`WorldMap.devastatedUntil`) —
/// before, every plundered field fell to no-man's-land forever, so wars
/// permanently shrank the world even when they ended in a white peace.
List<GameEvent> plunderTile(
    GameState state, int plundererSlot, int x, int y, Troop unit, Rng rng) {
  final map = state.map;
  final building = map.buildingAt(x, y);
  final victimSlot = map.ownerAt(x, y);
  if (victimSlot == World.niemand) {
    // An ownerless building has no victim to plunder.
    throw ActionException(coreMessage('nothingHere'));
  }
  final strength = troopStrength(unit);
  if (!state.isClassic && strength < minPlunderStrength) {
    throw ActionException(coreMessage('troopTooWeakToPlunder'));
  }
  final plunderer = state.realm(plundererSlot);
  final victim = state.realm(victimSlot);
  final events = <GameEvent>[];
  // Classic hauls (§11.5) do not depend on the army's size.
  const unlimited = 1 << 40;
  final lootCap = state.isClassic
      ? unlimited
      : (strength * plunderLootPerStrength).round();
  final killCap = state.isClassic
      ? unlimited
      : (strength * plunderKillsPerStrength).round();

  // Result numbers for the event payload (the client's battle report).
  var loot = 0;
  var killed = 0;
  var devastated = false;

  switch (building) {
    case Building.kornfeld || Building.weide when state.isClassic:
      // §11.5: the field is gone and the tile falls to nobody.
      map.building[map.index(x, y)] = Building.none;
      map.owner[map.index(x, y)] = World.niemand;
      victim.tileCount[building]--;
      devastated = true;
      // A makeshift seat may have stood here.
      ensureRealmSeat(state, victimSlot, rng, events);
    case Building.kornfeld || Building.weide:
      map.devastatedUntil[map.index(x, y)] = state.year + fieldDevastationYears;
      devastated = true;
    case Building.dorf || Building.markt || Building.stadt:
      final town = victim.townAt(x, y);
      // Every town tile has a town object; the assert surfaces a map/town
      // desync in debug and tests. In release nothing is plundered rather
      // than crashing mid-war.
      assert(town != null, 'town tile ($x,$y) has no town object');
      if (town != null) {
        killed = rng.nextInt(math.min(town.population ~/ 2, killCap) + 1);
        loot = rng.nextInt(math.min(town.population, lootCap) + 1);
        // Only FREE quarters burn (capacity above the garrison). The
        // difference can be briefly negative between a population shrink
        // (capacity follows at ¼ rate) and the next §8.3 normalization —
        // the min/max clamps that to a no-op.
        final capacityCut = rng.nextInt(
            math.max(0, math.min(town.troopCapacity - town.garrison, killCap)) +
                1);
        plunderer.treasury += loot; // victim's treasury is NOT touched
        town.population -= killed;
        victim.population -= killed;
        if (capacityCut > 0) {
          town.troopCapacity -= capacityCut;
          victim.troopCapacity -= capacityCut;
        }
      }
    case Building.burg || Building.palast || Building.hafen:
      loot = victim.treasury > 0
          ? rng.nextInt(math.min(victim.treasury, lootCap) + 1)
          : 0;
      victim.treasury -= loot;
      plunderer.treasury += loot;
  }

  // Running war tally for the end-of-war overview.
  final war = state.activeWar;
  if (war != null && war.isParticipant(plundererSlot)) {
    plundererSlot == war.attackerSlot
        ? war.attackerLoot += loot
        : war.defenderLoot += loot;
  }

  events.add(GameEvent(
    year: state.year,
    slot: plundererSlot,
    type: 'plunder',
    visibility: EventVisibility.public,
    payload: {
      'x': x,
      'y': y,
      'building': building,
      'victim': victimSlot,
      'loot': loot,
      'killed': killed,
      // Key kept as 'destroyed' for older readers; since 2026-07-19 it
      // means "field devastated" (recovers in 'recoversIn' years).
      'destroyed': devastated,
      if (devastated && !state.isClassic) 'recoversIn': fieldDevastationYears,
      // Classic: the field is gone for good.
      if (devastated && state.isClassic) 'lost': true,
    },
  ));
  return events;
}
