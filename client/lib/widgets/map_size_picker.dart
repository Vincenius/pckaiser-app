import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' show MapSize;

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// Shared "Kartengröße" picker (size segments + realm-count slider) for the
/// local and online setup screens — ONE place for the size labels and the
/// per-size realm ranges. Picking a size resets the realm count to that
/// size's default (the caller receives both callbacks).
class MapSizePicker extends StatelessWidget {
  const MapSizePicker({
    super.key,
    required this.mapSize,
    required this.onMapSizeChanged,
    required this.realmCount,
    required this.onRealmCountChanged,
  });

  final MapSize mapSize;

  /// Called with the new size; the caller is expected to also reset its
  /// realm count to `size.defaultRealmCount`.
  final ValueChanged<MapSize> onMapSizeChanged;
  final int realmCount;
  final ValueChanged<int> onRealmCountChanged;

  static String labelFor(MapSize size) => switch (size) {
    MapSize.klein => tr('setup.mapSizeSmall'),
    MapSize.mittel => tr('setup.mapSizeMedium'),
    MapSize.gross => tr('setup.mapSizeLarge'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Label above the full-width segments (design review 02/07).
        Text(tr('setup.mapSizeLabel'), style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<MapSize>(
          showSelectedIcon: false,
          segments: [
            // Large-to-small so the default (Groß) sits first.
            for (final size in MapSize.values.reversed)
              ButtonSegment(value: size, label: Text(labelFor(size))),
          ],
          selected: {mapSize},
          onSelectionChanged: (s) => onMapSizeChanged(s.first),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr('setup.mapSizeHint', {
              'width': mapSize.width,
              'height': mapSize.height,
            }),
            style: theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 16),
        // Value in the label row, bounds under the slider; they follow the
        // map size (Klein: 6–16).
        Row(
          children: [
            Expanded(
              child: Text(tr('uxl.realms'), style: theme.textTheme.titleSmall),
            ),
            Semantics(
              excludeSemantics: true,
              label: tr('setup.realmCountLabel', {'count': realmCount}),
              child: Text(
                '$realmCount',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: pk.messing,
                  fontFeatures: pkTabular,
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: realmCount.toDouble(),
          min: mapSize.minRealmCount.toDouble(),
          max: mapSize.maxRealmCount.toDouble(),
          divisions: mapSize.maxRealmCount - mapSize.minRealmCount,
          label: '$realmCount',
          semanticFormatterCallback: (v) =>
              tr('setup.realmCountLabel', {'count': v.round()}),
          onChanged: (v) => onRealmCountChanged(v.round()),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Text(
                '${mapSize.minRealmCount}',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              Text(
                '${mapSize.maxRealmCount}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
