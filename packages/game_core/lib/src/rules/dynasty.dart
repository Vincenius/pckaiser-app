import '../classic/classic_rules.dart' show classicMarriageAcceptOneIn;
import '../data/tables.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/pending_decision.dart';
import '../state/person.dart';
import '../state/realm.dart';
import 'offices.dart';
import 'protection.dart';
import 'titles.dart' show regenderTitle;
import 'events.dart' show replaceExtinctHouse;
import 'troops.dart' show disbandJanissaries;

/// Cause strings (stored German, see `deathCauseName` client-side) for
/// natural deaths under age 50 — the death ROLL only knows `90 - age`, so
/// without this a 10-year-old would "die of old age".
const List<String> childDeathCauses = ['Pocken', 'Masern', 'Ruhr', 'Fieber'];
const List<String> adultDeathCauses = [
  'Pest',
  'Typhus',
  'Schwindsucht',
  'Blutvergiftung',
  'Jagdunfall',
];

/// Age-dependent cause for a natural (§15.1) death: children die of
/// childhood diseases, adults of medieval diseases or mishaps; only from
/// 50 on is plain old age ('age') plausible — and even then a third of
/// deaths keep a disease as the stated cause.
String naturalDeathCause(int age, Rng rng) {
  if (age < 16) return childDeathCauses[rng.nextInt(childDeathCauses.length)];
  if (age < 50 || rng.nextInt(3) == 0) {
    return adultDeathCauses[rng.nextInt(adultDeathCauses.length)];
  }
  return 'age';
}

/// End-of-turn dynasty events for the active slot (§6.1 step 3, §14, §15):
/// aging & death rolls (with succession), the annual marriage/birth loop.
/// Mutates [state] in place; the pipeline owns the copy.
void runDynastyPhase(
    GameState state, int slot, Rng rng, List<GameEvent> events) {
  final dynasty = state.dynasty(slot);

  // §15.1 Aging & natural death — iterate over a snapshot; deaths mutate
  // the member list.
  for (final personId in List.of(dynasty.memberIds)) {
    final person = state.persons[personId];
    if (person == null) continue;
    person.age += 1;
    // Protect-new-players rule: no random death rolls in years 1000–1009.
    if (newPlayerProtectionActive(state)) continue;
    final span = 90 - person.age;
    if (span <= 2 || rng.nextInt(span) < 2) {
      events.add(GameEvent(
        year: state.year,
        slot: slot,
        type: 'personDied',
        visibility: EventVisibility.public,
        payload: {
          'name': person.name,
          'age': person.age,
          'cause': naturalDeathCause(person.age, rng),
        },
      ));
      handleDeath(state, person, rng, events);
    }
  }

  // §14.3 / §15.3 Annual marriage & birth loop over the living members.
  for (final personId in List.of(dynasty.memberIds)) {
    final person = state.persons[personId];
    if (person == null) continue;

    if (person.spouseId != null) {
      // Births fire once per couple — processed from the husband's side
      // (single-parent phantom children are handled below).
      if (person.isMale) {
        final wife = state.persons[person.spouseId!];
        if (_birthDue(state, wife, rng)) {
          // Modern: twins, more often the older the mother.
          final twins = !state.isClassic &&
              rng.nextInt(100) < twinChancePercentFor(wife!.age);
          _birth(state, person, wife, rng, events, twins: twins);
        }
      }
      continue;
    }

    // §14.3: the ANNUAL loop fires for age > 14 (the §14.1 candidate gate
    // is the one that is ≥ 14). A member on either side of a pending
    // `marriageConsent` sits the loop out — an interim auto-match would
    // invalidate the pending answer (online bug "accepted but rejected",
    // 2026-07-06).
    if (isBarredCommoner(state, person)) continue;
    // [DEVIATION] Modern: human houses only marry by the player's own
    // choice. The original's auto-proposal married off members (even the
    // ruler) without asking and surfaced rejections of proposals the player
    // never made. Classic keeps §14.3 for all dynasties.
    if (!state.isClassic && dynasty.status == DynastyStatus.human) continue;
    if (person.age > 14 &&
        rng.nextInt(4) == 0 &&
        !awaitingMarriageConsent(state, person.id)) {
      final candidate = findMarriageCandidate(state, person, rng);
      if (candidate != null) {
        proposeMarriage(state, person, candidate, rng, events);
      } else if (state.isClassic) {
        // §14.3: no candidate → 50 % "phantom birth".
        if (rng.nextInt(2) == 0) _birth(state, person, null, rng, events);
      } else if (dynasty.status != DynastyStatus.human) {
        // [DEVIATION] The original's 50% "phantom birth" fallback (§14.3 /
        // §15.3: a single-parent child when no royal partner exists) was
        // removed for plausibility — children require married parents. But
        // with NO fallback, an AI line that can't find a royal match never
        // reproduces and dies out: across a game the 30 dynasties consolidate
        // to ~3 and late-game royal marriage partners all but vanish (the
        // candidate pool requires a DIFFERENT dynasty). So an AI member with
        // no candidate instead marries a commoner — the same always-accepted
        // "Bürgerlich heiraten" path the player has (§14.1) — and the couple
        // rejoins the §14.3 birth loop, keeping the line (and the pool) alive.
        // Human dynasties are left to the player's explicit menu choice so a
        // royal match can still be planned for; this auto-path is AI-only.
        marry(state, person, createCommonerSpouse(state, person, rng), events,
            announce: false);
      }
    }
  }
}

/// Whether [person] belongs to a house the player of [realm]'s turn may
/// marry off: the slot's own dynasty, or the ruler's home dynasty. After a
/// cross-dynasty inheritance (the §15.4 spouse path — e.g. widow inherits
/// via assassination) the ruling house differs from the slot; its members
/// (including the ruler) must still be able to marry from this slot's turn.
bool memberOfRulingHouse(GameState state, Realm realm, Person person) {
  if (person.dynasty == realm.slot) return true;
  final ruler = state.person(realm.rulerId);
  return ruler != null && person.dynasty == ruler.dynasty;
}

/// [DESIGNED] Modern: a commoner married into a house neither inherits nor
/// remarries. Otherwise a fresh commoner spouse every turn would make a
/// house nearly immune to assassins.
bool isBarredCommoner(GameState state, Person person) =>
    person.commoner && !state.isClassic;

/// Classic (§15.3) keeps the original flat 25 %; modern goes by the
/// mother's age ([birthChancePercentFor]).
bool _birthDue(GameState state, Person? mother, Rng rng) => state.isClassic
    ? rng.nextInt(4) == 0
    : mother != null &&
        rng.nextInt(100) < birthChancePercentFor(mother.age);

/// Whether [personId] sits on either side of a pending `marriageConsent`.
/// Such a person is off the market until the answer lands: an interim
/// marriage (annual loop, commoner, second proposal) would silently
/// invalidate the pending consent and surface as a bogus rejection.
bool awaitingMarriageConsent(GameState state, int personId) =>
    state.pendingDecisions.any((d) =>
        d.type == 'marriageConsent' &&
        (d.payload['proposerId'] == personId ||
            d.payload['targetId'] == personId));

/// §14.1 static marriage eligibility between two persons: both unmarried,
/// opposite gender, both ≥ 14, age gap < 10, different dynasty, same
/// religion, neither a barred commoner. The ONE gate shared by the action validation, the annual
/// loop's candidate scan and the client's partner pickers. A pending
/// consent is a separate, transient block ([awaitingMarriageConsent]).
bool marriageEligible(GameState state, Person a, Person b) =>
    !isBarredCommoner(state, a) &&
    !isBarredCommoner(state, b) &&
    a.spouseId == null &&
    b.spouseId == null &&
    a.gender != b.gender &&
    a.age >= 14 &&
    b.age >= 14 &&
    (a.age - b.age).abs() < 10 &&
    a.dynasty != b.dynasty &&
    state.dynasty(a.dynasty).religion == state.dynasty(b.dynasty).religion;

/// §14.1 candidate scan: picks uniformly among all [marriageEligible]
/// partners not awaiting a consent answer, in master-list id order.
Person? findMarriageCandidate(GameState state, Person seeker, Rng rng) {
  final candidates = <Person>[];
  for (final other in state.persons.values) {
    if (!marriageEligible(state, seeker, other) ||
        awaitingMarriageConsent(state, other.id)) {
      continue;
    }
    candidates.add(other);
  }
  if (candidates.isEmpty) return null;
  return candidates[rng.nextInt(candidates.length)];
}

/// §14.1: a computer-controlled target accepts one proposal in this many.
const int marriageAcceptOneIn = 4;

/// [marriageAcceptOneIn] under [state]'s ruleset.
int marriageAcceptOneInFor(GameState state) =>
    state.isClassic ? classicMarriageAcceptOneIn : marriageAcceptOneIn;

/// The chance in percent that [target] accepts a proposal right away, or
/// null when a human answers it. Shown in the marriage menu.
int? marriageAcceptPercent(GameState state, Person target) =>
    state.dynasty(target.dynasty).status == DynastyStatus.human
        ? null
        : 100 ~/ marriageAcceptOneInFor(state);

/// The chance in percent that a commoner accepts: always in modern, as
/// rarely as anybody in classic (§14.1).
int commonerAcceptPercent(GameState state) =>
    state.isClassic ? 100 ~/ classicMarriageAcceptOneIn : 100;

/// §14.1 acceptance: an AI-controlled target rolls 25% immediately; a
/// human-controlled target gets a `marriageConsent` pending decision
/// (default fallback on timeout: the same 25% roll).
void proposeMarriage(GameState state, Person proposer, Person target, Rng rng,
    List<GameEvent> events) {
  final targetDynasty = state.dynasty(target.dynasty);
  if (targetDynasty.status == DynastyStatus.human) {
    state.pendingDecisions.add(PendingDecision(
      id: 'marriage-${proposer.id}-${target.id}-${state.year}',
      type: 'marriageConsent',
      decidingSlot: target.dynasty,
      payload: {'proposerId': proposer.id, 'targetId': target.id},
    ));
    return;
  }
  if (rng.nextInt(marriageAcceptOneInFor(state)) == 0) {
    marry(state, proposer, target, events); // "Angenommen !"
  } else {
    events.add(GameEvent(
      year: state.year,
      slot: proposer.dynasty,
      type: 'marriageRejected',
      visibility: EventVisibility.participants,
      participants: [proposer.dynasty, target.dynasty],
      payload: {
        'proposerId': proposer.id,
        'targetId': target.id,
        ...marriageRejectionNames(proposer, target),
      },
    ));
  }
}

/// Names and houses of a refused couple for the `marriageRejected` line —
/// the event's slot is the proposer's house or the refusing one depending
/// on who answered, so the text cannot be built from the slot alone.
Map<String, Object> marriageRejectionNames(Person? proposer, Person? target) => {
      if (proposer != null) 'proposer': proposer.name,
      if (proposer != null) 'proposerSlot': proposer.dynasty,
      if (target != null) 'target': target.name,
      if (target != null) 'targetSlot': target.dynasty,
    };

/// §14.2 the wedding: spouse pointers set; the children lists merge and
/// attach to the husband, the wife's is cleared. [announce] is false for the
/// AI commoner-marriage fallback (§14.3 loop) — that is a hidden internal
/// demographic event, not a diplomatically meaningful union, so it is not
/// posted to the public feed (and AI internal state is hidden info anyway).
///
/// [consented] marks a wedding a player agreed to (`marriageConsent`), so
/// the proposer learns of the answer.
void marry(GameState state, Person a, Person b, List<GameEvent> events,
    {bool announce = true, bool consented = false}) {
  a.spouseId = b.id;
  b.spouseId = a.id;
  final husband = a.isMale ? a : b;
  final wife = a.isMale ? b : a;
  // §14.2 patrilineal: children follow the father, so the wife's existing
  // children merge onto the husband. Under gender-equal succession a ruling
  // queen keeps her line (see _birth), so a human wife marrying a foreign
  // (non-human) husband does NOT surrender her children to his house.
  final wifeKeepsLine = state.genderEqualSuccession &&
      state.dynasty(wife.dynasty).status == DynastyStatus.human &&
      state.dynasty(husband.dynasty).status != DynastyStatus.human;
  if (!wifeKeepsLine) {
    // A couple that marries again already shares its children.
    husband.childrenIds.addAll([
      for (final id in wife.childrenIds)
        if (!husband.childrenIds.contains(id)) id,
    ]);
    wife.childrenIds.clear();
  }
  if (!announce) return;
  events.add(GameEvent(
    year: state.year,
    slot: a.dynasty,
    type: 'wedding',
    visibility: EventVisibility.public,
    payload: {
      'a': a.name,
      'b': b.name,
      'aId': a.id,
      'bId': b.id,
      // Houses at the wedding, for player statistics.
      'aHouse': a.dynasty,
      'bHouse': b.dynasty,
      if (a.commoner || b.commoner) 'commoner': true,
      // Which partner is the commoner, for the feed line (2026-12-06).
      if (b.commoner) 'bCommoner': true,
      if (consented) 'consented': true,
    },
  ));
}

/// §14.1 "Bürgerlich heiraten": creates a commoner spouse for [person] —
/// opposite gender, religion-appropriate name, age within the §14.1 gap
/// (< 10, never below 14) — registered in the world and joined to [person]'s
/// dynasty so the §14.3 birth loop applies to the couple. Does NOT wed them;
/// the caller passes the result to [marry]. Shared by the player action
/// (`MarryCommoner`) and the AI annual fallback so both stay in lock-step.
Person createCommonerSpouse(GameState state, Person person, Rng rng) {
  final dynasty = state.dynasty(person.dynasty);
  final gender = 1 - person.gender;
  final names = dynasty.religion == Religion.moslemisch
      ? (gender == 0 ? ottomanMaleNames : ottomanFemaleNames)
      : (gender == 0 ? europeanMaleNames : europeanFemaleNames);
  // Age gap < 10 like every §14.1 match, but never below 14.
  var age = person.age - 9 + rng.nextInt(19);
  if (age < 14) age = 14;
  final spouse = Person(
    id: state.nextPersonId++,
    name: names[rng.nextInt(names.length)],
    age: age,
    dynasty: person.dynasty,
    gender: gender,
    commoner: true,
  );
  state.persons[spouse.id] = spouse;
  dynasty.memberIds.add(spouse.id);
  return spouse;
}

/// §14.4: a religion change dissolves religiously incompatible marriages.
void divorceIncompatibleCouples(
    GameState state, int slot, List<GameEvent> events) {
  final religion = state.dynasty(slot).religion;
  for (final personId in List.of(state.dynasty(slot).memberIds)) {
    final person = state.persons[personId];
    final spouse = state.person(person?.spouseId);
    if (person == null || spouse == null) continue;
    if (state.dynasty(spouse.dynasty).religion != religion) {
      person.spouseId = null;
      spouse.spouseId = null;
      events.add(GameEvent(
        year: state.year,
        slot: slot,
        type: 'divorce',
        visibility: EventVisibility.public,
        payload: {'a': person.name, 'b': spouse.name},
      ));
    }
  }
}

/// Takes the members of the house of [fromSlot] into the house of [toSlot].
void moveHouse(
    GameState state, int fromSlot, int toSlot, List<GameEvent> events) {
  final source = state.dynasty(fromSlot);
  final target = state.dynasty(toSlot);
  final moved = List.of(source.memberIds);
  source.memberIds.clear();
  for (final id in moved) {
    final person = state.persons[id];
    if (person == null) continue;
    person.dynasty = toSlot;
    target.memberIds.add(id);
  }
  if (state.isClassic) return;
  // They take the target's faith, with the usual consequences (§14.4, §17.2).
  if (target.religion == Religion.moslemisch) {
    state.kurfuerstenIds.removeWhere(moved.contains);
  }
  divorceIncompatibleCouples(state, toSlot, events);
}

/// Modern: a house whose home realm fell but that still rules elsewhere
/// moves there. Vacant slots take no turns, so its members would neither
/// age nor have children, and its heirs would count as a vacant slot's.
void rehomeHouse(GameState state, int slot, List<GameEvent> events) {
  if (state.isClassic || !state.realm(slot).isVacant) return;
  for (final realm in state.realms) {
    if (realm.slot != slot && state.person(realm.rulerId)?.dynasty == slot) {
      moveHouse(state, slot, realm.slot, events);
      return;
    }
  }
}

/// §15.3 birth. [partner] is null for the 50% phantom birth. Children of
/// human dynasties get a provisional table name plus a `childName` pending
/// decision (non-blocking rename). With [twins] a second child follows
/// (own gender roll, another name); a computer house announces both in one
/// event, a human one once both are named (see `childName`).
void _birth(GameState state, Person parent, Person? partner, Rng rng,
    List<GameEvent> events, {bool twins = false}) {
  // §14.2 is patrilineal: the child follows the father ([parent], always the
  // male — see the §14.3 loop). Under gender-equal succession a ruling queen
  // keeps her OWN line: when the couple spans a human and a non-human house,
  // the child joins the HUMAN parent's dynasty instead — so she names it (the
  // `childName` prompt routes to her slot below), sees it in her Dynastie
  // sheet, and it inherits her realm. Without this a foreign-married queen's
  // children vanish into the (usually AI) husband's house, leaving her line
  // heirless and her realm doomed to pass to that house (the reported "I
  // killed my husband and was immediately defeated" bug). Male-human and
  // AI-vs-AI couples are unaffected — the father already owns the line.
  var lineParent = parent;
  if (state.genderEqualSuccession && partner != null) {
    final parentHuman =
        state.dynasty(parent.dynasty).status == DynastyStatus.human;
    final partnerHuman =
        state.dynasty(partner.dynasty).status == DynastyStatus.human;
    if (partnerHuman && !parentHuman) lineParent = partner;
  }
  final coParent = identical(lineParent, parent) ? partner : parent;
  final dynasty = state.dynasty(lineParent.dynasty);
  final first = _newChild(state, lineParent, coParent, rng);
  final second =
      twins ? _newChild(state, lineParent, coParent, rng, twinOf: first) : null;

  if (dynasty.status == DynastyStatus.human) {
    // [DESIGNED] A human dynasty names its newborn before the world hears
    // of it. The PUBLIC birth announcement is DEFERRED to that naming
    // decision (resolved at the parent's next turn), so other players see
    // the CHOSEN name — not the provisional table name — and never in the
    // same round the child is born. The parent's own notice is the naming
    // prompt itself; emitting a birth event here would both leak the
    // placeholder name to rivals and announce it a round too early.
    for (final child in [first, if (second != null) second]) {
      final twin = identical(child, first) ? second : first;
      state.pendingDecisions.add(PendingDecision(
        id: 'childname-${child.id}',
        type: 'childName',
        decidingSlot: lineParent.dynasty,
        payload: {
          'childId': child.id,
          'suggestedName': child.name,
          'parent': lineParent.name,
          'partner': coParent?.name,
          'gender': child.gender,
          // Twins point at each other: the birth is announced once, when
          // the later of the two is named.
          if (second != null) 'twinId': twin!.id,
        },
      ));
    }
    return;
  }
  // AI dynasties have no naming step — announce the birth at once.
  events.add(GameEvent(
    year: state.year,
    slot: lineParent.dynasty,
    type: 'birth',
    visibility: EventVisibility.public,
    payload: {
      'parent': lineParent.name,
      'partner': coParent?.name,
      'child': first.name,
      'gender': first.gender,
      if (second != null) 'twin': second.name,
    },
  ));
}

/// One newborn of [lineParent]'s house, linked to both parents. A twin
/// never gets the name of its sibling [twinOf].
Person _newChild(
    GameState state, Person lineParent, Person? coParent, Rng rng,
    {Person? twinOf}) {
  final dynasty = state.dynasty(lineParent.dynasty);
  final gender = rng.nextInt(2);
  final muslim = dynasty.religion == Religion.moslemisch;
  final List<String> names = muslim
      ? (gender == 0 ? ottomanMaleNames : ottomanFemaleNames)
      : (gender == 0 ? europeanMaleNames : europeanFemaleNames);
  // Twins never share a name.
  final pool = twinOf == null
      ? names
      : [for (final n in names) if (n != twinOf.name) n];
  final child = Person(
    id: state.nextPersonId++,
    name: pool[rng.nextInt(pool.length)],
    age: 0, // original left this uninitialized — deliberate fix
    dynasty: lineParent.dynasty,
    gender: gender,
  );
  state.persons[child.id] = child;
  dynasty.memberIds.add(child.id);
  lineParent.childrenIds.add(child.id);
  coParent?.childrenIds.add(child.id);
  return child;
}

/// Design decision (2026-06-10, CHECKLIST resolved-questions log): when a
/// slot's ruler pointer is overwritten — conquest (§11.2), succession or
/// cross-dynasty inheritance (§15.4) — control of the slot follows the new
/// ruler. Without this, a captured human slot would still be dealt to the
/// old player.
///
/// Control follows the RULER, in this priority:
///  1. If the ruler already plays another slot as a human, this slot is
///     played by that same human too — even when the slot's own (home)
///     dynasty has since been flipped to AI by strife/capture/succession
///     crisis. This is the "play the land yourself whenever your own heir
///     is in power" rule: after a couped home dynasty's heir retakes the
///     throne (e.g. by assassinating the AI usurper), the human regains
///     control instead of being locked out of a realm their own ruler holds.
///  2. Otherwise, for a ruler from ANOTHER dynasty, adopt that ruler's home
///     dynasty's status + humanPlayer.
///  3. Otherwise (a home-dynasty ruler with no human sibling slot), leave
///     the slot's own dynasty status authoritative.
void alignSlotControl(GameState state, int slot, int? rulerId) {
  final ruler = state.person(rulerId);
  if (ruler == null) return;
  final dynasty = state.dynasty(slot);

  // 1. Inherit human control from any other slot the same ruler already
  //    plays as a human (same person ⇒ same player).
  for (final realm in state.realms) {
    if (realm.slot == slot || realm.rulerId != rulerId) continue;
    final sibling = state.dynasty(realm.slot);
    if (sibling.status == DynastyStatus.human) {
      dynasty.status = DynastyStatus.human;
      dynasty.humanPlayer = sibling.humanPlayer;
      return;
    }
  }

  // 2./3. No human sibling slot.
  if (ruler.dynasty == slot) return; // home slot — its own status stands
  final home = state.dynasty(ruler.dynasty);
  // A human seat passing under a non-human house (a foreign spouse or other
  // dynasty's ruler inheriting it, §15.4) is a defeat for that player —
  // record WHY so the eventual `humansDefeated` screen says "inherited away"
  // rather than mislabelling it as a war loss.
  if (dynasty.status == DynastyStatus.human &&
      home.status != DynastyStatus.human) {
    state.humanLossReason = 'realmInherited';
  }
  dynasty.status = home.status;
  dynasty.humanPlayer = home.humanPlayer;
}

/// Emits the public `seatLost` event when [slot] just passed OUT of human
/// control through an inheritance (`alignSlotControl`'s cross-dynasty
/// path): the affected player must be told why their realm is suddenly
/// gone — a quiet dynasty-status flip was invisible, especially online.
/// [wasHuman] is the slot's human status BEFORE the ruler change; a slot
/// that stayed (or became) human lost nothing.
void _noteSeatLostEvent(GameState state, int slot, bool wasHuman,
    String? heirName, List<GameEvent> events) {
  if (!wasHuman) return;
  if (state.dynasty(slot).status == DynastyStatus.human) return;
  events.add(GameEvent(
    year: state.year,
    slot: slot,
    type: 'seatLost',
    visibility: EventVisibility.public,
    payload: {
      'reason': 'realmInherited',
      if (heirName != null) 'heir': heirName,
    },
  ));
}

/// Removes [person] from the world and severs the references EVERY removal
/// path must clear: person registry, member list, spouse link, Kurfürst
/// seat, open office chronicle (§17.5). Child links and ruled slots stay
/// the caller's business — succession ([handleDeath]) and the dynasty
/// replacement (§18.5/§19.2 `foundReplacementDynasty`) handle those
/// differently, but must never diverge on THIS part again.
void removePersonFromWorld(
    GameState state, Person person, Rng rng, List<GameEvent> events) {
  state.persons.remove(person.id);
  state.dynasty(person.dynasty).memberIds.remove(person.id);
  state.person(person.spouseId)?.spouseId = null;
  state.kurfuerstenIds.remove(person.id); // seat refilled next round
  closeChronicleIfOfficeHolder(state, person, rng, events);
}

/// Death of any person (§15.4): removes them everywhere; rulers trigger
/// succession across all their slots, office holders get their chronicle
/// closed (§17.5).
void handleDeath(
    GameState state, Person deceased, Rng rng, List<GameEvent> events) {
  final dynasty = state.dynasty(deceased.dynasty);

  removePersonFromWorld(state, deceased, rng, events);
  for (final person in state.persons.values) {
    person.childrenIds.remove(deceased.id);
  }

  final ruledSlots = [
    for (final realm in state.realms)
      if (realm.rulerId == deceased.id) realm.slot,
  ];
  if (ruledSlots.isEmpty) return;

  final heir = _chooseHeirByPriority(state, deceased, dynasty, rng);
  if (heir != null) {
    // §15.5 Islamic succession crisis: a Muslim realm cannot be ruled by a
    // woman — the realm falls to computer control (heir still crowned).
    // Disabled when the game opts into gender-equal succession.
    if (!state.genderEqualSuccession &&
        dynasty.religion == Religion.moslemisch &&
        !heir.isMale &&
        dynasty.status == DynastyStatus.human) {
      state.humanLossReason = 'islamicSuccessionCrisis';
      dynasty.status = DynastyStatus.ai;
      dynasty.humanPlayer = null;
      events.add(GameEvent(
        year: state.year,
        slot: deceased.dynasty,
        type: 'islamicSuccessionCrisis',
        visibility: EventVisibility.public,
        // Always a human loss (the crisis only fires for human realms) —
        // the flag keys the client's "you lost your realm" popup.
        payload: {'heir': heir.name, 'human': true},
      ));
    }
    for (final slot in ruledSlots) {
      final wasHuman = state.dynasty(slot).status == DynastyStatus.human;
      state.realm(slot).rulerId = heir.id;
      alignSlotControl(state, slot, heir.id);
      regenderTitle(state, state.realm(slot));
      _noteSeatLostEvent(state, slot, wasHuman, heir.name, events);
      // Cross-dynasty inheritance (§15.4): the realm passes to another
      // house — the Ottoman guard never follows (§18.4 rework).
      if (heir.dynasty != deceased.dynasty) {
        disbandJanissaries(state, slot, events);
      }
    }
    events.add(GameEvent(
      year: state.year,
      slot: deceased.dynasty,
      type: 'succession',
      visibility: EventVisibility.public,
      payload: {'deceased': deceased.name, 'heir': heir.name},
    ));
    // Cross-dynasty inheritance (the §15.4 spouse path): another house —
    // possibly another PLAYER — just gained whole realms. Announce it
    // from the heir's side so their client can show a prominent popup
    // (a quiet 'succession' line was easy to miss in playtests).
    if (heir.dynasty != deceased.dynasty) {
      events.add(GameEvent(
        year: state.year,
        slot: heir.dynasty,
        type: 'realmInherited',
        visibility: EventVisibility.public,
        payload: {
          'slots': ruledSlots,
          'deceased': deceased.name,
          'heir': heir.name,
        },
      ));
    }
    // A human dynasty picks from a menu — the priority heir is provisional
    // until the decision is resolved (non-blocking).
    final candidateIds = [
      for (final id in dynasty.memberIds)
        if (state.persons[id] case final p? when !isBarredCommoner(state, p))
          id,
    ];
    if (dynasty.status == DynastyStatus.human && candidateIds.length > 1) {
      state.pendingDecisions.add(PendingDecision(
        id: 'heir-${deceased.id}-${state.year}',
        type: 'heirChoice',
        decidingSlot: deceased.dynasty,
        payload: {
          'deceasedName': deceased.name,
          'candidateIds': candidateIds,
          'provisionalHeirId': heir.id,
          'slots': ruledSlots,
        },
      ));
    }
    return;
  }

  // `[DESIGNED 2026-12-04, user request]` Modern: each realm of a house
  // without heirs goes to a new computer house. Under the original rule a
  // random ruler got everything, so a single assassination could make an
  // uninvolved player dominant by pure luck.
  if (!state.isClassic) {
    for (final slot in ruledSlots) {
      replaceExtinctHouse(state, slot, rng, events, deceased: deceased.name);
    }
    return;
  }

  // No eligible heir remains: everything passes to a random other living ruler.
  final livingRulers = <int>{
    for (final realm in state.realms)
      if (realm.rulerId != null && realm.rulerId != deceased.id) realm.rulerId!,
  }.toList();
  if (livingRulers.isEmpty) {
    events.add(GameEvent(
      year: state.year,
      slot: 0,
      type: 'totalExtinction',
      visibility: EventVisibility.public,
    ));
    for (final slot in ruledSlots) {
      state.noteHumanSeatLost(slot, 'dynastyExtinct');
      state.realm(slot).rulerId = null;
    }
    return;
  }
  final inheritor = livingRulers[rng.nextInt(livingRulers.length)];
  for (final slot in ruledSlots) {
    final wasHuman = state.dynasty(slot).status == DynastyStatus.human;
    state.realm(slot).rulerId = inheritor;
    alignSlotControl(state, slot, inheritor);
    regenderTitle(state, state.realm(slot));
    _noteSeatLostEvent(
        state, slot, wasHuman, state.persons[inheritor]?.name, events);
    // Windfall inheritance always crosses houses — the Ottoman guard
    // never follows a new master (§18.4 rework).
    disbandJanissaries(state, slot, events);
  }
  events.add(GameEvent(
    year: state.year,
    slot: deceased.dynasty,
    type: 'dynastyExtinct',
    visibility: EventVisibility.public,
    payload: {
      'deceased': deceased.name,
      'inheritor': state.persons[inheritor]?.name,
    },
  ));
  // The windfall inheritance, announced from the inheritor's side — the
  // gaining player gets a prominent popup (see the succession path).
  final inheritorPerson = state.persons[inheritor];
  if (inheritorPerson != null) {
    events.add(GameEvent(
      year: state.year,
      slot: inheritorPerson.dynasty,
      type: 'realmInherited',
      visibility: EventVisibility.public,
      payload: {
        'slots': ruledSlots,
        'deceased': deceased.name,
        'heir': inheritorPerson.name,
      },
    ));
  }
}

/// §15.4 heir priority: first male child → first male member → spouse →
/// first child → first member → random member. The deceased is already
/// removed from all lists; the spouse may belong to another dynasty (the
/// peaceful inheritance path).
///
/// When the game opts into gender-equal succession the male-priority steps
/// are dropped: the eldest child (any gender) inherits first, then the
/// eldest member, then the spouse — so a daughter inherits ahead of a
/// distant male relative.
///
/// Barred commoners ([isBarredCommoner]) are skipped at every step.
Person? _chooseHeirByPriority(
    GameState state, Person deceased, Dynasty dynasty, Rng? rng) {
  Person? firstAlive(Iterable<int> ids, {bool? male}) {
    for (final id in ids) {
      // [deceased] is already out of every list on the death path; the
      // display query ([presumptiveHeir]) asks while they still live, so
      // the subject is skipped explicitly — nobody inherits from themself.
      if (id == deceased.id) continue;
      final p = state.persons[id];
      if (p != null &&
          !isBarredCommoner(state, p) &&
          (male == null || p.isMale == male)) {
        return p;
      }
    }
    return null;
  }

  final spouse = state.person(deceased.spouseId);
  final heirSpouse =
      spouse != null && isBarredCommoner(state, spouse) ? null : spouse;
  // §14.2 (patrilineal): the couple's shared children list hangs on the
  // HUSBAND (the original clears the wife's pointer at the wedding). The
  // clone keeps the mother-child links for the family display, but
  // succession must not read them for a married woman: her death would
  // otherwise crown a son ahead of her widower, who per §15.4 is the
  // rightful heir (rank 3) once her own house holds no male. Filtering here
  // (not at birth) also fixes running games whose saves carry the double
  // links.
  //
  // Under gender-equal succession a ruling queen keeps her OWN line (see
  // _birth / marry): children born into HER dynasty still inherit her realm,
  // but the husband's-line children (double-linked for the family display,
  // yet members of HIS house) never do — so her widower still ranks ahead of
  // the couple's patrilineal son. With the setting off, every child of a
  // married woman hangs on the husband, so this collapses to the faithful
  // §14.2 "no children" behaviour.
  final List<int> children;
  if (!deceased.isMale && spouse != null) {
    children = state.genderEqualSuccession
        ? [
            for (final id in deceased.childrenIds)
              if (state.persons[id]?.dynasty == deceased.dynasty) id
          ]
        : const <int>[];
  } else {
    children = deceased.childrenIds;
  }
  final heir = state.genderEqualSuccession
      ? firstAlive(children) ?? firstAlive(dynasty.memberIds) ?? heirSpouse
      : firstAlive(children, male: true) ??
          firstAlive(dynasty.memberIds, male: true) ??
          heirSpouse ??
          firstAlive(children) ??
          firstAlive(dynasty.memberIds);
  if (heir != null) return heir;
  // The random fallback needs an RNG; the display query passes none and
  // reports "no heir" instead of inventing one.
  if (rng == null) return null;
  final candidates = [
    for (final id in dynasty.memberIds)
      if (id != deceased.id &&
          !isBarredCommoner(state, state.persons[id]!))
        id,
  ];
  if (candidates.isEmpty) return null;
  return state.persons[candidates[rng.nextInt(candidates.length)]];
}

/// The heir the §15.4 chain would crown if the ruler of [slot] died right
/// now — a pure display query (Stammbaum, Dynastie sheet), never part of a
/// rules path. Returns null when the chain lands on the engine's random
/// fallback (no ranked candidate) or the realm has no living ruler.
Person? presumptiveHeir(GameState state, int slot) {
  final ruler = state.persons[state.realm(slot).rulerId];
  if (ruler == null) return null;
  return _chooseHeirByPriority(
      state, ruler, state.dynasty(ruler.dynasty), null);
}
