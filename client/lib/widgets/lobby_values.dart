import 'package:material_ui/material_ui.dart';

import '../theme/pk_theme.dart';

/// Settings as a two-column list: label left, value right (design review
/// 2026-12-04, 04/15–17) instead of one running sentence. Each pair wraps
/// on its own when large text leaves no room side by side.
class LobbyValueList extends StatelessWidget {
  const LobbyValueList({super.key, required this.rows});

  final List<(String label, String value)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    return Column(
      children: [
        for (final (i, (label, value)) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: i == 0
                ? null
                : BoxDecoration(
                    border: Border(top: BorderSide(color: pk.fuge)),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: pk.leinenMatt,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: pkTabular,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One tile of [LobbyValueGrid].
@immutable
class LobbyValue {
  const LobbyValue(this.value, this.label, {this.warn = false});

  final String value;
  final String label;

  /// Value in vermilion (e.g. popularity near an uprising).
  final bool warn;
}

/// Key figures as a value grid (design review 2026-12-04, M05 "Mein
/// Reich"): bold tabular number on top, label below. Three columns, two
/// when large text makes three too narrow.
class LobbyValueGrid extends StatelessWidget {
  const LobbyValueGrid({super.key, required this.values});

  final List<LobbyValue> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final columns = constraints.maxWidth / scale >= 260 ? 3 : 2;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final v in values)
              Container(
                width: width,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: pk.nachtholz,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: pk.fuge),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        fontFeatures: pkTabular,
                        color: v.warn ? pk.zinnober : pk.leinen,
                      ),
                    ),
                    // One line that shrinks: a long single word
                    // ("Schatzkammer") would otherwise break mid-word.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        v.label,
                        maxLines: 1,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
