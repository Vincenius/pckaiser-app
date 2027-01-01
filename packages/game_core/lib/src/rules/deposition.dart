import 'dart:math' as math;

import '../l10n/messages.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/deposition.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/pending_decision.dart';
import '../state/realm.dart';
import 'favourites.dart';
import 'offices.dart';

/// `[DESIGNED 2027-01-01, player request]` The Kurfürsten can depose the
/// Kaiser without a war: one of them demands a vote, both sides may give
/// Taler to the others, the majority decides. Modern ruleset only.

const Set<String> _decisionTypes = {'depositionDefense', 'depositionVote'};

/// The running vote, or null when there is none or its Kaiser is gone.
DepositionVote? openDeposition(GameState state) {
  final vote = state.depositionVote;
  return vote != null &&
          vote.kaiserId == state.kaiserId &&
          realmRuledBy(state, vote.kaiserId) != null
      ? vote
      : null;
}

/// First year in which a vote may be demanded (again).
int depositionAllowedFrom(GameState state) {
  if (state.depositionUnlocked) return 0;
  var since = state.lastDepositionYear;
  for (final record in state.kaiserChronicle) {
    if (record.personId == state.kaiserId) {
      since = math.max(since, record.accessionYear);
    }
  }
  return since == 0 ? 0 : since + depositionPauseYears;
}

/// Why the ruler of [slot] cannot demand the Kaiser's deposition right now,
/// or null when they can. Shared by the action, the AI and the menu.
String? depositionBlocker(GameState state, int slot) {
  if (state.isClassic) return coreMessage('modernRulesOnly');
  final rulerId = state.realm(slot).rulerId;
  if (!state.kurfuerstenIds.contains(rulerId)) {
    return coreMessage('onlyElectors');
  }
  if (state.kaiserId == null) return coreMessage('noKaiser');
  if (state.kaiserId == rulerId) return coreMessage('youAreKaiser');
  if (openDeposition(state) != null) return coreMessage('depositionRunning');
  final from = depositionAllowedFrom(state);
  if (state.year < from) return coreMessage('depositionTooSoon', {'year': from});
  return null;
}

/// The electors either side may win over: everyone who does not have a
/// fixed vote already.
List<int> depositionGiftTargets(
        int kaiserId, int? challengerId, Iterable<int> electorIds) =>
    [
      for (final id in electorIds)
        if (id != kaiserId && id != challengerId) id,
    ];

/// Opens the vote. The caller has checked [depositionBlocker] and [gifts].
void demandDeposition(GameState state, Realm realm,
    List<(int, int)> gifts, Rng rng, List<GameEvent> events) {
  final challengerId = realm.rulerId!;
  final kaiser = state.persons[state.kaiserId]!;
  final vote = DepositionVote(
    kaiserId: kaiser.id,
    challengerId: challengerId,
    electorIds: List.of(state.kurfuerstenIds),
    votes: {challengerId: true},
  );
  state
    ..depositionVote = vote
    ..lastDepositionYear = state.year
    ..depositionUnlocked = false;
  events.add(GameEvent(
    year: state.year,
    slot: realm.slot,
    type: 'depositionDemanded',
    visibility: EventVisibility.public,
    payload: {
      'name': state.persons[challengerId]?.name ?? '?',
      'kaiser': kaiser.name,
      'kaiserSlot': kaiser.dynasty,
    },
  ));
  _give(state, vote, realm, gifts, events);
  advanceDeposition(state, rng, events);
}

/// The Kaiser's answer to the demand: gifts to the other electors.
void defendThrone(GameState state, Realm realm, List<(int, int)> gifts,
    Rng rng, List<GameEvent> events) {
  final vote = openDeposition(state);
  if (vote == null || vote.defended) return;
  _give(state, vote, realm, gifts, events);
  vote.defended = true;
  advanceDeposition(state, rng, events);
}

void _give(GameState state, DepositionVote vote, Realm realm,
    List<(int, int)> gifts, List<GameEvent> events) {
  final giverId = realm.rulerId!;
  giveToElectors(
    state,
    realm,
    gifts,
    giverName: state.persons[giverId]?.name ?? '?',
    record: (electorId, amount) => vote.addGift(electorId, giverId, amount),
    payload: {
      'deposition': giverId == vote.kaiserId ? 'keep' : 'depose',
    },
    events: events,
  );
}

/// The vote of an elector who does not choose: whoever gave more, a
/// favourite's share of the tribute included; on equal
/// gifts they stay loyal unless the Kaiser is unpopular.
bool defaultDepositionVote(
    GameState state, DepositionVote vote, int electorId) {
  final depose = vote.giftFor(electorId, vote.challengerId);
  final keep = vote.giftFor(electorId, vote.kaiserId) +
      favouriteTaler(state, electorId);
  if (depose != keep) return depose > keep;
  return kaiserIsUnpopular(state);
}

/// Whether the Kaiser's own people are unhappy enough for the electors to
/// turn on him unpaid.
bool kaiserIsUnpopular(GameState state) {
  final id = state.kaiserId;
  final realm = id == null ? null : realmRuledBy(state, id);
  return realm != null && realm.popularity < depositionPopularity;
}

/// Advances defence → votes → result. AI participants act at once; humans
/// get pending decisions and this is re-entered when they resolve.
void advanceDeposition(GameState state, Rng rng, List<GameEvent> events) {
  if (state.depositionVote == null) return;
  final vote = openDeposition(state);
  if (vote == null) {
    _close(state); // the Kaiser died or lost crown or realm meanwhile
    return;
  }
  final kaiser = state.persons[vote.kaiserId]!;
  final kaiserRealm = realmRuledBy(state, kaiser.id)!;

  bool human(Realm realm) =>
      state.dynasty(realm.slot).status == DynastyStatus.human;
  void ask(String id, String type, int slot, Map<String, dynamic> payload) {
    if (state.pendingDecisions.any((d) => d.id == id)) return;
    state.pendingDecisions.add(PendingDecision(
        id: id, type: type, decidingSlot: slot, payload: payload));
  }

  if (!vote.defended) {
    final targets =
        depositionGiftTargets(kaiser.id, vote.challengerId, vote.electorIds);
    if (human(kaiserRealm)) {
      ask('depose-defend-${kaiser.id}', 'depositionDefense', kaiserRealm.slot, {
        'challengerId': vote.challengerId,
        'electorIds': targets,
      });
      return;
    }
    _give(state, vote, kaiserRealm,
        drawAiGifts(kaiserRealm.treasury ~/ 2, targets, rng), events);
    vote.defended = true;
  }

  for (final electorId in vote.electorIds) {
    if (vote.votes.containsKey(electorId)) continue;
    if (electorId == kaiser.id) {
      vote.votes[electorId] = false;
      continue;
    }
    if (state.persons[electorId] == null ||
        !state.kurfuerstenIds.contains(electorId)) {
      vote.votes[electorId] = null; // died or lost the seat: abstains
      continue;
    }
    final realm = realmRuledBy(state, electorId);
    if (realm != null && human(realm)) {
      ask('depose-vote-$electorId', 'depositionVote', realm.slot, {
        'electorId': electorId,
        'kaiserId': kaiser.id,
        'challengerId': vote.challengerId,
        'giftChallenger': vote.giftFor(electorId, vote.challengerId),
        'giftKaiser': vote.giftFor(electorId, vote.kaiserId),
        'favouriteTaler': favouriteTaler(state, electorId),
      });
      continue;
    }
    vote.votes[electorId] = defaultDepositionVote(state, vote, electorId);
  }
  if (vote.votes.length < vote.electorIds.length) return;

  final depose = vote.votes.values.where((v) => v == true).length;
  final keep = vote.votes.values.where((v) => v == false).length;
  final deposed = depose > keep;
  _close(state);
  if (deposed) {
    state
      ..kaiserId = null
      ..deposedKaiserId = kaiser.id;
    endReign(state.kaiserChronicle, kaiser.id, state.year);
  }
  events.add(GameEvent(
    year: state.year,
    slot: kaiserRealm.slot,
    type: deposed ? 'kaiserDeposed' : 'depositionFailed',
    visibility: EventVisibility.public,
    payload: {'name': kaiser.name, 'votes': depose, 'votesAgainst': keep},
  ));
}

void _close(GameState state) {
  state.depositionVote = null;
  state.pendingDecisions.removeWhere((d) => _decisionTypes.contains(d.type));
}
