import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import 'event_feed.dart';
import 'turn_report.dart';
import 'war_report.dart';

/// After the handoff: one dialog with the §21.1 turn-start status report
/// ("Sie sind am Zug!" — income, popularity, buildable fields) and the
/// events since the last turn below it (user tests 2026-12-04: two modal
/// summaries in a row were one too many), then every pending decision
/// addressed to [slot] (marriage consent, baby names, …), then the
/// standalone drama popups (assassinations, coronation). The popups come
/// last so a coronation never pops up before the recap line announcing
/// the election.
///
/// During a war the player is a combatant in, that whole sequence is
/// replaced by a single war report of the opponent's actions since this
/// side last acted (battles, plunders, the round's outcome): the routine
/// status/popularity popup and the recap card are noise mid-war, and
/// showing them every round was the reported online-war annoyance. The
/// recap baseline already advances per war round (server + controller), so
/// the report holds only the latest round, never the whole war.
///
/// Before the rounds and in the settlement a combatant only gets their
/// decisions: it is not their turn, and every further attack would repeat
/// the whole sequence (user report 2026-12-03). The rest keeps until then,
/// as the recap baseline stays put.
Future<void> showRecapAndDecisions(
  BuildContext context,
  GameController controller,
  int slot,
) async {
  // A seat overrun in a war only gets its "Reich verloren!" popup: the
  // realm belongs to the computer now, there is no turn to report on.
  final fallen = controller.fallenSeatEvent;
  if (fallen != null && controller.fallenSeat == slot) {
    await _dramaOnce(context, controller, [fallen], slot);
    controller.fallenSeatShown();
    return;
  }
  final war = controller.state.activeWar;
  if (war != null && war.isParticipant(slot)) {
    if (war.phase == gc.WarPhase.rounds) {
      final report = roundReportEvents(war, controller.warRecapFor(slot));
      await showWarReport(
        context,
        report,
        viewerSlot: slot,
        state: controller.visibleState,
        title: tr('dec.roundReport'),
      );
      // A capture or a lost realm in the report must not pop up again.
      controller.dramaMemory.markEvents(controller.state, slot, report);
      if (!context.mounted) return;
    }
    // A round may have resolved a ruler capture: surface its coercion
    // choices now rather than deferring them to a non-war turn.
    await promptDecisionsFor(context, controller, slot);
    return;
  }
  // Taken before the report marks it seen: the popups below need it too.
  final recap = controller.recapFor(slot);
  final year = controller.state.year;
  // A turn that resumes after a war in the same year had its report
  // already (online test 2026-12-04): only the news since then.
  if (controller.state.realm(slot).isVacant ||
      controller.turnReports.shown(slot, year)) {
    await showRecapCard(context, controller, slot);
  } else {
    controller.markRecapSeen(slot);
    controller.turnReports.remember(slot, year);
    await showTurnReport(context, controller, slot, recap: recap);
  }
  if (!context.mounted) return;
  await promptDecisionsFor(context, controller, slot);
  if (!context.mounted) return;
  await _dramaOnce(context, controller, recap, slot);
}

/// Drama popups for [events] that this seat has not seen yet — the online
/// overview may have shown a coronation already (one shared record).
Future<void> _dramaOnce(
  BuildContext context,
  GameController controller,
  List<gc.GameEvent> events,
  int slot,
) async {
  final memory = controller.dramaMemory;
  final fresh = memory.unshown(controller.state, slot, events);
  memory.markEvents(controller.state, slot, events);
  await showDramaPopupsFor(context, fresh, slot);
}

/// The subset of [events] that belongs to [war] — the round report must
/// only carry the player's OWN war.
///
/// `[FIX 2026-08-24, user report]` The report used to render the whole
/// recap, and half of its event types (`winterEndsWar`, `warDraw`,
/// `warWon`, `peaceAgreed`, `realmOverrun`, …) are PUBLIC: any foreign
/// war — an AI-vs-AI war fast-forwarded into its 20th round while the
/// player was away — popped "Der Krieg musste wegen des hereinbrechenden
/// Winters beendet werden" at the start of the player's own, still
/// running war. Foreign war news belongs in the event feed, not in this
/// round's battle report.
///
/// A war-ending event of the player's own war can never reach here (the
/// war would no longer be in its rounds phase), so an event that names no
/// participant at all — `winterEndsWar` carries neither slot nor payload —
/// is by definition somebody else's.
List<gc.GameEvent> roundReportEvents(
  gc.ActiveWar war,
  Iterable<gc.GameEvent> events,
) => [
  for (final e in events)
    if (_partOfWar(war, e)) e,
];

bool _partOfWar(gc.ActiveWar war, gc.GameEvent event) {
  if (war.isParticipant(event.slot)) return true;
  if (event.participants.any(war.isParticipant)) return true;
  // War-ending events report at world level (slot 0); their tally names
  // the two sides.
  final summary = (event.payload['summary'] as Map?)?.cast<String, dynamic>();
  if (summary != null) {
    return war.isParticipant(summary['attackerSlot'] as int? ?? 0) ||
        war.isParticipant(summary['defenderSlot'] as int? ?? 0);
  }
  return false;
}

/// Prompts every pending decision addressed to [slot], in order. Used at
/// turn start — and right after a war resolution, so a victor's coercion
/// options (forced abdication, Kurfürst seat strip, …) appear immediately
/// instead of waiting for the next turn.
///
/// A player can control several slots (cross-dynasty inheritance, §15.4);
/// their turns come in slot order. Decisions raised for ANY of their slots
/// surface at the player's FIRST handoff — otherwise a death at the home
/// slot would let them rule the inherited realms for whole turns before
/// hearing of it or choosing the heir.
Future<void> promptDecisionsFor(
  BuildContext context,
  GameController controller,
  int slot, {
  Set<String>? postponed,
}) async {
  // Decisions put off in this run ("decide later") — still pending, but
  // asking again at once would trap the player in the dialog.
  final skip = postponed ?? <String>{};
  while (true) {
    if (!context.mounted) return;
    final decisions = controller.state.pendingDecisions
        .where(
          (d) =>
              !skip.contains(d.id) &&
              !(d.type == 'relocateCapital' &&
                  gc.seatChoiceBlocked(controller.state, d.decidingSlot)) &&
              (d.decidingSlot == slot ||
                  _sameHumanPlayer(controller.state, d.decidingSlot, slot)),
        )
        .toList();
    if (decisions.isEmpty) return;
    try {
      await _promptDecision(context, controller, decisions.first, skip);
    } on gc.ActionException catch (e) {
      // Online the answer can be rejected or get lost: it stays open.
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
  }
}

/// Decisions answered by tapping a tile: they need a screen with a map.
bool decisionNeedsMap(gc.PendingDecision decision) =>
    decision.type == 'relocateCapital' || decision.type == 'troopTransfer';

/// Own tiles of [slot] that may carry the royal seat (§6.2).
Set<int> seatCandidates(gc.GameState state, int slot) {
  final map = state.map;
  return {
    for (var i = 0; i < map.owner.length; i++)
      if (map.owner[i] == slot && gc.Building.isSeat(map.building[i])) i,
  };
}

/// Asks [slot] for the seat that replaces a lost one. With [cancellable]
/// (off-turn viewer) the choice may wait; returns whether it was made.
Future<bool> promptSeatChoice(
  GameController controller,
  int slot, {
  bool cancellable = false,
}) async {
  final decision = controller.state.pendingDecisions
      .where((d) => d.type == 'relocateCapital' && d.decidingSlot == slot)
      .firstOrNull;
  if (decision == null) return true;
  final candidates = seatCandidates(controller.state, slot);
  final pick = candidates.isEmpty
      ? null
      : await controller.pickSeatOnMap(
          hint: tr('dec.relocateSeatMapHint'),
          candidates: candidates,
          cancellable: cancellable,
        );
  if (pick == null && cancellable) return false;
  await controller.resolveDecision(decision.id, slot, {
    if (pick != null) 'x': pick.$1,
    if (pick != null) 'y': pick.$2,
  });
  return true;
}

bool _sameHumanPlayer(gc.GameState state, int a, int b) {
  final da = state.dynasty(a);
  final db = state.dynasty(b);
  return da.status == gc.DynastyStatus.human &&
      db.status == gc.DynastyStatus.human &&
      da.humanPlayer != null &&
      da.humanPlayer == db.humanPlayer;
}

/// Gender glyph for a dynasty member: ♂ / ♀, falling back to a neutral
/// person icon when the member is unknown. Used wherever members are
/// listed or offered (heir choice, elector vote, bribe electors) so the
/// player always sees a member's gender.
Widget _genderIcon(gc.Person? p, {double size = 24}) {
  return Icon(
    p == null ? Icons.person : (p.isMale ? Icons.male : Icons.female),
    size: size,
  );
}

/// A gender glyph followed by the member's label — the row body for
/// [SimpleDialogOption]s that offer dynasty members.
Widget _genderedOption(gc.Person? p, String text) {
  return Row(
    children: [
      _genderIcon(p),
      const SizedBox(width: 12),
      Expanded(child: Text(text)),
    ],
  );
}

Future<void> _promptDecision(
  BuildContext context,
  GameController controller,
  gc.PendingDecision decision,
  Set<String> postponed,
) async {
  final state = controller.state;
  final p = decision.payload;

  switch (decision.type) {
    case 'troopTransfer':
      final troop = gc.Troop.fromJson(
        (p['sourceTroop'] as Map).cast<String, dynamic>(),
      );
      final map = state.map;
      final candidateIndices = <int>{};
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          if (map.ownerAt(x, y) == decision.decidingSlot) {
            candidateIndices.add(map.index(x, y));
          }
        }
      }
      // Announce the gift first, then let the player tap its station on the
      // map — a realm owns hundreds of tiles by mid-game, far more than any
      // coordinate list can usefully offer. Skipping the pick (or owning no
      // tile at all) stations the unit at the capital, as the engine's
      // fallback does.
      await _info(
        context,
        tr('dec.troopTransferTitle'),
        tr('dec.troopTransferBody', {
          'source': realmName(p['sourceSlot'] as int),
          'name': troop.name,
          'men': troop.men,
        }),
      );
      final pick = candidateIndices.isEmpty
          ? null
          : await controller.pickSeatOnMap(
              hint: tr('dec.troopTransferMapHint'),
              candidates: candidateIndices,
              // The recipient usually owns hundreds of tiles — a pulsing
              // gold ring on every one of them is just noise.
              highlightCandidates: false,
              // Skippable: the engine stations an unplaced gift at the
              // capital. Without the banner's cancel button the "skip"
              // branch below was unreachable — and since a tile pick also
              // blocks "Zug beenden", the player was stuck until they
              // tapped somewhere on their own land.
              cancellable: true,
            );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        if (pick != null) 'x': pick.$1,
        if (pick != null) 'y': pick.$2,
      });

    case 'marriageConsent':
      final proposer = state.persons[p['proposerId'] as int];
      final target = state.persons[p['targetId'] as int];
      // Name the proposer's land and age: a marriage is the main peaceful
      // path to inheriting realms (§14), so the target must know which
      // realm they are tying their line to before accepting.
      final proposerLine = proposer == null
          ? '?'
          : tr('dec.proposerLine', {
              'name': proposer.name,
              'realm': realmName(proposer.dynasty),
              'age': proposer.age,
            });
      final accept = await _yesNo(
        context,
        tr('dec.marriageProposalTitle'),
        tr('dec.marriageProposalBody', {
          'proposer': proposerLine,
          'target': target?.name ?? '?',
        }),
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'accept': accept,
      });

    case 'heirChoice':
      final candidates = (p['candidateIds'] as List)
          .cast<int>()
          .where((id) => state.persons[id] != null)
          .toList();
      if (candidates.isEmpty) {
        // Everyone died in the meantime (disease): keep the provisional
        // heir instead of showing an undismissable empty dialog.
        await controller.resolveDecision(decision.id, decision.decidingSlot, {
          'heirId': p['provisionalHeirId'],
        });
        return;
      }
      final heir = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (context) => PopScope(
          canPop: false,
          child: SimpleDialog(
            // Doubles as the death notice: this dialog is the first thing the
            // player sees after the loss, possibly while seated at another of
            // their slots.
            title: Text(tr('dec.heirChoiceTitle', {'name': p['deceasedName']})),
            children: [
              for (final id in candidates)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, id),
                  child: _genderedOption(
                    state.persons[id],
                    tr('dec.personWithAge', {
                      'name': state.persons[id]!.name,
                      'age': state.persons[id]!.age,
                    }),
                  ),
                ),
            ],
          ),
        ),
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'heirId': heir ?? p['provisionalHeirId'],
      });

    case 'warPlan':
      final war = state.activeWar;
      if (war == null ||
          war.phase != gc.WarPhase.preparation ||
          !war.isParticipant(decision.decidingSlot)) {
        // The war is gone (or already running) — clear the stale choice.
        await controller.resolveDecision(
          decision.id,
          decision.decidingSlot,
          const {},
        );
        return;
      }
      final attackerRole = p['role'] == 'attacker';
      final opponent = realmName(
        (attackerRole ? p['defenderSlot'] : p['attackerSlot']) as int? ?? 0,
      );
      // Answering can start the war at once, and mobilizing ends there: let
      // the player arm first.
      final canMobilize = gc.mayMobilize(state, decision.decidingSlot);
      final live = await _yesNoLater(
        context,
        attackerRole
            ? tr('dec.warDeclaredTitle')
            : tr('dec.warDeclarationTitle'),
        tr('dec.warPlanBody', {
              'declaration': attackerRole
                  ? tr('dec.warPlanYouDeclared', {'realm': opponent})
                  : tr('dec.warPlanEnemyDeclared', {'realm': opponent}),
            }) +
            (canMobilize ? tr('dec.warPlanMobilize') : ''),
        later: canMobilize ? tr('dec.warPlanLater') : null,
      );
      if (live == null) {
        postponed.add(decision.id);
        return;
      }
      // Online duel scheduling: a live commander proposes start times.
      // Local hot-seat skips this — both players sit at the device, the
      // war starts as soon as both have chosen.
      List<int>? slots;
      if (live && controller.isOnline && context.mounted) {
        // The opponent may have answered first — show which hours suit them
        // so the second answer can actually match one (user request
        // 2026-08-09). Both sides' proposals live in the shared war state.
        final enemySlot = war.opponentOf(decision.decidingSlot);
        slots = await askWarStartSlots(
          context,
          controller.turnTimeoutHours,
          opponentSlots: war.planSlots[enemySlot] ?? const [],
          opponentAnswered: war.planAnsweredSlots.contains(enemySlot),
          opponentDelegated: war.autoSlots.contains(enemySlot),
        );
      }
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'auto': !live,
        if (slots != null && slots.isNotEmpty) 'slots': slots,
      });
      // Online: confirm the outcome in-app. Whoever answers second (usually
      // the defender) learns the matched appointment right away; the first
      // to answer sees their choice was saved while the opponent still owes
      // theirs. A no-overlap result reads the same as "still waiting" from
      // here (the opponent's pending answer is hidden) — the wording covers
      // both, and the server's push carries the final "fixed" word.
      if (live && controller.isOnline && context.mounted) {
        final agreedMs = controller.state.activeWar?.scheduledStartMs;
        // With the appointment comes the opening mover (`[DESIGNED
        // 2026-08-24, user request]`): the side that answers second reads
        // it here, the other one in the preparation panel's status line.
        final firstSlot = gc.warFirstActingSlot(controller.state);
        // The war interrupts the own year's turn (online test 2026-12-04:
        // players felt thrown out) — it is not lost.
        final resumes = controller.ownedSlots.contains(
          controller.state.currentPlayer,
        );
        await _info(
          context,
          tr('dec.warStartTitle'),
          (agreedMs != null && agreedMs > 0
                  ? tr('dec.warStartConfirmed', {
                          'time': formatWarStartTime(agreedMs),
                        }) +
                        switch (firstSlot) {
                          null => '',
                          final s when s == decision.decidingSlot =>
                            tr('dec.warStartYouFirst'),
                          final s => tr('dec.warStartEnemyFirst', {
                            'realm': realmName(s),
                          }),
                        }
                  : tr('dec.warStartSaved')) +
              (resumes ? ' ${tr('war.turnResumesAfterWar')}' : ''),
        );
      }

    case 'warDefense':
      final war = state.activeWar;
      if (war == null || war.defenderSlot != decision.decidingSlot) {
        // The war ended before the choice was made — clear it silently.
        await controller.resolveDecision(
          decision.id,
          decision.decidingSlot,
          const {},
        );
        return;
      }
      final attacker = realmName(p['attackerSlot'] as int? ?? 0);
      final defend = await _yesNo(
        context,
        tr('dec.warDeclarationTitle'),
        tr('dec.warDefenseBody', {'realm': attacker}),
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'defend': defend,
      });

    case 'childName':
      final child = state.persons[p['childId'] as int];
      final isBoy = child == null || child.isMale;
      final name = await _askText(
        context,
        isBoy ? tr('dec.childBornBoy') : tr('dec.childBornGirl'),
        // Per-game setup option: an empty field instead of the suggestion.
        state.suggestChildNames ? p['suggestedName'] as String? ?? '' : '',
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'name': name,
      });

    case 'electorVote':
      final finalists = (p['finalistIds'] as List).cast<int>();
      final bribes = (p['bribes'] as Map?)?.cast<String, dynamic>() ?? {};
      final vote = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (context) => PopScope(
          canPop: false,
          child: SimpleDialog(
            title: Text(tr('dec.electionVoteTitle')),
            children: [
              for (final id in finalists)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, id),
                  child: _genderedOption(
                    state.persons[id],
                    tr('dec.electionCandidate', {
                      'name': state.persons[id]?.name ?? '?',
                      'amount': bribes['$id'] ?? 0,
                    }),
                  ),
                ),
            ],
          ),
        ),
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'finalistId': vote ?? finalists.first,
      });

    case 'electionBribe':
      final electors = bribeTargets(
        state,
        p['finalistId'] as int,
        (p['electorIds'] as List).cast<int>(),
      );
      final gifts = <Map<String, dynamic>>[];
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => PopScope(
            canPop: false,
            child: _BribeDialog(
              controller: controller,
              slot: decision.decidingSlot,
              electorIds: electors,
              rivalId: [
                ...?state.activeElection?.finalistIds,
              ].where((id) => id != p['finalistId']).firstOrNull,
              onSubmit: gifts.addAll,
            ),
          ),
        );
      }
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'gifts': gifts,
      });

    case 'coercion':
      final captured = state.persons[p['capturedRulerId'] as int];
      // Full-sentence keys per option: the verb phrase sits at the end in
      // German but mid-sentence in English, so a shared template won't do.
      final params = {'name': captured?.name ?? '?', 'option': p['option']};
      final question = switch (p['option']) {
        'convertOrDie' => tr('dec.coerceConvertOrDie', params),
        'forcedMarriage' => tr('dec.coerceForcedMarriage', params),
        'abdication' => tr('dec.coerceAbdication', params),
        'stripSeat' => tr('dec.coerceStripSeat', params),
        _ => tr('dec.coerceOther', params),
      };
      final apply = await _yesNo(context, tr('dec.coercionTitle'), question);
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'apply': apply,
      });

    case 'convertOrDie':
      final accept = await _yesNo(
        context,
        tr('dec.convertOrDieTitle'),
        tr('dec.convertOrDieBody'),
      );
      await controller.resolveDecision(decision.id, decision.decidingSlot, {
        'accept': accept,
      });

    case 'relocateCapital':
      // Free, and not dismissible on the own turn.
      await promptSeatChoice(controller, decision.decidingSlot);

    default:
      // Unknown decision type: resolve with the empty choice (the rules
      // fall back to defaults) rather than soft-locking the game.
      await controller.resolveDecision(
        decision.id,
        decision.decidingSlot,
        const {},
      );
  }
}

const _weekdayKeys = [
  'dec.weekdayMon',
  'dec.weekdayTue',
  'dec.weekdayWed',
  'dec.weekdayThu',
  'dec.weekdayFri',
  'dec.weekdaySat',
  'dec.weekdaySun',
];

/// A duel start instant (epoch ms UTC) in the device's local time —
/// "Heute 18:00", "Morgen 03:00", else "Mi 14:00".
///
/// An instant that has PASSED reads "jeden Moment" instead of a clock
/// time (`[FIX 2026-08-08]`, user report): the first offered slot is
/// "sofort" = the top of the answering side's CURRENT hour, so an
/// agreement on it is by construction already in the past — the panel
/// then announced "Krieg startet um 20:00" at 20:40, which reads like a
/// missed appointment instead of "the server fires it on its next sweep".
String formatWarStartTime(int epochMs) {
  final local = DateTime.fromMillisecondsSinceEpoch(
    epochMs,
    isUtc: true,
  ).toLocal();
  final now = DateTime.now();
  if (!local.isAfter(now)) return tr('dec.warStartImminent');
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final dayLabel = day == today
      ? tr('dec.today')
      : day == today.add(const Duration(days: 1))
      ? tr('dec.tomorrow')
      : tr(_weekdayKeys[local.weekday - 1]);
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return tr('dec.warStartTime', {'day': dayLabel, 'time': '$hh:$mm'});
}

/// Online duel scheduling: the live commander ticks the times that suit
/// them — "sofort" (the top of the CURRENT hour) plus the following full
/// hours, hourly over the turn timer window (capped at 24 entries; no timer
/// offers 24 h). Full UTC hours, so both players' proposals land on
/// identical instants and can match; shown in local time. Because "sofort"
/// is pinned to the current hour, two sides only agree on it when both
/// answer within the same hour — a late answer can no longer start the duel
/// at an arbitrary future instant. Returns epoch ms; an empty selection
/// proposes nothing — the fallback deadline governs. Null = cancelled (the
/// re-scheduling path from the war panel leaves the stored offer alone).
///
/// `[DESIGNED 2026-08-09, user request]` Re-openable during the whole
/// preparation window (war panel → "Zeiten anpassen"): [initial] pre-ticks
/// this side's current offer, and [opponentSlots] marks the times the
/// OPPONENT already accepted — without that hint two players who missed
/// each other had to guess blindly which hour to add.
///
/// [opponentDelegated] (`[DESIGNED 2026-10-04, user request]`): the
/// opponent let the computer command — their (kept) offer no longer
/// matters, and this side's EARLIEST pick becomes the war start.
Future<List<int>?> askWarStartSlots(
  BuildContext context,
  int? turnTimeoutHours, {
  Iterable<int> initial = const [],
  Iterable<int> opponentSlots = const [],
  bool opponentAnswered = false,
  bool opponentDelegated = false,
  bool cancellable = false,
}) async {
  final now = DateTime.now().toUtc();
  final currentHour = DateTime.utc(now.year, now.month, now.day, now.hour);
  final nowMs = currentHour.millisecondsSinceEpoch;
  final count = turnTimeoutHours == null ? 24 : turnTimeoutHours.clamp(1, 24);
  final offered = [
    for (var i = 0; i < count; i++)
      currentHour.add(Duration(hours: i)).millisecondsSinceEpoch,
  ];
  final enemy = opponentDelegated ? <int>{} : opponentSlots.toSet();
  // A previously offered hour that has since rolled out of the window can
  // no longer be re-ticked — keep only what is still offerable.
  final picked = initial.where(offered.contains).toSet();
  final result = await showDialog<List<int>>(
    context: context,
    barrierDismissible: cancellable,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(tr('dec.warStartTitle')),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(tr('dec.warStartHint')),
              ),
              // What the opponent offered, stated up front: "they have not
              // chosen yet" vs. "these hours suit them" — the ticks below
              // carry the same information per row.
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  !opponentAnswered
                      ? tr('dec.warStartEnemyPending')
                      : opponentDelegated
                      ? tr('dec.warStartEnemyDelegated')
                      : enemy.isEmpty
                      ? tr('dec.warStartEnemyNoTimes')
                      : tr('dec.warStartEnemyTimes'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              for (final ms in offered)
                CheckboxListTile(
                  dense: true,
                  value: picked.contains(ms),
                  title: Text(
                    ms == nowMs
                        ? tr('dec.warStartNow')
                        : formatWarStartTime(ms),
                  ),
                  // The opponent's accepted hours are flagged per row, so a
                  // matching pick is one glance away.
                  secondary: enemy.contains(ms)
                      ? Tooltip(
                          message: tr('dec.warStartEnemyFits'),
                          // A check mark — `dec.warStartEnemyTimes` above
                          // tells the player to look for exactly that.
                          child: const Icon(Icons.check, size: 20),
                        )
                      : null,
                  onChanged: (v) => setState(
                    () => v == true ? picked.add(ms) : picked.remove(ms),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          if (cancellable)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('dec.cancel')),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, picked.toList()..sort()),
            child: Text(
              picked.isEmpty ? tr('dec.warStartNoProposal') : tr('dec.confirm'),
            ),
          ),
        ],
      ),
    ),
  );
  return result;
}

Future<bool> _yesNo(BuildContext context, String title, String message) async =>
    await _yesNoLater(context, title, message) ?? false;

/// Yes/no with an optional [later] button, which returns null.
Future<bool?> _yesNoLater(
  BuildContext context,
  String title,
  String message, {
  String? later,
}) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          if (later != null)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(later),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('dec.no')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('dec.yes')),
          ),
        ],
      ),
    ),
  );

/// A single-button information dialog (acknowledge only).
Future<void> _info(BuildContext context, String title, String message) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('dec.ok')),
          ),
        ],
      ),
    );

Future<String> _askText(
  BuildContext context,
  String title,
  String initial,
) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: gc.maxNameLength,
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  return result ?? initial;
}

/// The electors worth bribing: finalists vote for themselves (§17.3), so a
/// gift to yourself or to your rival only burns money.
@visibleForTesting
List<int> bribeTargets(
  gc.GameState state,
  int finalistId,
  List<int> electorIds,
) {
  final finalists = {finalistId, ...?state.activeElection?.finalistIds};
  return [
    for (final id in electorIds)
      if (!finalists.contains(id)) id,
  ];
}

/// Bribery dialog of a human Kaiser/Sultan finalist (§17.3): one slider
/// amount per elector, bounded by the treasury.
class _BribeDialog extends StatefulWidget {
  const _BribeDialog({
    required this.controller,
    required this.slot,
    required this.electorIds,
    required this.onSubmit,
    this.rivalId,
  });

  final GameController controller;

  /// The other finalist, named so the player knows whom they run against.
  final int? rivalId;

  /// The deciding finalist's slot — whose treasury pays the bribes.
  final int slot;
  final List<int> electorIds;
  final void Function(List<Map<String, dynamic>>) onSubmit;

  @override
  State<_BribeDialog> createState() => _BribeDialogState();
}

class _BribeDialogState extends State<_BribeDialog> {
  late final Map<int, int> _amounts = {
    for (final id in widget.electorIds) id: 0,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final treasury = widget.controller.state.realm(widget.slot).treasury;
    // You can only ever spend what you actually have — a treasury in the red
    // (e.g. after a lost war's reparations) affords no bribe, but the dialog
    // must stay confirmable (with zero) so the election can proceed instead
    // of soft-locking the finalist with a permanently disabled button.
    final affordable = treasury > 0 ? treasury : 0;
    final spent = _amounts.values.fold(0, (a, b) => a + b);
    final remaining = affordable - spent;
    final broke = affordable <= 0;
    final rival = widget.controller.state.persons[widget.rivalId];
    return AlertDialog(
      title: Text(tr('dec.bribeTitle')),
      // A per-elector slider stacked over its own row so nothing is crammed
      // side by side (long names + six-digit amounts used to overflow narrow
      // phones); the amount can never exceed the budget, so the confirm button
      // is always enabled.
      // One scrolling ListView (the budget line is its first item): a single
      // viewport keeps the layout bounded on any screen and scrolls when many
      // electors don't fit.
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (rival != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  tr(rival.isMale ? 'dec.bribeRival' : 'dec.bribeRivalF', {
                    'name': rival.name,
                    'realm': realmName(rival.dynasty),
                  }),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                broke
                    ? tr('dec.bribeBroke')
                    : tr('dec.bribeBudget', {
                        'spent': spent,
                        'remaining': remaining,
                      }),
                style: theme.textTheme.bodyMedium,
              ),
            ),
            if (widget.electorIds.isEmpty)
              Text(
                tr('dec.bribeNoTargets'),
                style: theme.textTheme.bodyMedium,
              ),
            for (final id in widget.electorIds)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _genderIcon(
                          widget.controller.state.persons[id],
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.controller.state.persons[id]?.name ?? '?',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_amounts[id]} T',
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    Slider(
                      value: _amounts[id]!.clamp(0, affordable).toDouble(),
                      // Cap this elector at whatever is still unspent, so the
                      // total can never exceed the treasury.
                      max: broke
                          ? 1
                          : (_amounts[id]! + remaining)
                                .clamp(1, affordable)
                                .toDouble(),
                      onChanged: broke
                          ? null
                          : (v) => setState(
                              () => _amounts[id] = v
                                  .round()
                                  // Never exceed this elector's share of the
                                  // remaining budget (guards the max=1 floor
                                  // when the treasury is fully committed).
                                  .clamp(0, _amounts[id]! + remaining),
                            ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () {
            widget.onSubmit([
              for (final e in _amounts.entries)
                if (e.value > 0) {'electorId': e.key, 'amount': e.value},
            ]);
            Navigator.pop(context);
          },
          child: Text(
            broke || spent == 0 ? tr('dec.bribeNone') : tr('dec.confirm'),
          ),
        ),
      ],
    );
  }
}
