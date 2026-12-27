import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart' show realmName, troopClassInitial, troopClassName;
import '../l10n/strings.dart' show tr;
import '../l10n/tile_labels.dart' show tileLocation;
import '../game/war_annex.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'decisions.dart'
    show askWarStartSlots, formatWarStartTime, promptDecisionsFor;
import 'menus.dart' show showMilitaryMenu;
import 'toast_stack.dart' show showGameToast;
import 'war_attack_confirm.dart';
import 'war_report.dart';

/// In-war controls (§11.2): unit selection (tap a unit on the map or via
/// the „Truppen" sheet), march/attack by tapping a target on the map,
/// plunder, peace wish, end round — and the claim-settlement controls of
/// a limited victory. Battle and plunder results appear as report popups.
///
/// Docked full-width at the BOTTOM of the screen (above the status row),
/// visually extending the category bar instead of floating over the map.
/// Collapsible to its header line (opponent, round) so the map gets the
/// full height back on small screens.
class WarPanel extends StatefulWidget {
  const WarPanel({super.key, required this.controller, this.offline = false});

  final GameController controller;

  /// The connection to the server is lost while the opponent moves.
  final bool offline;

  @override
  State<WarPanel> createState() => _WarPanelState();
}

class _WarPanelState extends State<WarPanel> {
  bool _prepCollapsed = false;

  /// The claim selection was pre-filled for the current settlement.
  bool _settlementPrefilled = false;

  /// Chip of each own troop in the preparation list, to scroll to it.
  final Map<int, GlobalKey> _prepChipKeys = {};
  int? _prepScrolledTo;

  GameController get controller => widget.controller;

  /// The war-start preparation window for the seated player's own war
  /// side ([GameController.warPrepSlot]): answer the warPlan decision and
  /// line up every troop INDIVIDUALLY (hold / attack) on the visible map
  /// — user rule 2026-07-13, replacing the old all-troops stance choice.
  /// Stays available after this side answered (online the war may only
  /// start hours later at the agreed time) and inside the read-only
  /// off-turn viewer, where stance orders are the one allowed action.
  ///
  /// `[DESIGNED 2026-08-09, user request]` Everything about the plan stays
  /// REVISABLE until the duel begins (`WarPrepPlan`): switch between
  /// commanding live and the autopilot, and — online — re-open the time
  /// picker to widen the offer when no common hour was found. The panel also
  /// states whether the opponent has chosen yet and which hours suit them,
  /// so nobody has to guess.
  ///
  /// `[REDESIGNED 2026-08-13, user request]` The window used to stack three
  /// explanatory paragraphs above the controls — too much text over the map.
  /// It now reads like the round panel: a header line (opponents, help ⓘ,
  /// collapse), ONE color-coded status banner (start time / who is missing),
  /// then the two controls (command mode + times, troop stances). The full
  /// explanation moved behind the header's ⓘ.
  Widget _preparation(BuildContext context, gc.ActiveWar war, int slot) {
    final theme = Theme.of(context);
    final state = controller.state;
    final realm = state.realm(slot);
    final enemySlot = war.opponentOf(slot);
    // Whether THIS side still owes its warPlan answer. Online the
    // opponent's pending decision is filtered out of the visible state,
    // so the scan only ever finds our own.
    final owesPlan = state.pendingDecisions.any(
      (d) => d.type == 'warPlan' && d.decidingSlot == slot,
    );
    final selected = controller.selectedWarUnit;
    final selectedTroop = selected != null && selected < realm.troops.length
        ? realm.troops[selected]
        : null;

    _scrollToPrepChip(_prepCollapsed ? null : selected);

    final header = Padding(
      padding: const EdgeInsets.only(left: 12, right: 4),
      child: Row(
        children: [
          const Icon(Icons.military_tech, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              tr('war.prepVs', {
                'attacker': realmName(war.attackerSlot),
                'defender': realmName(war.defenderSlot),
              }),
              style: theme.textTheme.titleSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            tooltip: tr('war.prepHelpTooltip'),
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showPrepHelp(context),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            tooltip: _prepCollapsed
                ? tr('war.openMenuTooltip')
                : tr('war.collapse'),
            icon: Icon(_prepCollapsed ? Icons.expand_more : Icons.expand_less),
            onPressed: () => setState(() => _prepCollapsed = !_prepCollapsed),
          ),
        ],
      ),
    );

    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            _prepStatusBanner(theme, war, slot, owesPlan: owesPlan),
            // Online the war takes the seat away mid-turn: players thought
            // their year's turn was lost (online test 2026-12-04).
            if (!owesPlan &&
                controller.isOnline &&
                controller.ownedSlots.contains(state.currentPlayer))
              _banner(
                theme,
                Icons.update,
                tr('war.turnResumesAfterWar'),
                background: theme.colorScheme.surface,
                foreground: theme.colorScheme.onSurfaceVariant,
              ),
            if (!_prepCollapsed) ...[
              if (owesPlan)
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 6),
                  child: FilledButton(
                    onPressed: () =>
                        promptDecisionsFor(context, controller, slot),
                    child: Text(tr('war.choose')),
                  ),
                )
              else
                _planRevision(context, war, slot),
              // An open gift arrives by itself when the war begins; until
              // then the player may station or decline it.
              if (!owesPlan &&
                  state.pendingDecisions.any(
                    (d) => d.type == 'troopTransfer' && d.decidingSlot == slot,
                  ))
                TextButton.icon(
                  icon: const Icon(Icons.redeem, size: 16),
                  label: Text(tr('war.troopGift')),
                  onPressed: () => promptDecisionsFor(context, controller, slot),
                ),
              // Own units, individually selectable — same capped, scrolling
              // chip list as during the war rounds.
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr('war.stanceSection'),
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        if (gc.mayMobilize(state, slot))
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.shield, size: 16),
                            label: Text(tr('war.mobilize')),
                            onPressed: () =>
                                showMilitaryMenu(context, controller),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 108),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 4,
                          runSpacing: -8,
                          children: [
                            for (var i = 0; i < realm.troops.length; i++)
                              KeyedSubtree(
                                key: _prepChipKeys.putIfAbsent(
                                  i,
                                  GlobalKey.new,
                                ),
                                child: _unitChip(
                                  theme,
                                  state,
                                  realm.troops[i],
                                  enemySlot,
                                  movesLeft: null, // no war moves yet
                                  selected: i == selected,
                                  // focusMap: the army may stand anywhere on
                                  // the map — picking it from the list
                                  // scrolls there.
                                  onTap: () => controller.selectWarUnit(
                                    i == selected ? null : i,
                                    focusMap: true,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (selectedTroop != null && selected != null)
                      _stanceToggle(
                        context,
                        slot,
                        selected,
                        selectedTroop,
                        label: selectedTroop.name,
                      )
                    else if (realm.troops.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          tr('war.tapTroopHint'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
            ] else if (selectedTroop != null && selected != null)
              // A troop picked on the map stays orderable while the panel
              // is collapsed to keep the map visible.
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _stanceToggle(
                    context,
                    slot,
                    selected,
                    selectedTroop,
                    label: selectedTroop.name,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Brings a newly selected troop's chip into view: a troop picked on the
  /// map may sit outside the capped list. Only on a change, so it never
  /// fights the player's own scrolling.
  void _scrollToPrepChip(int? index) {
    if (index == _prepScrolledTo) return;
    _prepScrolledTo = index;
    if (index == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _prepChipKeys[index]?.currentContext;
      if (!mounted || chip == null) return;
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  /// The one status line of the preparation window: the agreed start, who
  /// is still missing, or — before this side answered — what to do. Same
  /// color-coded banner the war rounds use, instead of the old paragraphs.
  Widget _prepStatusBanner(
    ThemeData theme,
    gc.ActiveWar war,
    int slot, {
    required bool owesPlan,
  }) {
    // Online duel scheduling: once both sides answered, the start is shown
    // here — in local time. Online the armed match deadline IS the start
    // (it may carry the server's notice floor on top of the slot itself,
    // or be the fallback when no slot applies), so it wins over the slot.
    final scheduled = war.scheduledStartMs;
    if (owesPlan) {
      return _banner(
        theme,
        Icons.flag_outlined,
        tr('war.prepOwesPlan'),
        background: theme.colorScheme.surface,
        foreground: theme.colorScheme.onSurfaceVariant,
      );
    }
    final enemySlot = war.opponentOf(slot);
    final enemyAnswered = war.planAnsweredSlots.contains(enemySlot);
    final startMs = controller.isOnline
        ? controller.turnDeadline?.millisecondsSinceEpoch
        : null;
    // `[DESIGNED 2026-10-04, user request]` The opponent let the computer
    // command: the start is this side's own time (or the fallback) — say
    // so, instead of "no shared appointment, adjust your times".
    if (controller.isOnline &&
        enemyAnswered &&
        war.autoSlots.contains(enemySlot) &&
        !war.autoSlots.contains(slot)) {
      return _banner(
        theme,
        Icons.smart_toy_outlined,
        startMs == null
            ? tr('war.enemyDelegatedFallback', {'realm': realmName(enemySlot)})
            : tr('war.enemyDelegatedStart', {
                'realm': realmName(enemySlot),
                'time': formatWarStartTime(startMs),
              }),
        background: PkColors.standard.eicheHell,
        foreground: PkColors.standard.moos,
      );
    }
    if (scheduled != null && scheduled > 0) {
      final time = formatWarStartTime(startMs ?? scheduled);
      // `[DESIGNED 2026-08-24, user request]` Name the opening mover with
      // the appointment: whoever booked a duel slot wants to know whether
      // they have to be at the device on the dot (their move) or may
      // arrive a moment later (the opponent moves first). Follows every
      // plan revision — a side that delegates hands the opening over.
      final firstSlot = gc.warFirstActingSlot(controller.state);
      return _banner(
        theme,
        Icons.schedule,
        switch (firstSlot) {
          null => tr('war.scheduledStart', {'time': time}),
          final s when s == slot => tr('war.scheduledStartYouFirst', {
            'time': time,
          }),
          final s => tr('war.scheduledStartEnemyFirst', {
            'time': time,
            'realm': realmName(s),
          }),
        },
        background: PkColors.standard.eicheHell,
        foreground: PkColors.standard.moos,
      );
    }
    if (!controller.isOnline) {
      // Hot-seat: no appointment exists — the war starts once both
      // players at this device have answered.
      return _banner(
        theme,
        Icons.hourglass_top,
        tr('war.prepWaitingBoth'),
        background: theme.colorScheme.surface,
        foreground: theme.colorScheme.onSurfaceVariant,
      );
    }
    if (!enemyAnswered) {
      return _banner(
        theme,
        Icons.hourglass_top,
        tr('war.enemyStillChoosing', {'realm': realmName(enemySlot)}),
        background: theme.colorScheme.surface,
        foreground: theme.colorScheme.onSurfaceVariant,
      );
    }
    // Both answered, no slot: the fallback deadline governs. A delegated
    // side simply learns when; a live one also why — the two offers do not
    // overlap and somebody may widen theirs (user request 2026-08-09).
    final delegated = war.autoSlots.contains(slot);
    return _banner(
      theme,
      delegated ? Icons.schedule : Icons.warning_amber,
      switch ((delegated, startMs)) {
        (_, null) => tr('war.noCommonTime'),
        (true, final ms?) => tr('war.scheduledStart', {
          'time': formatWarStartTime(ms),
        }),
        (false, final ms?) => tr('war.noCommonTimeAt', {
          'time': formatWarStartTime(ms),
        }),
      },
      background: theme.colorScheme.surface,
      foreground: theme.colorScheme.onSurfaceVariant,
    );
  }

  /// The full preparation explanation — behind the header's ⓘ so the docked
  /// panel itself stays a header line, a status line and two controls.
  void _showPrepHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('war.prepTitle')),
        content: SingleChildScrollView(
          child: Text(
            '${tr('war.prepHelpBody')}'
            '${controller.isOnline ? tr('war.prepHelpOnline') : ''}'
            '${controller.state.isClassic ? '' : tr('war.prepHelpMobilize')}',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('war.done')),
          ),
        ],
      ),
    );
  }

  /// The revisable part of the war-start plan, shown once this side has
  /// answered its `warPlan` (`[DESIGNED 2026-08-09, user request]`):
  ///  - command mode — live vs. the stance autopilot, switchable until the
  ///    duel begins (a player who delegated in a hurry, or was defaulted to
  ///    the autopilot by a missed answer, can still take the field),
  ///  - online: "Zeiten anpassen" re-opens the time picker with this side's
  ///    current offer pre-ticked and the opponent's accepted hours marked,
  ///    so a pair that found no common hour can converge instead of waiting
  ///    out the fallback deadline.
  /// One row (toggle + time button), no prose: what each mode means is in
  /// the header's help dialog. Disabled while the panel is busy.
  Widget _planRevision(BuildContext context, gc.ActiveWar war, int slot) {
    final auto = war.autoSlots.contains(slot);
    // The window can close under the player's finger — the opponent
    // answers, or the server's deadline sweep starts the duel, while this
    // panel (or the time picker it opened) is still on screen. The engine
    // then rejects the revision; report it like every other action path
    // instead of letting the exception escape an async callback.
    Future<void> send(gc.PlayerAction action) async {
      try {
        await controller.applyWarAction(action);
      } on gc.ActionException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    Future<void> submit({required bool auto, List<int>? slots}) =>
        send(gc.WarPrepPlan(slot: slot, auto: auto, slots: slots));

    final enemySlot = war.opponentOf(slot);
    final enemyLive =
        war.planAnsweredSlots.contains(enemySlot) &&
        !war.autoSlots.contains(enemySlot);

    // `[DESIGNED 2026-10-04, user request]` Handing over to the computer
    // gives the start to the live opponent alone — say when the war then
    // begins before the player commits to it.
    Future<void> delegate() async {
      if (controller.isOnline && enemyLive) {
        final startMs = gc.soleLiveWarStart(war, enemySlot);
        final ok = await _confirm(
          context,
          tr('war.delegateConfirmTitle'),
          startMs == null
              ? tr('war.delegateConfirmFallback')
              : tr('war.delegateConfirmAt', {
                  'realm': realmName(enemySlot),
                  'time': formatWarStartTime(startMs),
                }),
        );
        if (!ok) return;
      }
      await submit(auto: true);
    }

    // `[DESIGNED 2026-10-04, user request]` The sole live side need not
    // wait for its own time — nobody else can miss the war.
    final canStartNow =
        controller.isOnline && gc.canStartWarNow(controller.state, slot);

    final row = Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
      // FittedBox: toggle + time button overflow very narrow phones in a
      // fixed Row — scale down instead of clipping.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.sports_kabaddi, size: 14),
                  label: Text(tr('war.planLive')),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.smart_toy_outlined, size: 14),
                  label: Text(tr('war.planAuto')),
                ),
              ],
              selected: {auto},
              onSelectionChanged: controller.busy
                  ? null
                  : (v) => v.first ? delegate() : submit(auto: false),
            ),
            if (controller.isOnline && !auto) ...[
              const SizedBox(width: 4),
              TextButton.icon(
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(tr('war.adjustTimes')),
                onPressed: controller.busy
                    ? null
                    : () async {
                        final picked = await askWarStartSlots(
                          context,
                          controller.turnTimeoutHours,
                          initial: war.planSlots[slot] ?? const [],
                          opponentSlots: war.planSlots[enemySlot] ?? const [],
                          opponentAnswered: war.planAnsweredSlots.contains(
                            enemySlot,
                          ),
                          opponentDelegated: war.autoSlots.contains(enemySlot),
                          cancellable: true,
                          // Without an appointment the armed deadline is
                          // the fallback start.
                          fallbackMs: war.scheduledStartMs == null
                              ? controller.turnDeadline?.millisecondsSinceEpoch
                              : null,
                        );
                        // Cancelled — the stored offer stays unchanged.
                        if (picked == null) return;
                        await submit(auto: false, slots: picked);
                      },
              ),
            ],
          ],
        ),
      ),
    );
    if (!canStartNow) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.play_arrow, size: 18),
            label: Text(tr('war.startNow')),
            onPressed: controller.busy
                ? null
                : () async {
                    final ok = await _confirm(
                      context,
                      tr('war.startNowConfirmTitle'),
                      tr('war.startNowConfirmBody', {
                        'realm': realmName(enemySlot),
                      }),
                    );
                    if (ok) await send(gc.StartWarNow(slot: slot));
                  },
          ),
        ),
      ],
    );
  }

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('dec.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('dec.confirm')),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final war = controller.state.activeWar;
    if (war == null) return const SizedBox.shrink();

    if (war.phase == gc.WarPhase.preparation) {
      // Keyed to the OWN participant slot (not the acting side): the
      // panel keeps offering the per-unit stance orders after this side
      // answered its warPlan, while the opponent (or the start time) is
      // still awaited.
      final prepSlot = controller.warPrepSlot;
      if (prepSlot == null) return const SizedBox.shrink();
      return _preparation(context, war, prepSlot);
    }

    if (war.phase == gc.WarPhase.rounds) {
      // This side was handed to the no-show autopilot (war.autoSlots) —
      // offer taking command back instead of the normal (unavailable)
      // round controls (user request 2026-08-24).
      final autoSlot = controller.warAutoSlot;
      if (autoSlot != null) return _autopiloted(context, war, autoSlot);
    }

    if (controller.watchingWar) return _watching(context, war);

    final slot = controller.warHumanSlot;
    if (slot == null) return const SizedBox.shrink();
    if (war.phase == gc.WarPhase.settlement) {
      return _settlement(context, war, slot);
    }
    _settlementPrefilled = false;

    final pk = context.pk;
    final state = controller.state;
    final realm = state.realm(slot);
    final enemySlot = war.opponentOf(slot);
    final moves = war.movesLeft[slot] ?? const <int>[];
    final selected = controller.selectedWarUnit;
    final selectedTroop = selected != null && selected < realm.troops.length
        ? realm.troops[selected]
        : null;
    // The engine's own test: a human side handed to the autopilot
    // negotiates peace like a computer side at the round end.
    final enemyLive = gc.warSideIsHuman(state, war, enemySlot);
    // §11.2 AI peace rules, surfaced: when the AI opponent would say yes,
    // tell the player that wishing for peace actually ends the war. A
    // human opponent's explicit peace wish is visible to both combatants
    // and surfaced the same way.
    final enemyReady = enemyLive
        ? war.wantsPeace(enemySlot)
        : gc.aiWouldAcceptPeace(state, enemySlot);
    // Capital occupation decides the war at round end — but only when
    // held through the enemy's full response round (the first round end
    // merely ARMS it, war.heldCapitalSlot).
    final occupier = gc.capitalOccupier(state, war);
    // The opener of a both-human round only passes on: the opponent still
    // moves before the round end that seals the capture.
    final sealsNextRoundEnd =
        occupier != null &&
        !gc.willHandOverRound(state, slot) &&
        (war.heldCapitalSlot == occupier ||
            state.realm(war.opponentOf(occupier)).troops.isEmpty);
    // Both seats occupied while the ENEMY armed first (2026-08-26): the
    // player holds the enemy seat too, but that no longer buys anything —
    // only retaking their own seat stops the capture. Without this the
    // generic "enemy holds your seat" banner reads as if the standoff were
    // symmetrical. Keyed off heldCapitalSlot, NOT the occupier: in a
    // simultaneous seizure (nobody armed yet) the enemy can be occupier on
    // war score alone, and there "he was first" would be wrong — the player
    // can still take the role by outscoring before the round ends.
    final losingTheCapitalRace =
        war.heldCapitalSlot == enemySlot &&
        gc.holdsEnemyCapital(state, war, slot);

    // What decides the war right now, most urgent first (design
    // 2026-12-04, M04): one compact chip with a counter instead of stacked
    // banners; a tap lists them in full. The standing objective moved to
    // the goal chip under the war bar.
    final hints = <_WarHint>[
      if (occupier == enemySlot)
        _WarHint(
          Icons.warning_amber,
          tr('uxw.hintCapitalLost'),
          losingTheCapitalRace
              ? tr('war.capitalRaceLostBanner')
              : tr('war.capitalLostBanner'),
          pk.zinnober,
          urgent: true,
        ),
      if (occupier == slot)
        _WarHint(
          Icons.emoji_events,
          tr('uxw.hintCapitalHeld'),
          sealsNextRoundEnd
              ? tr('war.capitalHeldSealBanner')
              : tr('war.capitalHeldBanner'),
          pk.moos,
        ),
      if (enemyReady)
        _WarHint(
          Icons.handshake,
          tr('uxw.hintEnemyWantsPeace'),
          tr(
            state.isClassic
                ? 'war.enemyWantsPeaceBannerClassic'
                : 'war.enemyWantsPeaceBanner',
          ),
          pk.moos,
        )
      else if (war.peaceWishedLastRound.contains(enemySlot))
        // The wish resets with the round, before the side that opens the
        // next one could see it (online test 2026-12-04).
        _WarHint(
          Icons.handshake_outlined,
          tr('uxw.hintEnemyWishedPeace', {'realm': realmName(enemySlot)}),
          tr('war.enemyWishedPeaceLastRound', {'realm': realmName(enemySlot)}),
          pk.leinenMatt,
        ),
      // The wish resets every round — testers only guessed that — except a
      // troopless side's, which stands for the rest of the war.
      if (!enemyReady && war.wantsPeace(slot))
        war.trooplessPeace[slot] == true
            ? _WarHint(
                Icons.handshake_outlined,
                tr('uxw.hintPeaceStanding'),
                tr('war.peaceWishStandingBanner'),
                pk.leinenMatt,
              )
            : _WarHint(
                Icons.handshake_outlined,
                tr('uxw.hintPeaceRound'),
                tr('war.peaceWishSentBanner'),
                pk.leinenMatt,
              ),
      // Without troops the remaining rounds are skipped after this one:
      // say so while peace can still be offered.
      if (realm.troops.isEmpty && !war.trooplessPeace.containsKey(slot))
        _WarHint(
          Icons.info_outline,
          tr('uxw.hintTroopless'),
          tr('war.trooplessBanner'),
          pk.messing,
        ),
    ];

    // Docked full-width above the status row — it REPLACES the hidden
    // category bar during a war. ~85 dp without a selected troop; the
    // troop card only appears while one is selected (M04).
    final preview = WarAttackPreview.of(controller);
    return Material(
      color: pk.eiche,
      shape: Border(top: BorderSide(color: pk.fuge)),
      child: ListenableBuilder(
        listenable: preview,
        builder: (context, _) {
          final shown = preview.value;
          final target =
              shown != null && WarAttackPreview.stillValid(controller, shown)
              ? shown
              : null;
          // Large text can make the card taller than the screen allows:
          // it scrolls, the action row always stays in reach.
          return _capped(
            context,
            scrolling: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hints.isNotEmpty) _hintRow(context, hints),
                _troopCard(
                  context,
                  slot,
                  selectedTroop,
                  selected,
                  moves,
                  target,
                ),
              ],
            ),
            fixed: _actions(context, war, slot, selectedTroop),
          );
        },
      ),
    );
  }

  /// At most half the screen: [scrolling] scrolls when it does not fit,
  /// [fixed] (the buttons) stays below it.
  Widget _capped(
    BuildContext context, {
    required Widget scrolling,
    required Widget fixed,
  }) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.5,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: SingleChildScrollView(child: scrolling)),
        fixed,
      ],
    ),
  );

  /// The opponent moves: who, how long they have left, nothing to press.
  Widget _watching(BuildContext context, gc.ActiveWar war) {
    final theme = Theme.of(context);
    final enemy = realmName(war.opponentOf(controller.currentSlot));
    final name = controller.awaitedName;
    final who = name == null ? enemy : '$name ($enemy)';
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Icon(widget.offline ? Icons.cloud_off : Icons.visibility, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: widget.offline
                  ? Text(tr('war.liveOffline'))
                  : Text(
                      tr(
                        war.phase == gc.WarPhase.settlement
                            ? 'war.watchingSettlement'
                            : 'war.watching',
                        {'name': who},
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// One compact, color-coded war-status line (icon + short sentence) —
  /// e.g. "Der Gegner wünscht Frieden !" or the capital-held victory hint.
  Widget _banner(
    ThemeData theme,
    IconData icon,
    String text, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall!.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `[DESIGNED 2026-08-24, user request]` Shown instead of the normal round
  /// controls when this side was handed to the no-show autopilot
  /// (`war.autoSlots`, ARCHITECTURE.md "war clock"): explains that the AI is
  /// currently fighting on the player's behalf and offers taking command
  /// back at any time, mid-round included (`ResumeWarCommand`) — accepted
  /// out of turn like the preparation controls above.
  Widget _autopiloted(BuildContext context, gc.ActiveWar war, int slot) {
    final theme = Theme.of(context);
    final enemySlot = war.opponentOf(slot);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _banner(
              theme,
              Icons.smart_toy_outlined,
              // Only a missed start is the player's doing to explain.
              tr(
                war.noShowSlots.contains(slot)
                    ? 'war.autopilotBanner'
                    : 'war.autopilotBannerChosen',
                {'enemy': realmName(enemySlot)},
              ),
              background: theme.colorScheme.surface,
              foreground: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              // The delegation can vanish under the tap (the war ends, or a
              // stale view after a refresh): report the rejection like the
              // other action paths instead of letting the exception escape
              // the async callback.
              onPressed: () async {
                try {
                  await controller.applyWarAction(
                    gc.ResumeWarCommand(slot: slot),
                  );
                } on gc.ActionException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(e.message)));
                  }
                }
              },
              icon: const Icon(Icons.military_tech),
              label: Text(tr('war.resumeCommand')),
            ),
          ],
        ),
      ),
    );
  }

  /// The most urgent war hint as one chip, with a counter for the others;
  /// a tap lists them all in full.
  Widget _hintRow(BuildContext context, List<_WarHint> hints) {
    final pk = context.pk;
    final first = hints.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: first.urgent ? pk.zinnoberGrund : pk.eicheHell,
          shape: StadiumBorder(
            side: BorderSide(color: first.urgent ? pk.zinnober : pk.fuge),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _showHints(context, hints),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(first.icon, size: 18, color: first.color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        first.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: pk.leinen,
                        ),
                      ),
                    ),
                    if (hints.length > 1) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        label: tr('uxw.hintsCount', {'n': hints.length}),
                        excludeSemantics: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: pk.messing,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '+${hints.length - 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: pkTabular,
                              color: pk.aufMessing,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Icon(Icons.expand_more, size: 18, color: pk.leinenMatt),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showHints(BuildContext context, List<_WarHint> hints) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final pk = sheetContext.pk;
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('uxw.hintsTitle'), style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final hint in hints)
                  _banner(
                    theme,
                    hint.icon,
                    hint.text,
                    background: hint.urgent ? pk.zinnoberGrund : pk.eicheHell,
                    foreground: hint.urgent ? pk.leinen : hint.color,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The selected troop (design 2026-12-04, M04): name, men, combat
  /// strength and moves written out; online its autopilot stance. While an
  /// enemy army is marked as the target, the card turns into the attack
  /// preview. Without a selection only a one-line hint remains.
  Widget _troopCard(
    BuildContext context,
    int slot,
    gc.Troop? troop,
    int? index,
    List<int> moves,
    WarAttackTarget? target,
  ) {
    final pk = context.pk;
    if (troop == null || index == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Text(
          tr('war.selectUnitHint'),
          style: TextStyle(fontSize: 13, color: pk.leinenMatt),
          textAlign: TextAlign.center,
        ),
      );
    }
    final movesLeft = index < moves.length ? moves[index] : 0;
    final attacking = target != null;
    final stats = Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 13, color: pk.leinenMatt),
        children: [
          TextSpan(text: tr('uxw.troopMen', {'men': troop.men})),
          const TextSpan(text: ' · '),
          ...warStrengthSpans(gc.troopStrength(troop).round(), pk),
          const TextSpan(text: ' · '),
          TextSpan(text: tr('uxw.troopMoves', {'n': movesLeft})),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
      decoration: BoxDecoration(
        color: attacking ? pk.zinnoberGrund : pk.eicheHell,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: attacking ? pk.zinnober : pk.fuge),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                warClassIcon(troop.troopClass),
                size: 18,
                color: pk.leinen,
                semanticLabel: troopClassName(troop.troopClass),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  troop.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: pk.leinen,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr('war.clearSelection'),
                icon: Icon(Icons.close, size: 20, color: pk.leinenMatt),
                onPressed: () => controller.selectWarUnit(null),
              ),
            ],
          ),
          Padding(padding: const EdgeInsets.only(right: 12), child: stats),
          if (attacking)
            ..._attackPreview(context, slot, target)
          // The autopilot stance only matters online, where an idle war
          // round is fought by each unit's stance. Offline the player
          // moves every unit by hand, so the toggle is hidden.
          else if (controller.isOnline)
            _stanceToggle(context, slot, index, troop),
        ],
      ),
    );
  }

  /// The attack preview inside the troop card: what is known of the
  /// target, and the attack itself — also reachable by tapping the marked
  /// tile again.
  List<Widget> _attackPreview(
    BuildContext context,
    int slot,
    WarAttackTarget target,
  ) {
    final pk = context.pk;
    final preview = WarAttackPreview.of(controller);
    final lines = attackPreviewLines(
      controller.visibleState,
      slot,
      target.x,
      target.y,
    );
    return [
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.gps_fixed, size: 16, color: pk.zinnober),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                lines.first,
                style: TextStyle(fontWeight: FontWeight.w700, color: pk.leinen),
              ),
            ),
          ],
        ),
      ),
      for (final line in lines.skip(1))
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 12, 0),
          child: Text(
            line,
            style: TextStyle(fontSize: 13, color: pk.leinenMatt),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 12, 0),
        child: Text(
          tr('uxw.attackTapAgain'),
          style: TextStyle(fontSize: 12, color: pk.leinenMatt),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 8, 0),
        child: OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          overflowAlignment: OverflowBarAlignment.end,
          children: [
            TextButton(onPressed: preview.clear, child: Text(tr('cancel'))),
            FilledButton.icon(
              key: const ValueKey('war-attack'),
              style: FilledButton.styleFrom(
                backgroundColor: pk.zinnoberFlaeche,
                foregroundColor: Colors.white,
              ),
              onPressed: controller.busy ? null : preview.attack,
              icon: const Icon(Icons.gps_fixed, size: 18),
              label: Text(tr('war.attackConfirm')),
            ),
          ],
        ),
      ),
    ];
  }

  /// Bottom sheet behind the „Truppen" action: the enemy army summary and
  /// the player's own troops (with strength), still tappable to select a
  /// unit — picking one closes the sheet.
  void _showWarDetails(BuildContext context, gc.ActiveWar war, int slot) {
    final state = controller.state;
    final realm = state.realm(slot);
    final enemySlot = war.opponentOf(slot);
    final enemy = state.realm(enemySlot);
    final moves = war.movesLeft[slot] ?? const <int>[];
    final selected = controller.selectedWarUnit;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('war.detailsTitle'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _enemyArmyLine(theme, realm, enemy, enemySlot),
                const SizedBox(height: 12),
                Text(
                  tr('war.yourTroopsHint'),
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: -8,
                      children: [
                        for (var i = 0; i < realm.troops.length; i++)
                          _unitChip(
                            theme,
                            state,
                            realm.troops[i],
                            enemySlot,
                            movesLeft: i < moves.length ? moves[i] : 0,
                            selected: i == selected,
                            onTap: () {
                              controller.selectWarUnit(
                                i == selected ? null : i,
                                focusMap: true,
                              );
                              Navigator.of(sheetContext).pop();
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const WarLegend(),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Lets the player set the selected unit's autopilot stance (used if the
  /// war clock runs out before they finish — see [gc.TroopStance]). Its own
  /// thin row so it never crowds the move/plunder/peace actions.
  ///
  /// [label] replaces the leading "Bei Auto-Krieg:" caption — the
  /// preparation window names the selected troop instead, where lining the
  /// army up IS the task and the caption only repeated itself.
  Widget _stanceToggle(
    BuildContext context,
    int slot,
    int unitIndex,
    gc.Troop troop, {
    String? label,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // FittedBox: the label + two-segment toggle overflows very
          // narrow phones in a fixed Row — scale it down instead of
          // clipping.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label == null ? tr('war.autoWarStance') : '$label: ',
                  style: theme.textTheme.bodySmall!.copyWith(
                    fontWeight: label == null ? null : FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: [
                    ButtonSegment(
                      value: gc.TroopStance.holdPosition,
                      icon: const Icon(Icons.shield_outlined, size: 14),
                      label: Text(tr('war.stanceHold')),
                    ),
                    ButtonSegment(
                      value: gc.TroopStance.attack,
                      icon: const Icon(Icons.gps_fixed, size: 14),
                      label: Text(tr('war.stanceAttack')),
                    ),
                  ],
                  selected: {troop.stance},
                  onSelectionChanged: (selection) async {
                    try {
                      await controller.applyWarAction(
                        gc.SetTroopStance(
                          slot: slot,
                          unitIndex: unitIndex,
                          stance: selection.first,
                          // Keep the unit's picked march target when the
                          // stance is (re-)set to attack — only "hold"
                          // drops it.
                          targetX: selection.first == gc.TroopStance.attack
                              ? troop.stanceTargetX
                              : null,
                          targetY: selection.first == gc.TroopStance.attack
                              ? troop.stanceTargetY
                              : null,
                        ),
                      );
                    } on gc.ActionException catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          // Where the autopilot marches this unit — only meaningful while it
          // is set to attack.
          if (troop.stance == gc.TroopStance.attack)
            _stanceTargetRow(context, slot, unitIndex, troop),
        ],
      ),
    );
  }

  /// `[DESIGNED 2026-09-01, user request]` The attack stance's march target:
  /// the enemy royal seat unless the commander picked a tile for this unit.
  /// Picking routes the next map tap through the controller's tile pick, so
  /// it works from the preparation window and mid-war alike.
  Widget _stanceTargetRow(
    BuildContext context,
    int slot,
    int unitIndex,
    gc.Troop troop,
  ) {
    final theme = Theme.of(context);
    final tx = troop.stanceTargetX;
    final ty = troop.stanceTargetY;
    final custom = tx != null && ty != null;
    Future<void> set(int? x, int? y) async {
      try {
        await controller.applyWarAction(
          gc.SetTroopStance(
            slot: slot,
            unitIndex: unitIndex,
            stance: gc.TroopStance.attack,
            targetX: x,
            targetY: y,
          ),
        );
      } on gc.ActionException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('war.stanceTargetLabel') +
                (custom
                    ? tr('war.stanceTargetTile', {
                        'place': tileLocation(controller.visibleState, tx, ty),
                      })
                    : tr('war.stanceTargetSeat')),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.my_location, size: 14),
            label: Text(tr('war.stanceTargetPick')),
            onPressed: () => controller.startTilePick(
              hint: tr('war.stanceTargetHint', {'name': troop.name}),
              onPick: (x, y) async {
                await set(x, y);
                // The engine rejects water — stay armed so the next tap can
                // correct it.
                final t = controller.state.realm(slot).troops;
                return unitIndex < t.length &&
                    t[unitIndex].stanceTargetX == x &&
                    t[unitIndex].stanceTargetY == y;
              },
            ),
          ),
          if (custom)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => set(null, null),
              child: Text(tr('war.stanceTargetReset')),
            ),
        ],
      ),
    );
  }

  /// Summarizes the enemy army so the player can judge peace vs. press on.
  /// During a war both sides see each other's units MOVE on the map, and
  /// since 2026-07-19 their GATTUNG is battlefield-observable too (the
  /// Schere-Stein-Papier counters need visible classes to play against).
  /// The enemy's strength (men/combat power) stays hidden information —
  /// shown only from the viewer's own espionage intel (fuzzed and dated),
  /// never read off the live army.
  Widget _enemyArmyLine(
    ThemeData theme,
    gc.Realm viewer,
    gc.Realm enemy,
    int enemySlot,
  ) {
    if (enemy.troops.isEmpty) {
      return Text(
        tr('war.enemyArmyDestroyed'),
        style: theme.textTheme.bodySmall!.copyWith(
          fontWeight: FontWeight.w600,
          color: PkColors.standard.moos,
        ),
      );
    }
    final units = enemy.troops.length;
    final unitWord = tr(units == 1 ? 'war.troopOne' : 'war.troopMany');
    final classCounts = <int, int>{};
    for (final t in enemy.troops) {
      classCounts[t.troopClass] = (classCounts[t.troopClass] ?? 0) + 1;
    }
    final classText = [
      for (final c in classCounts.keys.toList()..sort())
        tr('war.classCount', {
          'count': classCounts[c],
          'class': troopClassName(c),
        }),
    ].join(', ');
    // Newest military intel on this enemy (reports are in chronological
    // order, so the last match wins).
    gc.IntelReport? intel;
    for (final report in viewer.intelReports) {
      if (report.targetSlot == enemySlot &&
          report.values.containsKey('armySize')) {
        intel = report;
      }
    }
    final text = intel != null
        ? tr('war.enemyArmyIntel', {
            'units': units,
            'unitWord': unitWord,
            'classes': classText,
            'men': intel.values['armySize'],
            'year': intel.year,
          })
        : tr('war.enemyArmyUnknown', {
            'units': units,
            'unitWord': unitWord,
            'classes': classText,
          });
    return Text(text, style: theme.textTheme.bodySmall);
  }

  /// [movesLeft] is null during the PREPARATION window — there are no war
  /// moves yet, so the chip shows no move counter.
  Widget _unitChip(
    ThemeData theme,
    gc.GameState state,
    gc.Troop troop,
    int enemySlot, {
    required int? movesLeft,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final onEnemyLand = state.map.ownerAt(troop.x, troop.y) == enemySlot;
    final attackStance = troop.stance == gc.TroopStance.attack;
    return Tooltip(
      message: [
        if (movesLeft != null)
          tr('war.movesLeftTooltip', {'moves': movesLeft}) +
              (onEnemyLand ? tr('war.occupiesEnemySuffix') : '')
        else if (onEnemyLand)
          tr('war.occupiesEnemy'),
        tr('war.stanceTooltip', {
          'stance': attackStance
              ? tr('war.stanceAttack')
              : tr('war.stanceHoldPosition'),
        }),
      ].join('\n'),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        avatar: movesLeft == null
            ? null
            : CircleAvatar(
                backgroundColor: movesLeft > 0
                    ? theme.colorScheme.surface
                    : theme.colorScheme.surfaceContainerHighest,
                child: Text('$movesLeft', style: theme.textTheme.labelSmall),
              ),
        onSelected: (_) => onTap(),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onEnemyLand)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(
                  Icons.flag,
                  size: 14,
                  color: PkColors.standard.moos,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(
                attackStance ? Icons.gps_fixed : Icons.shield_outlined,
                size: 12,
                color: theme.colorScheme.outline,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(
                warClassIcon(troop.troopClass),
                size: 14,
                semanticLabel: troopClassName(troop.troopClass),
              ),
            ),
            // Flexible: a long unit name must ellipsize inside the chip —
            // the Wrap caps every chip at the panel's width, and an
            // unconstrained label overflows it instead of shortening.
            Flexible(
              child: Text(
                tr('war.unitChipLabel', {'name': troop.name, 'men': troop.men}),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // The strength symbol as an icon, never a glyph (review 15/08).
            Semantics(
              label: tr('uxw.troopStrength', {
                'n': gc.troopStrength(troop).round(),
              }),
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 4),
                  const Icon(warStrengthIcon, size: 13),
                  Text('${gc.troopStrength(troop).round()}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One action row (design 2026-12-04, M04): undo, troops, plunder and
  /// peace as tiles, "Runde beenden" as the wide primary button. A
  /// blocked tile stays tappable and says why.
  Widget _actions(
    BuildContext context,
    gc.ActiveWar war,
    int slot,
    gc.Troop? selectedTroop,
  ) {
    final pk = context.pk;
    final state = controller.state;
    // Plunder is TILE-scoped in the engine (`warPlunderBlocker`): the
    // strongest not-yet-spent army on the tile carries it and must meet the
    // minimum strength. Gate the button on that same predicate so it never
    // greys out a plunder the engine would allow (a second unspent army) nor
    // offers one it then rejects (an under-strength lone unit).
    final plunderBlock = selectedTroop == null
        ? null
        : gc.warPlunderBlocker(state, slot, selectedTroop.x, selectedTroop.y);
    final canPlunder = selectedTroop != null && plunderBlock == null;
    final plunderReason = selectedTroop == null
        ? tr('war.plunderNeedUnit')
        : plunderBlock == null
        ? null
        : gc.coreMessage(plunderBlock);
    final offered = war.wantsPeace(slot);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 8),
      child: Row(
        children: [
          // Undo lives in the war's own action row; war actions clear it,
          // so it mostly explains why nothing can be taken back.
          if (controller.supportsUndo)
            IconButton(
              onPressed: controller.canUndo
                  ? controller.undo
                  : () => showGameToast(
                      context,
                      controller.undoUnavailableReason,
                    ),
              icon: const Icon(Icons.undo),
              color: controller.canUndo ? pk.leinen : pk.leinenSchwach,
              tooltip: controller.canUndo
                  ? tr('undo')
                  : controller.undoUnavailableReason,
            ),
          _actionItem(
            context,
            icon: Icons.groups,
            label: tr('war.troopsAction'),
            tooltip: tr('war.troopsTooltip'),
            onTap: () => _showWarDetails(context, war, slot),
          ),
          _actionItem(
            context,
            icon: Icons.local_fire_department,
            label: tr('war.plunderAction'),
            tooltip: plunderReason ?? tr('war.plunderHint'),
            enabled: canPlunder,
            onTap: canPlunder
                ? () => _plunder(context, slot, selectedTroop)
                : () => showGameToast(context, plunderReason!),
          ),
          _actionItem(
            context,
            icon: offered ? Icons.check_circle : Icons.handshake_outlined,
            label: offered ? tr('uxw.peaceOffered') : tr('war.peaceAction'),
            selected: offered,
            tooltip: offered
                ? tr('war.withdrawPeaceTooltip')
                : tr(
                    state.isClassic
                        ? 'war.peaceTooltipClassic'
                        : 'war.peaceTooltip',
                  ),
            onTap: () => _togglePeace(context, war, slot),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 6,
            child: FilledButton.icon(
              key: const ValueKey('war-end-round'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: controller.busy
                  ? null
                  : () => _endRound(context, slot),
              icon: const Icon(Icons.skip_next),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(tr('war.endRound'), maxLines: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _plunder(BuildContext context, int slot, gc.Troop troop) async {
    final List<gc.GameEvent> events;
    try {
      events = (await controller.applyWarAction(
        gc.WarPlunder(slot: slot, x: troop.x, y: troop.y),
      )).events;
    } on gc.ActionException catch (e) {
      if (context.mounted) showGameToast(context, e.message);
      return;
    }
    if (!context.mounted) return;
    await showWarReport(
      context,
      events,
      viewerSlot: slot,
      state: controller.visibleState,
      title: tr('war.plunderReportTitle'),
    );
  }

  /// "Frieden" offers peace for this round and then reads "Angeboten";
  /// tapping again withdraws the offer.
  Future<void> _togglePeace(
    BuildContext context,
    gc.ActiveWar war,
    int slot,
  ) async {
    final offer = !war.wantsPeace(slot);
    try {
      await controller.applyWarAction(
        gc.WarPeaceWish(slot: slot, wantsPeace: offer),
      );
    } on gc.ActionException catch (e) {
      if (context.mounted) showGameToast(context, e.message);
      return;
    }
  }

  Future<void> _endRound(BuildContext context, int slot) async {
    // A second tap while the first round end still runs: the controller
    // drops it (empty events), but the rest of this flow would still run
    // and open the decision prompts a second time beside the first.
    if (controller.busy) return;
    final List<gc.GameEvent> events;
    try {
      events = await controller.endWarRound();
      await controller.awaitWarReplay?.call();
    } on gc.ActionException catch (e) {
      // Online the server can reject the round end (turn already
      // advanced, or the build is out of date) — show the message
      // instead of crashing, like the plunder/peace buttons.
      if (context.mounted) showGameToast(context, e.message);
      return;
    }
    if (context.mounted) {
      // Filter for the side that ended the round, not the seat: in a
      // hot-seat human-vs-human war the round end has already handed the
      // seat to the defender, and `visibleState` would show the attacker
      // the defender's view.
      await showWarReport(
        context,
        events,
        viewerSlot: slot,
        state: gc.visibleStateFor(controller.state, slot),
        title: tr('war.roundReportTitle'),
      );
    }
    // A round end can resolve a ruler capture: the coercion
    // choices (Abdanken, Kurfürstensitz, …) must come right now,
    // not at the next turn's start.
    if (context.mounted) {
      await promptDecisionsFor(context, controller, slot);
    }
  }

  /// One action tile (icon over label). A blocked tile dims but stays
  /// tappable so it can say why; [selected] marks a standing offer.
  Widget _actionItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    String? tooltip,
    bool enabled = true,
    bool selected = false,
  }) {
    final pk = context.pk;
    final fg = selected ? pk.moos : pk.leinen;
    Widget tile = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: fg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    tile = Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: tile,
    );
    if (tooltip != null) tile = Tooltip(message: tooltip, child: tile);
    return Expanded(
      flex: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: tile,
      ),
    );
  }

  /// The winner's land claim (design 2026-12-04, M06), docked at the
  /// bottom on wood: claim progress in Taler on a cobalt card, the rest as
  /// a sentence, and exactly one primary button that names the number and
  /// finishes. The selection starts with what "Automatisch wählen" picks
  /// and stays editable on the map.
  Widget _settlement(BuildContext context, gc.ActiveWar war, int slot) {
    final pk = context.pk;
    final state = controller.state;
    final loserSlot = war.opponentOf(war.winnerSlot ?? slot);
    if (war.winnerSlot != slot) {
      return Material(
        color: pk.eiche,
        shape: Border(top: BorderSide(color: pk.fuge)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            tr('war.watchingSettlement', {
              'name': realmName(war.winnerSlot ?? war.opponentOf(slot)),
            }),
            style: TextStyle(color: pk.leinen),
          ),
        ),
      );
    }
    // Pre-fill once per settlement: the selection the auto-annex would
    // take, so the common case is one tap (flow 3, step 17).
    if (!_settlementPrefilled) {
      _settlementPrefilled = true;
      if (controller.settlementSelection.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              controller.state.activeWar?.phase != gc.WarPhase.settlement ||
              controller.settlementSelection.isNotEmpty) {
            return;
          }
          controller.setSettlementSelection(
            AnnexView.autoSelection(controller.state),
          );
        });
      }
    }
    final view = AnnexView.of(state, controller.settlementSelection);
    final count = view.plan.length;
    final claim = view.claim;
    final muted = TextStyle(fontSize: 13, color: pk.leinenMatt);
    return Material(
      color: pk.eiche,
      shape: Border(top: BorderSide(color: pk.fuge)),
      child: _capped(
        context,
        scrolling: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events, size: 20, color: pk.messing),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('uxw.settleTitle', {'realm': realmName(loserSlot)}),
                      style: pkTitle(19, color: pk.leinen),
                    ),
                  ),
                ],
              ),
              Text(tr('uxw.settleHint'), style: muted),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: pk.kobaltGrund,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: pk.fuge),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      children: [
                        Text(
                          tr('uxw.claimLabel', {'claim': claim}),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: pk.leinen,
                            fontFeatures: pkTabular,
                          ),
                        ),
                        Text(
                          tr('uxw.claimTiles', {'n': count}),
                          style: TextStyle(color: pk.kobalt),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label: tr('uxw.claimProgress', {
                        'value': view.planValue,
                        'claim': claim,
                      }),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          minHeight: 10,
                          value: claim <= 0 ? 0 : view.planValue / claim,
                          color: pk.messing,
                          backgroundColor: pk.fuge,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr('uxw.claimProgress', {
                        'value': view.planValue,
                        'claim': claim,
                      }),
                      style: TextStyle(
                        color: pk.leinen,
                        fontFeatures: pkTabular,
                      ),
                    ),
                    Text(
                      view.rest > 0
                          ? tr('uxw.claimRest', {
                              'rest': view.rest,
                              'realm': realmName(loserSlot),
                            })
                          : tr('uxw.claimSpent'),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        fixed: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          // Two equal halves: side by side they never stack loosely on
          // a phone, long labels wrap inside their button.
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: controller.busy
                      ? null
                      : () => controller.setSettlementSelection(
                          AnnexView.autoSelection(controller.state),
                        ),
                  child: Text(
                    tr('uxw.autoSelect'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('war-claim-finish'),
                  onPressed: controller.busy
                      ? null
                      : () => _claimAndFinish(context, slot),
                  child: Text(
                    count == 0
                        ? tr('uxw.takeAllTaler')
                        : tr('uxw.annexN', {'n': count}),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Annexes the planned tiles and ends the settlement: the unspent claim
  /// is paid in Taler (`SettlementAnnexMany` + `SettlementFinish`).
  /// Annexing the loser's LAST tile ends the war on its own (engine,
  /// 2026-07-27) — then only the finish is skipped. Afterwards the paused
  /// AI advance resumes and the treaty report follows.
  Future<void> _claimAndFinish(BuildContext context, int slot) async {
    final plan = AnnexView.of(
      controller.state,
      controller.settlementSelection,
    ).plan;
    final events = <gc.GameEvent>[];
    try {
      if (plan.isNotEmpty) {
        events.addAll(
          (await controller.applyWarAction(
            gc.SettlementAnnexMany(slot: slot, tiles: plan),
          )).events,
        );
      }
      controller.clearSettlementSelection();
      if (controller.state.activeWar?.phase == gc.WarPhase.settlement) {
        events.addAll(
          (await controller.applyWarAction(
            gc.SettlementFinish(slot: slot),
          )).events,
        );
      }
      await controller.resumeAfterWar();
    } on gc.ActionException catch (e) {
      // A double tap, or an online rejection, can hit a war that already
      // left the settlement phase — show the message instead of crashing.
      if (context.mounted) showGameToast(context, e.message);
      return;
    }
    if (context.mounted) {
      await showWarReport(
        context,
        events,
        viewerSlot: slot,
        state: controller.visibleState,
        title: tr('war.peaceTreatyTitle'),
      );
    }
    // The victor's coercion options (Abdanken, Kurfürstensitz, …) appear
    // right after the peace report instead of at the next turn's start.
    if (context.mounted) {
      await promptDecisionsFor(context, controller, slot);
    }
  }
}

/// A map tap during the winner's land claim: toggles the tile, or returns
/// why it cannot join (shown as a toast). Deselecting a tile also drops
/// chosen tiles that only bordered the own land through it.
String? warSettlementTap(GameController controller, int x, int y) {
  final state = controller.state;
  if (!state.map.inBounds(x, y)) return null;
  final idx = state.map.index(x, y);
  final selection = controller.settlementSelection;
  if (selection.contains(idx)) {
    final rest = {...selection}..remove(idx);
    controller.setSettlementSelection(AnnexView.of(state, rest).planned);
    return null;
  }
  final reason = AnnexView.tapBlocker(state, selection, x, y);
  if (reason == null) controller.addSettlementTile(idx);
  return reason;
}

/// Whether [slot]'s selected unit [unitIndex] can still march onto the own
/// army at ([x],[y]) this round — the map then offers "Hierhin ziehen".
bool canJoinWarUnit(gc.GameState state, int slot, int unitIndex, int x, int y) {
  final war = state.activeWar;
  final troops = state.realm(slot).troops;
  if (war == null ||
      war.phase != gc.WarPhase.rounds ||
      unitIndex >= troops.length) {
    return false;
  }
  final troop = troops[unitIndex];
  if (troop.x == x && troop.y == y) return false;
  final moves = war.movesLeft[slot] ?? const <int>[];
  return unitIndex < moves.length && moves[unitIndex] > 0;
}

/// The combat strength symbol — an icon, never a glyph in a string (the
/// fonts lack "⚔"; review 15/08 showed "⊠ 12").
const IconData warStrengthIcon = Icons.bolt;

/// Icon of a troop class (infantry, cavalry, artillery).
IconData warClassIcon(int troopClass) => switch (troopClass) {
  1 => Icons.directions_run,
  2 => Icons.whatshot,
  _ => Icons.directions_walk,
};

/// "⚡ Kampfstärke 14" as text spans, the symbol as an inline icon.
List<InlineSpan> warStrengthSpans(int strength, PkColors pk) => [
  WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Icon(warStrengthIcon, size: 14, color: pk.messing),
  ),
  TextSpan(text: ' ${tr('uxw.troopStrength', {'n': strength})}'),
];

/// The key to the unit chips and map badges: the strength symbol, the
/// class icons with the letters the map shows, and stacked classes.
class WarLegend extends StatelessWidget {
  const WarLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final style = TextStyle(fontSize: 13, color: pk.leinenMatt);
    Widget entry(IconData icon, String text) => Text.rich(
      TextSpan(
        style: style,
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(icon, size: 16, color: pk.messing),
          ),
          TextSpan(text: ' $text'),
        ],
      ),
    );
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        entry(warStrengthIcon, tr('uxw.legendStrength')),
        for (final c in const [0, 1, 2])
          entry(
            warClassIcon(c),
            tr('uxw.legendClass', {
              'letter': troopClassInitial(c),
              'class': troopClassName(c),
            }),
          ),
        Text(
          tr('war.legendStack', {
            'letters': '${troopClassInitial(0)}${troopClassInitial(1)}',
          }),
          style: style,
        ),
      ],
    );
  }
}

/// One war hint: a short [label] for the chip, the full [text] for the
/// list behind it.
class _WarHint {
  const _WarHint(
    this.icon,
    this.label,
    this.text,
    this.color, {
    this.urgent = false,
  });

  final IconData icon;
  final String label;
  final String text;
  final Color color;
  final bool urgent;
}

/// The war bar over the map's top edge (design 2026-12-04): it replaces
/// the HUD for the length of a war, the same for attacker, defender and
/// a watching seat. Line 1: who fights whom and the round; line 2: who
/// moves, the war clock (online) and the year. [leading] is the HUD menu.
/// Under it, for the combatants, the war goal as a one-line chip (M04).
class WarBar extends StatelessWidget {
  const WarBar({
    super.key,
    required this.controller,
    required this.leading,
    this.offline = false,
  });

  final GameController controller;
  final Widget leading;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final war = controller.state.activeWar;
    if (war == null) return const SizedBox.shrink();
    final pk = context.pk;
    final me =
        controller.liveWarSlot ??
        controller.warHumanSlot ??
        controller.warPrepSlot ??
        controller.currentSlot;
    final fighting = war.isParticipant(me);
    final title = !fighting
        ? tr('war.barSides', {
            'a': realmName(war.attackerSlot),
            'b': realmName(war.defenderSlot),
          })
        : war.attackerSlot == me
        ? tr('war.barAgainst', {'realm': realmName(war.defenderSlot)})
        : tr('war.barAttackedBy', {'realm': realmName(war.attackerSlot)});
    final round = war.phase == gc.WarPhase.preparation
        ? tr('war.barPreparation')
        : tr('war.roundCounter', {'round': war.round + 1});
    final enemyName = fighting ? realmName(war.opponentOf(me)) : null;
    final mover = war.phase != gc.WarPhase.rounds || !fighting
        ? null
        : controller.watchingWar
        ? tr('war.otherMoves', {
            'name': controller.awaitedName ?? enemyName ?? '',
          })
        : tr('war.youMove');
    final muted = TextStyle(fontSize: 13, color: pk.leinenMatt);
    final bar = Material(
      color: pk.eiche.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: pk.fuge),
      ),
      child: Row(
        children: [
          leading,
          Icon(Icons.gavel, size: 20, color: pk.zinnober),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: pkTitle(19, color: pk.leinen)),
                      // The winter rule behind "/20", on long press.
                      Tooltip(
                        message: tr(
                          controller.state.isClassic
                              ? 'war.winterRuleTooltipClassic'
                              : 'war.winterRuleTooltip',
                        ),
                        child: Text(
                          round,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: pkTabular,
                            color: pk.leinen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (mover != null)
                        Text(
                          mover,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: controller.watchingWar
                                ? pk.leinenMatt
                                : pk.messing,
                          ),
                        ),
                      if (controller.isOnline &&
                          !offline &&
                          controller.turnDeadline != null)
                        WarClock(until: controller.turnDeadline!),
                      Text(
                        tr('game.anno', {'year': controller.state.year}),
                        style: muted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar,
          if (fighting && war.phase == gc.WarPhase.rounds)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _goalChip(context, war, me),
            ),
        ],
      ),
    );
  }

  /// The war goal in one line, with the modern hold progress; a tap opens
  /// the full goal and the war rules.
  Widget _goalChip(BuildContext context, gc.ActiveWar war, int me) {
    final pk = context.pk;
    final classic = controller.state.isClassic;
    final held = war.heldCapitalSlot == me ? 1 : 0;
    return Material(
      color: pk.eiche.withValues(alpha: 0.96),
      shape: StadiumBorder(side: BorderSide(color: pk.fuge)),
      child: InkWell(
        key: const ValueKey('war-goal'),
        customBorder: const StadiumBorder(),
        onTap: () => showWarGoalSheet(context, classic: classic),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.flag, size: 18, color: pk.messing),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tr(classic ? 'uxw.goalClassic' : 'uxw.goalModern'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: pk.leinen),
                  ),
                ),
                if (!classic) ...[
                  const SizedBox(width: 8),
                  Text(
                    tr('uxw.goalHeld', {'held': held}),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: pkTabular,
                      color: held > 0 ? pk.moos : pk.leinenMatt,
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(Icons.expand_more, size: 18, color: pk.leinenMatt),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The full war goal and the rules of the war rounds (behind the goal
/// chip): goal, orders, winter, peace, plunder and the map symbols.
Future<void> showWarGoalSheet(
  BuildContext context, {
  required bool classic,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheetContext) {
    final pk = sheetContext.pk;
    final theme = Theme.of(sheetContext);
    Widget rule(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: pk.messing),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('uxw.goalSheetTitle'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            rule(
              Icons.flag,
              tr(
                classic ? 'war.objectiveBannerClassic' : 'war.objectiveBanner',
              ),
            ),
            const SizedBox(height: 4),
            Text(tr('uxw.rulesTitle'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            rule(Icons.touch_app, tr('uxw.ruleOrders')),
            rule(
              Icons.ac_unit,
              tr(
                classic
                    ? 'war.winterRuleTooltipClassic'
                    : 'war.winterRuleTooltip',
              ),
            ),
            rule(
              Icons.handshake_outlined,
              tr(classic ? 'war.peaceTooltipClassic' : 'war.peaceTooltip'),
            ),
            rule(Icons.local_fire_department, tr('war.plunderHint')),
            const SizedBox(height: 4),
            Text(tr('uxw.legendTitle'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            const WarLegend(),
          ],
        ),
      ),
    );
  },
);

/// The online round clock with its unit ("9:28 min", "1:05 h"); vermilion
/// in the last minute (review 15/14).
class WarClock extends StatefulWidget {
  const WarClock({super.key, required this.until});

  final DateTime until;

  @override
  State<WarClock> createState() => _WarClockState();
}

class _WarClockState extends State<WarClock> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer; // starts the late timer
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    var left = widget.until.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final text = left.inHours > 0
        ? tr('uxw.clockHours', {
            'time': '${left.inHours}:${two(left.inMinutes % 60)}',
          })
        : tr('uxw.clockMin', {
            'time': '${left.inMinutes}:${two(left.inSeconds % 60)}',
          });
    final urgent = left < const Duration(minutes: 1);
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        fontFeatures: pkTabular,
        color: urgent ? pk.zinnober : pk.leinen,
      ),
    );
  }
}
