import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../services/online_service.dart';
import '../services/push_kinds.dart' show pushWarStartSoon;
import '../services/settings_service.dart';
import '../theme/pk_theme.dart';
import 'decisions.dart' show formatWarStartTime;
import 'toast_stack.dart' show showGameToast;

/// The start hours a live commander may offer (epoch ms, full UTC hours):
/// the current hour ("Jetzt") and the following ones, as many as the turn
/// timer spans — at most a day. Full UTC hours, so both players' offers land
/// on identical instants and can match.
List<int> warStartHours(int? turnTimeoutHours, {DateTime? now}) {
  final utc = (now ?? DateTime.now()).toUtc();
  final hour = DateTime.utc(utc.year, utc.month, utc.day, utc.hour);
  final count = turnTimeoutHours == null ? 24 : turnTimeoutHours.clamp(1, 24);
  return [
    for (var i = 0; i < count; i++)
      hour.add(Duration(hours: i)).millisecondsSinceEpoch,
  ];
}

/// Whether the war-start reminder push (15 min before an agreed start) is
/// on — the global setting from Options ▸ Notifications.
bool warReminderEnabled() =>
    SettingsService.instance?.pushEnabled(pushWarStartSoon) ?? true;

/// The hint shown when a time choice is confirmed without the reminder.
void warnIfNoReminder(BuildContext context) {
  if (!warReminderEnabled() && context.mounted) {
    showGameToast(context, tr('uxw.reminderOffHint'));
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

/// The war start grid (design 2026-12-04, M10), shared by the attacker's
/// campaign sheet and the defender's time choice: on top the result (the
/// earliest common time and the fallback), the hours grouped by day in
/// four columns, night hours folded away, and the reminder switch.
///
/// Three tile states, never by color alone: the opponent's proposal has a
/// cobalt frame and dot, the own choice a brass fill, both together the
/// brass fill with the cobalt frame and dot. [selected] is edited in place
/// and reported through [onChanged].
class WarStartPicker extends StatefulWidget {
  const WarStartPicker({
    super.key,
    required this.offered,
    required this.selected,
    required this.onChanged,
    this.opponent = const {},
    this.showOpponent = false,
    this.opponentAnswered = false,
    this.opponentDelegated = false,
    this.fallbackMs,
  });

  /// Offerable hours (epoch ms), the first being the current hour.
  final List<int> offered;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  /// The opponent's accepted hours.
  final Set<int> opponent;

  /// Whether this side answers second and sees the opponent's offer.
  final bool showOpponent;
  final bool opponentAnswered;

  /// The opponent let the computer lead: the own earliest hour decides.
  final bool opponentDelegated;

  /// When the war starts without a common hour; null when unknown.
  final int? fallbackMs;

  @override
  State<WarStartPicker> createState() => _WarStartPickerState();
}

class _WarStartPickerState extends State<WarStartPicker> {
  bool _showNight = false;
  late bool _reminder = warReminderEnabled();

  Set<int> get _theirs => widget.showOpponent && !widget.opponentDelegated
      ? widget.opponent.intersection(widget.offered.toSet())
      : const {};

  static DateTime _local(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();

  bool _isNight(int ms) => _local(ms).hour < 6;

  void _set(Set<int> next) => widget.onChanged(next);

  void _toggle(int ms) {
    final next = {...widget.selected};
    if (!next.remove(ms)) next.add(ms);
    _set(next);
  }

  Future<void> _setReminder(bool on) async {
    setState(() => _reminder = on);
    await SettingsService.instance?.setPushEnabled(pushWarStartSoon, on);
    // The server decides what to send: upload the switch like the options
    // screen does. A failed upload is retried on the next launch.
    unawaited(_syncPush());
  }

  static Future<void> _syncPush() async {
    try {
      final online = await OnlineService.load();
      if (online.isConfigured) await online.syncPushPrefs();
    } catch (_) {
      // Offline or not set up: the options screen's next sync catches up.
    }
  }

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return tr('dec.today');
    if (day == today.add(const Duration(days: 1))) return tr('dec.tomorrow');
    return tr(_weekdayKeys[day.weekday - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theirs = _theirs;
    final first = widget.offered.isEmpty ? null : widget.offered.first;
    // Night hours stay folded unless the opponent (or this side before)
    // offered one there; the current hour always shows.
    final nightNeeded = widget.offered.any(
      (ms) =>
          ms != first &&
          _isNight(ms) &&
          (theirs.contains(ms) || widget.selected.contains(ms)),
    );
    final hasNight = widget.offered.any((ms) => ms != first && _isNight(ms));
    final showNight = _showNight || nightNeeded;
    final shown = [
      for (final ms in widget.offered)
        if (ms == first || showNight || !_isNight(ms)) ms,
    ];
    final days = <DateTime, List<int>>{};
    for (final ms in shown) {
      final l = _local(ms);
      days.putIfAbsent(DateTime(l.year, l.month, l.day), () => []).add(ms);
    }
    final muted = TextStyle(fontSize: 13, color: pk.leinenMatt);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _resultCard(context, theirs),
        if (_opponentLine() case final line?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(line, style: muted),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 4,
            children: [
              if (theirs.isNotEmpty)
                TextButton.icon(
                  key: const ValueKey('war-start-take'),
                  onPressed: () => _set({...widget.selected, ...theirs}),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text(
                    tr('uxw.startTakeProposals', {'n': theirs.length}),
                  ),
                ),
              if (widget.selected.isNotEmpty)
                TextButton(
                  onPressed: () => _set({}),
                  child: Text(tr('uxw.startClear')),
                ),
            ],
          ),
        ),
        for (final MapEntry(key: day, value: hours) in days.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              _dayLabel(day),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: pk.leinenMatt,
              ),
            ),
          ),
          for (var i = 0; i < hours.length; i += 4)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (var j = i; j < i + 4; j++) ...[
                    if (j > i) const SizedBox(width: 6),
                    Expanded(
                      child: j < hours.length
                          ? _tile(context, hours[j], hours[j] == first, theirs)
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
        ],
        if (hasNight && !nightNeeded)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showNight = !_showNight),
              icon: Icon(_showNight ? Icons.expand_less : Icons.expand_more),
              label: Text(
                tr(_showNight ? 'uxw.startNightHide' : 'uxw.startNightShow'),
              ),
            ),
          ),
        if (theirs.isNotEmpty) _legend(context),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: pk.fuge)),
          ),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(
              _reminder
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              color: pk.messing,
            ),
            title: Text(tr('uxw.reminder')),
            subtitle: _reminder
                ? null
                : Text(
                    tr('uxw.reminderOffHint'),
                    style: TextStyle(color: pk.zinnober),
                  ),
            value: _reminder,
            onChanged: _setReminder,
          ),
        ),
      ],
    );
  }

  String? _opponentLine() {
    if (!widget.showOpponent) return null;
    if (!widget.opponentAnswered) return tr('dec.warStartEnemyPending');
    if (widget.opponentDelegated) return tr('dec.warStartEnemyDelegated');
    if (widget.opponent.isEmpty) return tr('dec.warStartEnemyNoTimes');
    return null;
  }

  /// The answer first (M10): when the war begins with this choice, and
  /// the fallback when no hour matches.
  Widget _resultCard(BuildContext context, Set<int> theirs) {
    final pk = context.pk;
    final own = widget.selected.toList()..sort();
    final common = own.where(theirs.contains).toList();
    final (label, value, note) = switch ((
      widget.showOpponent,
      widget.opponentAnswered,
      widget.opponentDelegated,
    )) {
      (true, _, true) => (tr('uxw.startBegin'), own.firstOrNull, null),
      (true, true, false) => (
        tr('uxw.startEarliestCommon'),
        common.firstOrNull,
        null,
      ),
      _ => (
        tr('uxw.startEarliestOwn'),
        own.firstOrNull,
        own.isEmpty ? null : tr('uxw.startOwnNeedsMatch'),
      ),
    };
    final fallback = widget.fallbackMs;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: pk.kobaltGrund,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: pk.fuge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: pk.kobalt,
            ),
          ),
          Text(
            value == null ? tr('uxw.startNone') : formatWarStartTime(value),
            key: const ValueKey('war-start-result'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: pkTabular,
              color: pk.leinen,
            ),
          ),
          if (note != null)
            Text(note, style: TextStyle(fontSize: 12, color: pk.leinenMatt)),
          const SizedBox(height: 2),
          Text(
            fallback == null
                ? tr('uxw.startFallback')
                : tr('uxw.startFallbackAt', {
                    'time': formatWarStartTime(fallback),
                  }),
            style: TextStyle(fontSize: 12, color: pk.leinenMatt),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, int ms, bool isFirst, Set<int> theirs) {
    final pk = context.pk;
    final mine = widget.selected.contains(ms);
    final proposed = theirs.contains(ms);
    final l = _local(ms);
    final label = isFirst
        ? tr('uxw.startNow')
        : '${l.hour.toString().padLeft(2, '0')}:'
              '${l.minute.toString().padLeft(2, '0')}';
    return Semantics(
      button: true,
      selected: mine,
      label: [
        label,
        if (proposed) tr('uxw.semProposed'),
        tr(mine ? 'uxw.semSelected' : 'uxw.semNotSelected'),
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: mine ? pk.messing : pk.eicheHell,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: proposed ? pk.kobalt : pk.fuge,
            width: proposed ? 2.5 : 1,
          ),
        ),
        child: InkWell(
          key: ValueKey('war-start-$ms'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => _toggle(ms),
          child: SizedBox(
            height: 48,
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: pkTabular,
                          color: mine ? pk.aufMessing : pk.leinen,
                        ),
                      ),
                    ),
                  ),
                ),
                if (proposed) Positioned(top: 5, right: 5, child: _dot(pk)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _dot(PkColors pk) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      color: pk.kobalt,
      shape: BoxShape.circle,
      border: Border.all(color: pk.kobaltGrund, width: 1.5),
    ),
  );

  Widget _legend(BuildContext context) {
    final pk = context.pk;
    Widget swatch({required bool mine, required bool proposed}) => Container(
      width: 22,
      height: 16,
      decoration: BoxDecoration(
        color: mine ? pk.messing : pk.eicheHell,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: proposed ? pk.kobalt : pk.fuge,
          width: proposed ? 2 : 1,
        ),
      ),
      alignment: Alignment.topRight,
      child: proposed ? _dot(pk) : null,
    );
    Widget entry(Widget sample, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        sample,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontSize: 12, color: pk.leinenMatt),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          entry(swatch(mine: false, proposed: true), tr('uxw.legendOpponent')),
          entry(swatch(mine: true, proposed: false), tr('uxw.legendOwn')),
          entry(swatch(mine: true, proposed: true), tr('uxw.legendBoth')),
        ],
      ),
    );
  }
}

/// The time choice as a sheet (defender, or a revision from the war
/// panel): the grid, a footer verb with the count, and "Ohne Vorschlag".
/// Returns the picked hours (epoch ms, sorted; empty = no proposal) or
/// null when [cancellable] and closed.
Future<List<int>?> showWarStartSheet(
  BuildContext context, {
  required List<int> offered,
  Iterable<int> initial = const [],
  Iterable<int> opponent = const [],
  bool opponentAnswered = false,
  bool opponentDelegated = false,
  int? fallbackMs,
  String? intro,
  bool cancellable = false,
}) async {
  final result = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    isDismissible: cancellable,
    enableDrag: cancellable,
    builder: (sheetContext) => PopScope(
      canPop: cancellable,
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: _WarStartSheet(
          offered: offered,
          initial: initial.where(offered.contains).toSet(),
          opponent: opponent.toSet(),
          opponentAnswered: opponentAnswered,
          opponentDelegated: opponentDelegated,
          fallbackMs: fallbackMs,
          intro: intro,
          cancellable: cancellable,
        ),
      ),
    ),
  );
  if (result != null && result.isNotEmpty && context.mounted) {
    warnIfNoReminder(context);
  }
  return result;
}

class _WarStartSheet extends StatefulWidget {
  const _WarStartSheet({
    required this.offered,
    required this.initial,
    required this.opponent,
    required this.opponentAnswered,
    required this.opponentDelegated,
    required this.fallbackMs,
    required this.intro,
    required this.cancellable,
  });

  final List<int> offered;
  final Set<int> initial;
  final Set<int> opponent;
  final bool opponentAnswered;
  final bool opponentDelegated;
  final int? fallbackMs;
  final String? intro;
  final bool cancellable;

  @override
  State<_WarStartSheet> createState() => _WarStartSheetState();
}

class _WarStartSheetState extends State<_WarStartSheet> {
  late Set<int> _picked = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final n = _picked.length;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('dec.warStartTitle'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                if (widget.cancellable)
                  IconButton(
                    tooltip: tr('cancel'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              widget.intro ?? tr('uxw.startIntro'),
              style: TextStyle(color: pk.leinenMatt),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              children: [
                WarStartPicker(
                  offered: widget.offered,
                  selected: _picked,
                  onChanged: (next) => setState(() => _picked = next),
                  opponent: widget.opponent,
                  showOpponent: true,
                  opponentAnswered: widget.opponentAnswered,
                  opponentDelegated: widget.opponentDelegated,
                  fallbackMs: widget.fallbackMs,
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: pk.fuge)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowSpacing: 4,
              overflowAlignment: OverflowBarAlignment.end,
              children: [
                TextButton(
                  key: const ValueKey('war-start-none'),
                  onPressed: () => Navigator.pop(context, <int>[]),
                  child: Text(tr('uxw.startNoProposal')),
                ),
                FilledButton(
                  key: const ValueKey('war-start-confirm'),
                  onPressed: n == 0
                      ? null
                      : () => Navigator.pop(context, _picked.toList()..sort()),
                  child: Text(tr('uxw.startConfirmN', {'n': n})),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
