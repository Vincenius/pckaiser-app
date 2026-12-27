import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'toast_stack.dart' show showGameToast;

/// The one action sheet (design review 2026-12-04, "AktionsSheet", mockup
/// M03): a drag handle, a pinned head (title, optional value chip, close)
/// and the rows below, which scroll on their own when the sheet runs out
/// of height. Handel, Militär, Spionage, Dynastie, Info, the troop sheet
/// and the tile sheet all use it.
Future<T?> showMenuSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext sheetContext) builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // [MenuSheet] draws its own handle inside the pinned head.
  showDragHandle: false,
  builder: builder,
);

/// The content of [showMenuSheet]: head plus scrolling rows. The sheet is
/// as tall as its rows, at most 90 % of the screen.
class MenuSheet extends StatelessWidget {
  const MenuSheet({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.value,
    this.head,
    this.actions = const [],
    this.titleIsName = true,
  });

  final String title;

  /// One line under the title (owner, coordinate, ruler …).
  final String? subtitle;

  /// Short figure beside the title, e.g. the treasury ("40000 T").
  final String? value;

  /// Pinned below the title, above the scrolling rows (e.g. a troop's
  /// strength and place) — stays visible while the rows scroll.
  final Widget? head;

  /// Extra icon buttons left of "close" (e.g. the family tree).
  final List<Widget> actions;

  /// Whether [title] is set in the blackletter title face (sheet titles,
  /// realm names). Long running text (a tile description) stays plain.
  final bool titleIsName;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 2),
                decoration: BoxDecoration(
                  color: pk.fuge,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 4, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: titleIsName
                              ? pkTitle(26, color: pk.leinen)
                              : theme.textTheme.titleLarge,
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: pk.leinenMatt,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 8),
                    MenuChip(value!, icon: Icons.savings_outlined),
                  ],
                  ...actions,
                  IconButton(
                    tooltip: tr('uxm.close'),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            ?head,
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(top: 4, bottom: 16),
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small caps line above a group of rows ("EINNAHMEN", "MARKT" …), with an
/// optional trailing widget (e.g. a chip).
class MenuGroupHeader extends StatelessWidget {
  const MenuGroupHeader(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, trailing == null ? 20 : 8, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: pk.leinenSchwach,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The divider before the final group ("Reich oder Land abgeben",
/// "Truppe auflösen") at the very bottom of a sheet.
class MenuFinalDivider extends StatelessWidget {
  const MenuFinalDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      Divider(height: 24, indent: 16, endIndent: 16, color: context.pk.fuge);
}

/// One row of an action sheet: leading icon (24, brass), title, subtitle
/// (max. two lines), trailing value and chevron.
///
/// States: [disabledReason] dims the row and names the reason with a lock
/// (a tap explains it in a toast instead of doing nothing);
/// [destructive] sets icon and title in vermilion (final actions);
/// [loading] swaps the chevron for a spinner. A row without [onTap] is a
/// plain information line (no ripple, no chevron).
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.subtitleWidget,
    this.value,
    this.trailing,
    this.chips = const [],
    this.disabledReason,
    this.destructive = false,
    this.loading = false,
    this.chevron = true,
    this.onTap,
  });

  final String title;
  final IconData? icon;

  /// Replaces [icon] (arms, gender marks, a rank number).
  final Widget? leading;
  final String? subtitle;

  /// Replaces [subtitle] when a row needs more than text (an intel table).
  final Widget? subtitleWidget;

  /// The expected result, right-aligned ("bis 672 T", "100 %").
  final String? value;

  /// Extra trailing widget (a chip, a crosshair).
  final Widget? trailing;

  /// Small status chips under the title ("Erbe", "heiratsfähig").
  final List<String> chips;
  final String? disabledReason;
  final bool destructive;
  final bool loading;

  /// Shows the chevron for tappable rows; off for rows that act at once
  /// and keep the sheet open (drill).
  final bool chevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final locked = disabledReason != null;
    final accent = destructive ? pk.zinnober : pk.messing;
    final dim = locked ? 0.55 : 1.0;
    final titleStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: destructive ? pk.zinnober : pk.leinen,
    );
    final subStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 14,
      color: pk.leinenMatt,
    );
    final lead =
        leading ?? (icon == null ? null : Icon(icon, size: 24, color: accent));

    Widget? sub;
    if (locked) {
      sub = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 4),
            child: Icon(Icons.lock_outline, size: 15, color: pk.zinnober),
          ),
          Expanded(
            child: Text(
              disabledReason!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: subStyle?.copyWith(color: pk.zinnober),
            ),
          ),
        ],
      );
    } else if (subtitleWidget != null) {
      sub = subtitleWidget;
    } else if (subtitle != null) {
      sub = Text(
        subtitle!,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: subStyle,
      );
    }
    if (chips.isNotEmpty) {
      sub = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?sub,
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [for (final c in chips) MenuChip(c)],
            ),
          ),
        ],
      );
    }

    final showChevron = chevron && onTap != null && !locked;
    final trailingParts = <Widget>[
      if (value != null)
        Text(
          value!,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: pkTabular,
            color: pk.leinen,
          ),
        ),
      ?trailing,
      if (loading)
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      else if (showChevron)
        Icon(Icons.chevron_right, size: 20, color: pk.leinenSchwach),
    ];

    final tile = ListTile(
      minTileHeight: 64,
      minVerticalPadding: 8,
      enabled: !locked,
      leading: lead == null ? null : Opacity(opacity: dim, child: lead),
      title: Opacity(
        opacity: dim,
        child: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: titleStyle,
        ),
      ),
      subtitle: sub,
      trailing: trailingParts.isEmpty
          ? null
          : Opacity(
              opacity: dim,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: trailingParts,
              ),
            ),
      onTap: locked || loading ? null : onTap,
    );
    if (!locked) return tile;
    return Semantics(
      enabled: false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showGameToast(context, disabledReason!),
        child: tile,
      ),
    );
  }
}

/// A small value or status chip (header treasury, capacity, "Erbe").
class MenuChip extends StatelessWidget {
  const MenuChip(this.label, {super.key, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: pk.eicheHell,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: pk.fuge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: pk.messing),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: pkTabular,
              color: pk.leinen,
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet, non-tappable line for "nothing here": icon plus one sentence
/// saying what would appear (no ripple, muted colour).
class MenuEmptyState extends StatelessWidget {
  const MenuEmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.trailing,
  });

  final IconData icon;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
      child: Row(
        children: [
          Icon(icon, size: 24, color: pk.leinenSchwach),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: pk.leinenSchwach),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A short hint line at the top of a list (shown once instead of in every
/// row).
class MenuHint extends StatelessWidget {
  const MenuHint(this.text, {super.key, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: pk.kobaltGrund,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: pk.kobalt),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: pk.leinen),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Espionage results ---------------------------------------------------

/// The rows of one intel report as (label, value) pairs; estimates carry
/// the "~" the footnote ([IntelEstimateNote]) explains.
List<(String, String)> intelRows(gc.IntelReport report) {
  final v = report.values;
  return [
    if (v.containsKey('unitCount'))
      (
        tr('uxm.intelUnits'),
        v['unitCount'] == 0
            ? tr('uxm.intelNone')
            : tr('uxm.intelUnitsValue', {'n': v['unitCount']}),
      ),
    if (v.containsKey('treasury'))
      (tr('uxm.intelTreasury'), '~${v['treasury']} T'),
    if (v.containsKey('grainStock'))
      (tr('uxm.intelGrain'), '~${v['grainStock']}'),
    if (v.containsKey('livestockStock'))
      (tr('uxm.intelCattle'), '~${v['livestockStock']}'),
    if (v.containsKey('population'))
      (tr('uxm.intelPopulation'), '~${v['population']}'),
    if (v.containsKey('armySize'))
      (tr('uxm.intelArmy'), tr('uxm.intelMen', {'n': '~${v['armySize']}'})),
    if (v.containsKey('guardLevel'))
      (tr('uxm.intelGuards'), '~${v['guardLevel']}'),
  ];
}

/// One or more intel reports as a two-column value list (label | value),
/// each block headed by the year the spies saw it.
class IntelTable extends StatelessWidget {
  const IntelTable(this.reports, {super.key});

  final List<gc.IntelReport> reports;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final label = theme.textTheme.bodyMedium?.copyWith(color: pk.leinenMatt);
    final value = theme.textTheme.bodyMedium?.copyWith(
      color: pk.leinen,
      fontWeight: FontWeight.w600,
      fontFeatures: pkTabular,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final report in reports) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text(
              tr('uxm.intelAsOf', {'year': report.year}),
              style: theme.textTheme.labelMedium?.copyWith(
                color: pk.leinenSchwach,
              ),
            ),
          ),
          for (final (l, v) in intelRows(report))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(l, style: label)),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(v, style: value, textAlign: TextAlign.end),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// The one footnote explaining the "~" of spied figures.
class IntelEstimateNote extends StatelessWidget {
  const IntelEstimateNote({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
    child: Text(
      tr('uxm.intelEstimate'),
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: context.pk.leinenSchwach),
    ),
  );
}
