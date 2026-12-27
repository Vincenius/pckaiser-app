import 'game_event.dart';
import 'game_state.dart';

/// "Since your last turn" bookkeeping, shared by the client (local games)
/// and the server (online matches). The recap of a slot covers every
/// visible event from its baseline on, plus the news still owed from
/// `[recapHeld, baseline)`: what a war round report left out and what
/// other players did during the own turn.

/// Events of the own war that a war report already showed — never
/// repeated in the year's recap.
const warReportEventTypes = {
  'battle',
  'plunder',
  'rulerCaptured',
  'capitalHeld',
  'tileConquered',
  'peaceWish',
  'peaceDeclined',
  'peaceAgreed',
  'realmOverrun',
  'warWon',
  'warDraw',
  'winterEndsWar',
  'claimPaidOut',
  'fieldCampBrokenUp',
  'forcedMarriage',
  'forcedAbdication',
  'execution',
};

/// Results of the player's own actions: they saw them while acting, so a
/// recap that reaches back into their own turn leaves them out.
const ownActionEventTypes = {
  'tileClaimed',
  'buildingBuilt',
  'buildingDemolished',
  'townFounded',
  'goodsSold',
  'shipsSent',
  'shipBought',
  'shipColonized',
  'troopsRecruited',
  'soeldnerHired',
  'troopsTransferred',
  'moneySent',
  'capitalRelocated',
  'assassinsDispatched',
  'intelGathered',
};

int _eventEnd(GameState state) => state.prunedEventCount + state.events.length;

/// The recap of [slot], oldest first. Without [owed] only the events
/// since the baseline — what a war round report needs.
List<GameEvent> recapEventsFor(GameState state, int slot, {bool owed = true}) {
  final baseline = state.recapBaselines[slot] ?? 0;
  final held = owed ? state.recapHeld[slot] : null;
  final from = held != null && held < baseline ? held : baseline;
  return [
    for (var i = 0; i < state.events.length; i++)
      if (state.prunedEventCount + i >= from &&
          state.events[i].visibleTo(slot) &&
          (state.prunedEventCount + i >= baseline ||
              _owedFromHeld(state.events[i], slot)))
        state.events[i],
  ];
}

bool _owedFromHeld(GameEvent e, int slot) {
  if (e.slot == slot && ownActionEventTypes.contains(e.type)) return false;
  return !(warReportEventTypes.contains(e.type) && _involves(e, slot));
}

bool _involves(GameEvent e, int slot) {
  if (e.slot == slot || e.participants.contains(slot)) return true;
  final p = e.payload;
  for (final key in const [
    'loserSlot',
    'attackerSlot',
    'defenderSlot',
    'victim',
    'from',
    'targetSlot',
  ]) {
    if (p[key] == slot) return true;
  }
  final summary = p['summary'];
  return summary is Map &&
      (summary['attackerSlot'] == slot || summary['defenderSlot'] == slot);
}

/// Everything seen: the recap was shown outside a war round.
void markRecapCaughtUp(GameState state, int slot) {
  state.recapBaselines[slot] = _eventEnd(state);
  state.recapHeld.remove(slot);
}

/// A war round report was shown to [slot]: it covered only the war, so the
/// rest from the old baseline on stays owed.
void markRecapAfterWarRound(GameState state, int slot) {
  final baseline = state.recapBaselines[slot] ?? 0;
  final end = _eventEnd(state);
  if (baseline < end) state.recapHeld.putIfAbsent(slot, () => baseline);
  state.recapBaselines[slot] = end;
}

/// [slot] ended its turn. Everything before [GameState.turnStartEvent] was
/// in the turn-start recap; what others did since then is still owed.
void markRecapAfterTurn(GameState state, int slot) {
  final start = state.turnStartEvent;
  final end = _eventEnd(state);
  final seenBefore = state.recapHeld[slot] ?? state.recapBaselines[slot] ?? 0;
  state.recapBaselines[slot] = end;
  // A start from before this seat's last recap (unknown: 0, or stale) would
  // repeat old news — then nothing is held, as before.
  if (start > 0 && start >= seenBefore && start < end) {
    state.recapHeld[slot] = start;
  } else {
    state.recapHeld.remove(slot);
  }
}
