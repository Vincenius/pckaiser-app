import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'realm_shield.dart';
import 'toast_stack.dart' show showGameToast;

/// One row of [showRealmPicker].
@immutable
class RealmChoice {
  const RealmChoice(
    this.slot, {
    this.title,
    this.subtitle,
    this.lockedReason,
    this.primary = true,
  });

  final int slot;

  /// Row title; defaults to the realm's display name.
  final String? title;

  /// Ruler, human/computer, relation — whatever helps to choose.
  final String? subtitle;

  /// Set when the realm cannot be chosen: the row is dimmed, shows the
  /// reason with a lock, and a tap explains instead of choosing.
  final String? lockedReason;

  /// False rows go into the collapsed "further realms" group (e.g. realms
  /// without a common border).
  final bool primary;
}

/// The one "choose a realm" sheet (design review 2026-12-04,
/// "ReichWählen"): every row shows the realm's arms, name and a subtitle;
/// blocked realms stay listed with their reason. Replaces plain name lists
/// and dropdowns that overflowed with a "(belegt)" suffix.
///
/// [randomLabel] adds a first "random" row that returns 0. A search field
/// appears from 12 rows on. Returns the chosen slot, or null when closed.
Future<int?> showRealmPicker(
  BuildContext context, {
  required String title,
  required List<RealmChoice> choices,
  gc.GameState? state,
  int? selected,
  String? randomLabel,
  String? secondaryGroupLabel,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    builder: (context, scroll) => RealmPickerList(
      title: title,
      choices: choices,
      state: state,
      selected: selected,
      randomLabel: randomLabel,
      secondaryGroupLabel: secondaryGroupLabel,
      scrollController: scroll,
      onPick: (slot) => Navigator.pop(context, slot),
    ),
  ),
);

/// The sheet's content; public for tests and inline use.
class RealmPickerList extends StatefulWidget {
  const RealmPickerList({
    super.key,
    required this.title,
    required this.choices,
    required this.onPick,
    this.state,
    this.selected,
    this.randomLabel,
    this.secondaryGroupLabel,
    this.scrollController,
  });

  final String title;
  final List<RealmChoice> choices;
  final ValueChanged<int> onPick;
  final gc.GameState? state;
  final int? selected;
  final String? randomLabel;
  final String? secondaryGroupLabel;
  final ScrollController? scrollController;

  @override
  State<RealmPickerList> createState() => _RealmPickerListState();
}

class _RealmPickerListState extends State<RealmPickerList> {
  String _query = '';

  String _titleOf(RealmChoice c) => c.title ?? realmName(c.slot);

  bool _matches(RealmChoice c) =>
      _query.isEmpty ||
      _titleOf(c).toLowerCase().contains(_query.toLowerCase()) ||
      (c.subtitle?.toLowerCase().contains(_query.toLowerCase()) ?? false);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = widget.choices.where((c) => c.primary && _matches(c));
    final secondary = widget.choices.where((c) => !c.primary && _matches(c));
    final searching = widget.choices.length >= 12;
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(widget.title, style: theme.textTheme.headlineSmall),
        ),
        if (searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('ux.realmSearch'),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
        if (widget.randomLabel != null && _query.isEmpty)
          _row(
            context,
            leading: const SizedBox(
              width: 28,
              child: Icon(Icons.casino_outlined),
            ),
            title: widget.randomLabel!,
            selected: widget.selected == 0,
            onTap: () => widget.onPick(0),
          ),
        for (final c in primary) _choiceRow(context, c),
        if (secondary.isNotEmpty)
          if (primary.isEmpty || _query.isNotEmpty)
            for (final c in secondary) _choiceRow(context, c)
          else
            ExpansionTile(
              title: Text(
                tr('ux.realmMore', {
                  'label': widget.secondaryGroupLabel ?? tr('ux.realmOthers'),
                  'n': secondary.length,
                }),
              ),
              children: [for (final c in secondary) _choiceRow(context, c)],
            ),
        if (primary.isEmpty && secondary.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr('ux.realmNone'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.pk.leinenSchwach,
              ),
            ),
          ),
      ],
    );
  }

  Widget _choiceRow(BuildContext context, RealmChoice c) {
    final locked = c.lockedReason != null;
    return _row(
      context,
      leading: RealmShield.of(c.slot, state: widget.state, width: 28),
      title: _titleOf(c),
      subtitle: locked ? c.lockedReason : c.subtitle,
      locked: locked,
      selected: widget.selected == c.slot,
      onTap: locked
          ? () => showGameToast(context, c.lockedReason!)
          : () => widget.onPick(c.slot),
    );
  }

  Widget _row(
    BuildContext context, {
    required Widget leading,
    required String title,
    required VoidCallback onTap,
    String? subtitle,
    bool locked = false,
    bool selected = false,
  }) {
    final pk = context.pk;
    final tile = ListTile(
      minTileHeight: 64,
      leading: leading,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null
          ? null
          : Row(
              children: [
                if (locked) ...[
                  Icon(Icons.lock_outline, size: 16, color: pk.leinenSchwach),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
      trailing: selected ? Icon(Icons.check, color: pk.messing) : null,
      selected: selected,
      selectedTileColor: pk.eicheHell,
      selectedColor: pk.leinen,
      onTap: onTap,
    );
    return Semantics(
      enabled: !locked,
      child: Opacity(
        opacity: locked ? 0.55 : 1,
        child: selected
            ? DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: pk.messing, width: 3)),
                ),
                child: tile,
              )
            : tile,
      ),
    );
  }
}

/// A form field that shows the chosen realm (arms + name, ellipsized,
/// never a suffix) and opens [onTap] — the sheet — instead of a dropdown.
class RealmField extends StatelessWidget {
  const RealmField({
    super.key,
    required this.label,
    required this.onTap,
    this.slot,
    this.state,
    this.placeholder,
    this.helperText,
  });

  final String label;
  final int? slot;
  final gc.GameState? state;
  final String? placeholder;
  final String? helperText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 2,
          enabled: onTap != null,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Row(
          children: [
            if (s != null && s > 0) ...[
              RealmShield.of(s, state: state, width: 20),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                s != null && s > 0 ? realmName(s) : (placeholder ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
