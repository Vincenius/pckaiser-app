import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'decisions.dart' show announceWarStart, promptDecisionsFor;
import 'menus.dart' show declareWarTargets, inLawCouple;
import 'realm_shield.dart';
import 'toast_stack.dart' show showGameToast;
import 'war_start_picker.dart';

/// Who leads the own side of a war against a human realm.
enum _Command { me, computer, later }

/// "Feldzug planen" (design 2026-12-04): target, command and start time in
/// one sheet, replacing the target list, the confirmation, the "lead it
/// yourself?" dialog and the start-time dialog. It sends what those did:
/// [gc.DeclareWar], then the attacker's `warPlan` answer (`auto` +
/// `slots`). "Später" leaves that decision open, as "Erst mobilmachen"
/// did. No warning before a war (user decision).
Future<void> showCampaignSheet(
  BuildContext context,
  GameController controller,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheetContext) => FractionallySizedBox(
    heightFactor: 0.92,
    child: _CampaignSheet(controller: controller, screenContext: context),
  ),
);

class _CampaignSheet extends StatefulWidget {
  const _CampaignSheet({required this.controller, required this.screenContext});

  final GameController controller;

  /// The stable screen context: the sheet's own dies when it closes, but
  /// the declaration and its follow-ups run after that.
  final BuildContext screenContext;

  @override
  State<_CampaignSheet> createState() => _CampaignSheetState();
}

class _CampaignSheetState extends State<_CampaignSheet> {
  int? _target;
  _Command _command = _Command.me;
  Set<int> _startSlots = {};
  bool _showFar = false;

  GameController get _controller => widget.controller;

  /// The hours offered as start times: from the current one on, as many
  /// as the turn timeout spans (at most a day). Fixed when the sheet opens,
  /// so the grid does not shift under the finger at the full hour.
  late final List<int> _offeredHours = warStartHours(
    _controller.turnTimeoutHours,
  );

  /// Start times only matter for a live commander of an online war.
  bool get _picksTimes =>
      _targetHuman && _command == _Command.me && _controller.isOnline;

  bool get _targetHuman =>
      _target != null &&
      _controller.state.dynasty(_target!).status == gc.DynastyStatus.human;

  Future<void> _declare() async {
    final target = _target;
    if (target == null) return;
    final slot = _controller.currentSlot;
    final command = _command;
    final slots = _picksTimes ? (_startSlots.toList()..sort()) : <int>[];
    final screen = widget.screenContext;
    Navigator.pop(context);
    if (slots.isNotEmpty) warnIfNoReminder(screen);
    try {
      await _controller.applyIrreversible(
        gc.DeclareWar(slot: slot, targetSlot: target),
      );
    } on gc.ActionException catch (e) {
      if (screen.mounted) showGameToast(screen, e.message);
      return;
    }
    // A war between two people opens the preparation: answer the own plan
    // with what this sheet chose instead of asking again.
    final plan = _controller.state.pendingDecisions
        .where((d) => d.type == 'warPlan' && d.decidingSlot == slot)
        .firstOrNull;
    if (plan == null || command == _Command.later) return;
    final live = command == _Command.me;
    try {
      await _controller.resolveDecision(plan.id, slot, {
        'auto': !live,
        if (live && _controller.isOnline && slots.isNotEmpty) 'slots': slots,
      });
    } on gc.ActionException catch (e) {
      // Still open: the decision dialog takes over.
      if (screen.mounted) {
        showGameToast(screen, e.message);
        await promptDecisionsFor(screen, _controller, slot);
      }
      return;
    }
    if (live && _controller.isOnline && screen.mounted) {
      announceWarStart(screen, _controller, slot);
    }
  }

  /// What the declaration costs, and whether it breaks the Landfrieden.
  Widget _priceNote(ThemeData theme, int slot, int target) {
    final state = _controller.state;
    final realm = state.realm(slot);
    final pop = gc.warPrice(state, realm, target).popularity;
    final breaks = gc.breaksLandfrieden(state, slot, target);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        tr(
          breaks
              ? realm.rulerId == state.kaiserId
                    ? 'menus.warBreaksKaiser'
                    : 'menus.warBreaks'
              : pop == 0
              ? 'menus.warPriceOutlaw'
              : 'menus.warPrice',
          {'pop': pop, 'realm': realmName(target)},
        ),
        style: breaks
            ? theme.textTheme.bodyMedium?.copyWith(color: context.pk.zinnober)
            : theme.textTheme.bodyMedium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    final state = _controller.visibleState;
    final slot = _controller.currentSlot;
    final targets = declareWarTargets(_controller.state, slot);
    final open = [
      for (final (t, blocked) in targets)
        if (blocked == null) t,
    ];
    final far = [
      for (final (t, blocked) in targets)
        if (blocked != null) (t, blocked),
    ];
    final couple = _target == null ? null : inLawCouple(state, slot, _target!);

    Widget section(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(label, style: theme.textTheme.labelMedium),
    );

    Widget realmRow(int target, {String? blocked}) {
      final realm = state.realm(target);
      final selected = _target == target;
      final until = gc.outlawedUntil(state, target);
      return ListTile(
        enabled: blocked == null,
        selected: selected,
        selectedTileColor: pk.eicheHell,
        selectedColor: pk.leinen,
        leading: RealmShield.of(target, state: state),
        title: Text(realmName(target)),
        subtitle: Text(
          blocked ??
              (until == null
                  ? state.person(realm.rulerId)?.name ?? tr('menus.unknown')
                  : tr('uxm.outlawUntil', {'year': until})),
        ),
        trailing: selected ? Icon(Icons.check, color: pk.messing) : null,
        onTap: () => setState(() => _target = target),
      );
    }

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('war.planTitle'),
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: tr('cancel'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                section(tr('war.planAgainst')),
                if (open.isEmpty)
                  ListTile(
                    enabled: false,
                    title: Text(tr('menus.noSharedBorder')),
                  ),
                for (final t in open) realmRow(t),
                // Realms without a shared border, folded into one line
                // that still names the reason when opened.
                if (far.isNotEmpty)
                  ListTile(
                    title: Text(
                      tr('war.planFarRealms', {'n': far.length}),
                      style: TextStyle(color: pk.leinenMatt),
                    ),
                    trailing: Icon(
                      _showFar ? Icons.expand_less : Icons.expand_more,
                    ),
                    onTap: () => setState(() => _showFar = !_showFar),
                  ),
                if (_showFar)
                  for (final (t, blocked) in far) realmRow(t, blocked: blocked),
                if (_target case final target?
                    when !_controller.state.isClassic)
                  _priceNote(theme, slot, target),
                // A reminder only: marriage ties carry no rule effect.
                if (couple != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      tr('menus.declareWarInLaws', {
                        'a': couple.$1.name,
                        'b': couple.$2.name,
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                if (_targetHuman) ...[
                  section(tr('war.planCommand')),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<_Command>(
                      segments: [
                        ButtonSegment(
                          value: _Command.me,
                          label: Text(tr('war.planCommandMe')),
                        ),
                        ButtonSegment(
                          value: _Command.computer,
                          label: Text(tr('war.planCommandAi')),
                        ),
                        // Arm first, choose later (modern only).
                        if (!_controller.state.isClassic)
                          ButtonSegment(
                            value: _Command.later,
                            label: Text(tr('war.planCommandLater')),
                          ),
                      ],
                      selected: {_command},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) =>
                          setState(() => _command = s.first),
                    ),
                  ),
                  if (_picksTimes) ...[
                    section(tr('war.planStart')),
                    // The same hour grid the defender answers with (design
                    // 2026-12-04, M10) — without proposals to mark yet.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: WarStartPicker(
                        offered: _offeredHours,
                        selected: _startSlots,
                        onChanged: (next) => setState(() => _startSlots = next),
                        fallbackMs: switch (_controller.turnTimeoutHours) {
                          // The preparation deadline is armed with the
                          // declaration: one turn timer from now.
                          final h? =>
                            DateTime.now()
                                .add(Duration(hours: h))
                                .millisecondsSinceEpoch,
                          null => null,
                        },
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: pk.fuge)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr('cancel')),
                ),
                FilledButton(
                  key: const ValueKey('declare-war'),
                  style: FilledButton.styleFrom(
                    backgroundColor: pk.zinnoberFlaeche,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _target == null ? null : _declare,
                  child: Text(
                    _picksTimes && _startSlots.isNotEmpty
                        ? tr('uxw.declareWithTimes', {'n': _startSlots.length})
                        : tr('declareWar'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
