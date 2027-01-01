import 'dart:math' as math;

import '../l10n/messages.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/landfrieden.dart';
import '../state/pending_decision.dart';
import '../state/realm.dart';
import 'favourites.dart';
import 'offices.dart';

/// `[DESIGNED 2027-01-01, user request]` Landfrieden: for a fixed time a war
/// among Christians costs its aggressor as much as two, and the Kaiser may
/// outlaw him, so that others attack him for free. The Kaiser cannot lift it
/// early and is bound by it himself. Modern ruleset only.

/// The reigning Kaiser's Landfrieden with its outlaws, or null. It may lie
/// ahead or be over while a ban still runs: see [landfriedenInForce].
Landfrieden? currentLandfrieden(GameState state) {
  final l = state.landfrieden;
  return l != null && l.kaiserId == state.kaiserId ? l : null;
}

bool landfriedenInForce(GameState state) {
  final l = currentLandfrieden(state);
  return l != null && state.year >= l.firstYear && state.year <= l.lastYear;
}

/// Last year of the ban on [slot], or null when it is not outlawed.
int? outlawedUntil(GameState state, int slot) {
  final until = currentLandfrieden(state)?.outlaws[slot];
  return until != null && until >= state.year ? until : null;
}

/// Why the ruler of [realm] cannot proclaim a Landfrieden now, or null.
String? landfriedenBlocker(GameState state, Realm realm) {
  if (state.isClassic) return coreMessage('modernRulesOnly');
  if (state.kaiserId == null || realm.rulerId != state.kaiserId) {
    return coreMessage('onlyKaiser');
  }
  final l = currentLandfrieden(state);
  if (l != null && state.year <= l.lastYear) {
    return coreMessage('landfriedenRunning', {'year': l.lastYear});
  }
  if (state.year < state.landfriedenAllowedFrom) {
    return coreMessage(
        'landfriedenTooSoon', {'year': state.landfriedenAllowedFrom});
  }
  // No conquest first and protection for the spoils right after.
  for (final r in state.realms) {
    if (r.rulerId == state.kaiserId &&
        r.lastAttackYear > 0 &&
        r.lastAttackYear >= state.year - 1) {
      return coreMessage('landfriedenOwnWar', {'year': r.lastAttackYear + 2});
    }
  }
  return null;
}

/// The caller has checked [landfriedenBlocker].
List<GameEvent> proclaimLandfrieden(GameState state, Realm realm) {
  final l = Landfrieden(
    kaiserId: state.kaiserId!,
    firstYear: state.year + 1,
    lastYear: state.year + landfriedenYears,
    outlaws: currentLandfrieden(state)?.outlaws,
  );
  state
    ..landfrieden = l
    ..landfriedenAllowedFrom = l.lastYear + 1 + landfriedenPauseYears;
  return [
    GameEvent(
      year: state.year,
      slot: realm.slot,
      type: 'landfriedenProclaimed',
      visibility: EventVisibility.public,
      payload: {
        'name': state.persons[l.kaiserId]?.name ?? '?',
        'from': l.firstYear,
        'until': l.lastYear,
      },
    ),
  ];
}

/// Whether [attackerSlot] would break the Landfrieden by attacking
/// [targetSlot].
bool breaksLandfrieden(GameState state, int attackerSlot, int targetSlot) {
  if (!landfriedenInForce(state)) return false;
  bool bound(int slot) =>
      state.dynasty(slot).religion != Religion.moslemisch ||
      state.realm(slot).rulerId == state.kaiserId;
  return bound(attackerSlot) &&
      bound(targetSlot) &&
      outlawedUntil(state, targetSlot) == null &&
      // Striking back is allowed.
      !(currentLandfrieden(state)!
              .attacks[attackerSlot]
              ?.contains(targetSlot) ??
          false);
}

/// What declaring war on [targetSlot] costs [realm]: popularity and war
/// weariness. The engine, the computer and the campaign sheet share it.
({int popularity, int weariness}) warPrice(
    GameState state, Realm realm, int targetSlot) {
  if (state.isClassic) return (popularity: 0, weariness: 0);
  // The Kaiser pays for everybody he outlawed: a ban is no cheap conquest.
  if (outlawedUntil(state, targetSlot) != null &&
      realm.rulerId != state.kaiserId) {
    return (popularity: 0, weariness: 0);
  }
  final wars = breaksLandfrieden(state, realm.slot, targetSlot) ? 2 : 1;
  return (
    popularity: [
      for (var i = 1; i <= wars; i++)
        warPopularityStep * (realm.recentWars + i),
    ].reduce((a, b) => a + b),
    weariness: wars,
  );
}

/// Records a declared war. [broke] is [breaksLandfrieden] from before it.
void recordLandfriedenWar(
    GameState state, Realm attacker, int targetSlot, List<GameEvent> events,
    {required bool broke}) {
  if (landfriedenInForce(state)) {
    (currentLandfrieden(state)!.attacks[targetSlot] ??= {}).add(attacker.slot);
  }
  if (!broke) return;
  final byKaiser = attacker.rulerId == state.kaiserId;
  events.add(GameEvent(
    year: state.year,
    slot: attacker.slot,
    type: 'landfriedenBroken',
    visibility: EventVisibility.public,
    payload: {
      'targetSlot': targetSlot,
      'name': state.persons[attacker.rulerId]?.name ?? '?',
      'byKaiser': byKaiser,
    },
  ));
  if (byKaiser) {
    state
      ..landfrieden = null
      ..depositionUnlocked = true;
    return;
  }
  final kaiserRealm = realmRuledBy(state, state.kaiserId!);
  if (kaiserRealm == null) return;
  if (state.dynasty(kaiserRealm.slot).status == DynastyStatus.human) {
    state.pendingDecisions.add(PendingDecision(
      id: 'outlaw-${attacker.slot}-${state.year}',
      type: 'outlaw',
      decidingSlot: kaiserRealm.slot,
      payload: {'breakerSlot': attacker.slot, 'targetSlot': targetSlot},
    ));
  } else {
    // The computer spares whom it pays.
    judgeBreach(state, attacker.slot, events,
        outlaw: !decidedShares(state).containsKey(attacker.slot));
  }
}

/// The Kaiser outlaws or pardons the realm that broke the peace.
void judgeBreach(GameState state, int slot, List<GameEvent> events,
    {required bool outlaw}) {
  final l = currentLandfrieden(state);
  if (l == null || state.realm(slot).isVacant) return;
  final until = state.year + outlawYears;
  if (outlaw) l.outlaws[slot] = until;
  events.add(GameEvent(
    year: state.year,
    slot: slot,
    type: outlaw ? 'outlawed' : 'breachPardoned',
    visibility: EventVisibility.public,
    payload: {
      'name': state.persons[l.kaiserId]?.name ?? '?',
      if (outlaw) 'until': until,
    },
  ));
}

/// Year change, after the offices were filled.
void advanceLandfrieden(GameState state, List<GameEvent> events) {
  if (state.landfrieden == null) return;
  final l = currentLandfrieden(state);
  final kaiserRealm = l == null ? null : realmRuledBy(state, l.kaiserId);
  if (l == null || kaiserRealm == null) {
    state.landfrieden = null;
    return;
  }
  l.outlaws.removeWhere(
      (slot, until) => until < state.year || state.realm(slot).isVacant);
  if (landfriedenInForce(state)) {
    kaiserRealm.popularity = math.min(
        kaiserRealm.popularity,
        math.max(militarismPopularityFloor,
            kaiserRealm.popularity - landfriedenPopularityCost));
  } else if (state.year == l.lastYear + 1) {
    events.add(GameEvent(
      year: state.year,
      slot: kaiserRealm.slot,
      type: 'landfriedenEnded',
      visibility: EventVisibility.public,
      payload: {'name': state.persons[l.kaiserId]?.name ?? '?'},
    ));
  }
  if (state.year > l.lastYear && l.outlaws.isEmpty) state.landfrieden = null;
}

/// Whether the computer as Kaiser proclaims one this turn.
bool aiProclaimsLandfrieden(GameState state, Realm realm, Rng rng) =>
    landfriedenBlocker(state, realm) == null &&
    realm.popularity >= aiLandfriedenPopularity &&
    rng.nextInt(aiLandfriedenOneIn) == 0;
