import 'dart:async';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart'
    show realmName, troopClassInitial, troopClassName;
import '../l10n/strings.dart' show tr;
import '../l10n/tile_labels.dart' show tileLocation;
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import '../wiki_link.dart';
import 'decisions.dart'
    show askWarStartSlots, formatWarStartTime, promptDecisionsFor;
import 'menus.dart' show showMilitaryMenu;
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
  bool _collapsed = false;
  bool _prepCollapsed = false;
  bool _settlementCollapsed = false;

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
        content: SingleChildScrollView(child: Text(
              '${tr('war.prepHelpBody')}'
              '${controller.isOnline ? tr('war.prepHelpOnline') : ''}'
              '${controller.state.isClassic ? '' : tr('war.prepHelpMobilize')}',
            )),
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

    final theme = Theme.of(context);
    final state = controller.state;
    final realm = state.realm(slot);
    final enemySlot = war.opponentOf(slot);
    final moves = war.movesLeft[slot] ?? const <int>[];
    final selected = controller.selectedWarUnit;
    final selectedTroop = selected != null && selected < realm.troops.length
        ? realm.troops[selected]
        : null;
    final enemyHuman =
        state.dynasty(enemySlot).status == gc.DynastyStatus.human;
    // §11.2 AI peace rules, surfaced: when the AI opponent would say yes,
    // tell the player that wishing for peace actually ends the war. A
    // human opponent's explicit peace wish is visible to both combatants
    // and surfaced the same way.
    final enemyReady = enemyHuman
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

    final header = Padding(
      padding: const EdgeInsets.only(left: 12, right: 4),
      child: Row(
        children: [
          const Icon(Icons.gavel, size: 16),
          const SizedBox(width: 6),
          Expanded(
            // Opponent, round and war clock sit in the war bar at the top
            // (design 2026-12-04); this header only carries the orders.
            child: Text(
              tr('war.panelOrders'),
              style: theme.textTheme.titleSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            tooltip: _collapsed
                ? tr('war.openMenuTooltip')
                : tr('war.collapse'),
            icon: Icon(_collapsed ? Icons.expand_more : Icons.expand_less),
            onPressed: () => setState(() => _collapsed = !_collapsed),
          ),
        ],
      ),
    );

    // Color-coded status banners instead of prose paragraphs: what decides
    // the war right now (capital held/lost, peace diplomacy) — with the
    // standing objective as the fallback, so the player always knows what
    // to play for.
    final banners = <Widget>[];
    if (occupier == slot) {
      banners.add(
        _banner(
          theme,
          Icons.emoji_events,
          sealsNextRoundEnd
              ? tr('war.capitalHeldSealBanner')
              : tr('war.capitalHeldBanner'),
          background: PkColors.standard.eicheHell,
          foreground: PkColors.standard.moos,
        ),
      );
    } else if (occupier == enemySlot) {
      banners.add(
        _banner(
          theme,
          Icons.warning_amber,
          losingTheCapitalRace
              ? tr('war.capitalRaceLostBanner')
              : tr('war.capitalLostBanner'),
          background: theme.colorScheme.error,
          foreground: theme.colorScheme.onError,
        ),
      );
    }
    if (enemyReady) {
      banners.add(
        _banner(
          theme,
          Icons.handshake,
          tr(
            controller.state.isClassic
                ? 'war.enemyWantsPeaceBannerClassic'
                : 'war.enemyWantsPeaceBanner',
          ),
          background: PkColors.standard.eicheHell,
          foreground: PkColors.standard.moos,
        ),
      );
    } else if (war.peaceWishedLastRound.contains(enemySlot)) {
      // The wish resets with the round, before the side that opens the next
      // one could see it (online test 2026-12-04).
      banners.add(
        _banner(
          theme,
          Icons.handshake_outlined,
          tr('war.enemyWishedPeaceLastRound', {'realm': realmName(enemySlot)}),
          background: theme.colorScheme.surface,
          foreground: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    if (!enemyReady && war.wantsPeace(slot)) {
      // The wish resets every round — testers only guessed that — except a
      // troopless side's, which stands for the rest of the war.
      banners.add(
        _banner(
          theme,
          Icons.handshake_outlined,
          tr(
            war.trooplessPeace[slot] == true
                ? 'war.peaceWishStandingBanner'
                : 'war.peaceWishSentBanner',
          ),
          background: theme.colorScheme.surface,
          foreground: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    // Without troops the remaining rounds are skipped after this one: say
    // so while peace can still be offered.
    if (realm.troops.isEmpty && !war.trooplessPeace.containsKey(slot)) {
      banners.add(
        _banner(
          theme,
          Icons.info_outline,
          tr('war.trooplessBanner'),
          background: PkColors.standard.eicheHell,
          foreground: PkColors.standard.messing,
        ),
      );
    }
    if (banners.isEmpty) {
      banners.add(
        _banner(
          theme,
          Icons.flag_outlined,
          tr(
            state.isClassic
                ? 'war.objectiveBannerClassic'
                : 'war.objectiveBanner',
          ),
          background: theme.colorScheme.surface,
          foreground: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    // Docked full-width above the status row — it REPLACES the hidden
    // category bar during a war, so it wears that bar's neutral surface
    // color instead of the old alarm red.
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          if (!_collapsed) ...[
            ...banners,
            _selectionRow(context, slot, selectedTroop, selected, moves),
            // The autopilot stance only matters online, where an idle
            // war round is fought by each unit's stance. Offline the
            // player moves every unit by hand, so the toggle is hidden.
            if (controller.isOnline &&
                selectedTroop != null &&
                selected != null)
              _stanceToggle(context, slot, selected, selectedTroop),
            _actions(context, war, slot, selectedTroop),
          ],
        ],
      ),
    );
  }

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

  /// The one always-visible unit line: the currently selected troop (name +
  /// remaining war moves + a clear button), or a hint to pick one. The full
  /// army roster and strength live behind the „Truppen" action
  /// ([_showWarDetails]) so the panel stays slim.
  Widget _selectionRow(
    BuildContext context,
    int slot,
    gc.Troop? troop,
    int? index,
    List<int> moves,
  ) {
    final theme = Theme.of(context);
    if (troop == null || index == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          tr('war.selectUnitHint'),
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      );
    }
    final movesLeft = index < moves.length ? moves[index] : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            troop.stance == gc.TroopStance.attack
                ? Icons.gps_fixed
                : Icons.shield_outlined,
            size: 14,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              tr('war.selectedUnitMoves', {
                'name': troop.name,
                'moves': movesLeft,
              }),
              style: theme.textTheme.bodySmall!.copyWith(
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            tooltip: tr('war.clearSelection'),
            icon: const Icon(Icons.close),
            onPressed: () => controller.selectWarUnit(null),
          ),
        ],
      ),
    );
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
                Text(
                  warLegend(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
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
                child: Icon(Icons.flag, size: 14, color: PkColors.standard.moos),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(
                attackStance ? Icons.gps_fixed : Icons.shield_outlined,
                size: 12,
                color: theme.colorScheme.outline,
              ),
            ),
            // Flexible: a long unit name must ellipsize inside the chip —
            // the Wrap caps every chip at the panel's width, and an
            // unconstrained label overflows it instead of shortening.
            Flexible(
              child: Text(
                tr('war.unitChipLabel', {
                  'name': troop.name,
                  'men': troop.men,
                  'strength': gc.troopStrength(troop).round(),
                }),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actions(
    BuildContext context,
    gc.ActiveWar war,
    int slot,
    gc.Troop? selectedTroop,
  ) {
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
    final plunderHint = selectedTroop == null
        ? tr('war.plunderNeedUnit')
        : plunderBlock == null
        ? tr('war.plunderHint')
        : gc.coreMessage(plunderBlock);

    final theme = Theme.of(context);
    // Four equal-width icon+label tiles in the style of the category bar
    // right below — the docked panel reads as one bottom-menu block.
    // "Runde beenden" is the filled primary tile.
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
      child: Row(
        children: [
          _actionItem(
            theme,
            icon: Icons.groups,
            label: tr('war.troopsAction'),
            tooltip: tr('war.troopsTooltip'),
            onTap: () => _showWarDetails(context, war, slot),
          ),
          _actionItem(
            theme,
            icon: Icons.local_fire_department,
            label: tr('war.plunderAction'),
            tooltip: plunderHint,
            onTap: canPlunder
                ? () async {
                    final List<gc.GameEvent> events;
                    try {
                      events = (await controller.applyWarAction(
                        gc.WarPlunder(
                          slot: slot,
                          x: selectedTroop.x,
                          y: selectedTroop.y,
                        ),
                      )).events;
                    } on gc.ActionException catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text(e.message)));
                      }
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
                : null,
          ),
          _actionItem(
            theme,
            icon: war.wantsPeace(slot)
                ? Icons.handshake
                : Icons.handshake_outlined,
            label: war.wantsPeace(slot)
                ? tr('war.withdrawPeace')
                : tr('war.peaceAction'),
            tooltip: war.wantsPeace(slot)
                ? tr('war.withdrawPeaceTooltip')
                : tr(
                    state.isClassic
                        ? 'war.peaceTooltipClassic'
                        : 'war.peaceTooltip',
                  ),
            onTap: () async {
              try {
                await controller.applyWarAction(
                  gc.WarPeaceWish(
                    slot: slot,
                    wantsPeace: !war.wantsPeace(slot),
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
          _actionItem(
            theme,
            icon: Icons.skip_next,
            label: tr('war.endRound'),
            emphasized: true,
            onTap: () async {
              final List<gc.GameEvent> events;
              try {
                events = await controller.endWarRound();
                await controller.awaitWarReplay?.call();
              } on gc.ActionException catch (e) {
                // Online the server can reject the round end (turn already
                // advanced, or the build is out of date) — show the message
                // instead of crashing, like the plunder/peace buttons.
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(e.message)));
                }
                return;
              }
              if (context.mounted) {
                await showWarReport(
                  context,
                  events,
                  viewerSlot: slot,
                  state: controller.visibleState,
                  title: tr('war.roundReportTitle'),
                );
              }
              // A round end can resolve a ruler capture: the coercion
              // choices (Abdanken, Kurfürstensitz, …) must come right now,
              // not at the next turn's start.
              if (context.mounted) {
                await promptDecisionsFor(context, controller, slot);
              }
            },
          ),
        ],
      ),
    );
  }

  /// One bottom-bar-style action tile (icon over label, quarter width).
  /// Disabled tiles dim like the locked category-bar items; [emphasized]
  /// fills the tile with the primary color for the round-end action —
  /// matching the regular "Zug beenden" button instead of alarm red.
  Widget _actionItem(
    ThemeData theme, {
    required IconData icon,
    required String label,
    String? tooltip,
    VoidCallback? onTap,
    bool emphasized = false,
  }) {
    final fg = emphasized
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;
    Widget tile = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(color: fg),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
    if (emphasized) {
      tile = Material(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(8),
        child: tile,
      );
    }
    if (tooltip != null) tile = Tooltip(message: tooltip, child: tile);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: tile,
      ),
    );
  }

  /// Claim settlement controls, docked at the bottom like the round
  /// panel. Collapsible to a slim header so the map keeps its height —
  /// the remaining claim stays visible either way.
  Widget _settlement(BuildContext context, gc.ActiveWar war, int slot) {
    final theme = Theme.of(context);
    final state = controller.state;
    final isWinner = war.winnerSlot == slot;
    // The auto-annex button is ALWAYS available to the winner (user
    // request 2026-07-19 — hand-tapping every tile of a big late-game
    // claim was a chore). Its label says what it will do: the whole land
    // when the claim covers everything, otherwise a border wave worth of
    // tiles ("Auto-Annexion", engine `annexAffordableTiles`).
    var loserValue = 0;
    if (isWinner) {
      final map = state.map;
      final loserSlot = war.opponentOf(slot);
      for (var i = 0; i < map.terrain.length; i++) {
        if (map.owner[i] == loserSlot) {
          loserValue += gc.settlementTileValue(state, map.building[i]);
        }
      }
    }
    final coversAll =
        isWinner && loserValue > 0 && loserValue <= war.remainingClaim;

    // Drag-select annexation: the valid, affordable, border-ordered subset
    // of the tiles the winner has drag-selected (see game_screen) — exactly
    // what the "Annektieren" button will take. The rest stay with the loser.
    final selection = controller.settlementSelection;
    final plan = isWinner
        ? gc.planSettlementAnnexSelection(state, selection)
        : const <({int x, int y})>[];
    var planValue = 0;
    for (final t in plan) {
      planValue += gc.settlementTileValue(
        state,
        state.map.buildingAt(t.x, t.y),
      );
    }

    final header = Row(
      children: [
        Icon(
          isWinner ? Icons.emoji_events : Icons.flag,
          size: 18,
          color: isWinner ? PkColors.standard.messing : null,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            isWinner
                ? tr('war.victoryClaim', {'claim': war.remainingClaim})
                : tr('war.defeatClaim', {'claim': war.remainingClaim}),
            style: theme.textTheme.titleSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: _settlementCollapsed
              ? tr('war.showExplanation')
              : tr('war.collapse'),
          icon: Icon(
            _settlementCollapsed ? Icons.expand_more : Icons.expand_less,
          ),
          onPressed: () =>
              setState(() => _settlementCollapsed = !_settlementCollapsed),
        ),
        if (isWinner && _settlementCollapsed)
          TextButton(
            onPressed: () => _finishSettlement(context, slot),
            child: Text(tr('war.done')),
          ),
      ],
    );

    return Material(
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            if (!_settlementCollapsed) ...[
              Text(
                isWinner
                    ? tr('war.settlementWinnerHelp')
                    : tr('war.settlementLoserHelp'),
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (isWinner) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    selection.isEmpty
                        ? tr('war.annexDragHint')
                        : tr('war.annexSelectionStatus', {
                            'selected': selection.length,
                            'plan': plan.length,
                          }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (selection.isNotEmpty)
                        FilledButton.icon(
                          icon: const Icon(Icons.select_all, size: 18),
                          onPressed: plan.isEmpty
                              ? null
                              : () => _annexSelection(context, slot),
                          label: Text(
                            tr('war.annexSelected', {
                              'count': plan.length,
                              'value': planValue,
                            }),
                          ),
                        ),
                      FilledButton.icon(
                        icon: const Icon(Icons.flag, size: 18),
                        onPressed: () => _takeAllLand(context, slot),
                        label: Text(
                          coversAll
                              ? tr('war.takeWholeLand')
                              : tr('war.autoAnnex'),
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: () => _finishSettlement(context, slot),
                        child: Text(tr('war.doneRemainderTaler')),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Annexes the winner's drag-selection: the engine-planned valid, ordered,
  /// affordable subset (`planSettlementAnnexSelection`) is submitted as one
  /// `SettlementAnnexMany`; unreachable / unaffordable tiles stay with the
  /// loser. The settlement usually stays OPEN afterwards — the winner can
  /// keep selecting, auto-annex the rest, or press Fertig. Annexing the
  /// loser's LAST tile however ends the war on the spot (engine,
  /// 2026-07-27) — then this must resume the paused AI advance and show
  /// the treaty report, exactly like _takeAllLand.
  Future<void> _annexSelection(BuildContext context, int slot) async {
    final plan = gc.planSettlementAnnexSelection(
      controller.state,
      controller.settlementSelection,
    );
    if (plan.isEmpty) return;
    final gc.ActionResult result;
    try {
      result = await controller.applyWarAction(
        gc.SettlementAnnexMany(slot: slot, tiles: plan),
      );
    } on gc.ActionException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    controller.clearSettlementSelection();
    if (controller.state.activeWar != null) return;
    // The annex took the loser's last tile — the settlement is over.
    try {
      await controller.resumeAfterWar();
    } on gc.ActionException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    if (context.mounted) {
      await showWarReport(
        context,
        result.events,
        viewerSlot: slot,
        state: controller.visibleState,
        title: tr('war.peaceTreatyTitle'),
      );
    }
    if (context.mounted) {
      await promptDecisionsFor(context, controller, slot);
    }
  }

  /// Auto-annex: takes affordable loser tiles in a wave from the own
  /// border (engine `annexAffordableTiles`) and finishes the settlement —
  /// the whole land when the claim covers it, otherwise as much compact
  /// border territory as the claim buys (`SettlementTakeAll`).
  Future<void> _takeAllLand(BuildContext context, int slot) async {
    final gc.ActionResult result;
    try {
      result = await controller.applyWarAction(
        gc.SettlementTakeAll(slot: slot),
      );
    } on gc.ActionException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    try {
      await controller.resumeAfterWar();
    } on gc.ActionException catch (e) {
      // Online the server can reject the round end (turn already advanced,
      // or the build is out of date) — mirror the header button's handling.
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    if (context.mounted) {
      await showWarReport(
        context,
        result.events,
        viewerSlot: slot,
        state: controller.visibleState,
        title: tr('war.peaceTreatyTitle'),
      );
    }
    if (context.mounted) {
      await promptDecisionsFor(context, controller, slot);
    }
  }

  Future<void> _finishSettlement(BuildContext context, int slot) async {
    final gc.ActionResult result;
    try {
      result = await controller.applyWarAction(gc.SettlementFinish(slot: slot));
    } on gc.ActionException catch (e) {
      // A double-tap of "Fertig", or an online rejection, can hit a war
      // that already left the settlement phase — show the message instead
      // of crashing (mirrors _takeAllLand).
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    try {
      await controller.resumeAfterWar();
    } on gc.ActionException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    if (context.mounted) {
      await showWarReport(
        context,
        result.events,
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

/// The key to the unit chips and map badges: "⚔ n" and the class letters
/// (a stack shows several, e.g. "IK").
String warLegend() {
  const classes = [0, 1, 2];
  return [
    tr('war.legendStrength'),
    for (final c in classes) '${troopClassInitial(c)} ${troopClassName(c)}',
    tr('war.legendStack', {
      'letters': '${troopClassInitial(0)}${troopClassInitial(1)}',
    }),
  ].join(' · ');
}

/// Remaining time until [until], ticking every second.
/// The war bar over the map's top edge (design 2026-12-04): it replaces
/// the HUD for the length of a war, the same for attacker, defender and
/// a watching seat. Line 1: who fights whom and the round; line 2: who
/// moves, the war clock (online) and the year. [leading] is the HUD menu.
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
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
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
                padding: const EdgeInsets.symmetric(vertical: 4),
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
                          DefaultTextStyle.merge(
                            style: muted,
                            child: _Countdown(until: controller.turnDeadline!),
                          ),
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
            WikiButton.topic(WikiTopics.warRounds),
          ],
        ),
      ),
    );
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown({required this.until});

  final DateTime until;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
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
    var left = widget.until.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final minutes = two(left.inMinutes % 60);
    final seconds = two(left.inSeconds % 60);
    return Text(
      left.inHours > 0
          ? '${left.inHours}:$minutes:$seconds'
          : '${left.inMinutes}:$seconds',
      style: Theme.of(context).textTheme.titleSmall,
    );
  }
}
