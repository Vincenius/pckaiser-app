import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' show World, cityNames;

import '../game/realm_palette.dart';
import '../l10n/labels.dart';
import '../l10n/strings.dart';

/// One player's empire choices — founder name, gender, Land (including
/// "Zufällig") and first Dorf. Shared by the local setup's player cards and
/// the online setup's "Dein Reich" section so the two screens cannot drift.
///
/// The Dorf pre-fill is deliberately conservative: picking a Land only
/// overwrites the field while it holds a previous auto-fill (empty or a
/// historical village name), and switching to "Zufällig" only clears such
/// an auto-fill — a name the player typed is never silently discarded.
class EmpireCard extends StatelessWidget {
  const EmpireCard({
    super.key,
    required this.name,
    required this.nameLabel,
    required this.nameMaxLength,
    required this.dorf,
    required this.gender,
    required this.onGenderChanged,
    required this.countrySlot,
    required this.onCountryChanged,
    required this.color,
    required this.onColorChanged,
    this.maxSlot = World.realmCount,
    this.takenSlots = const {},
    this.takenColors = const {},
    this.randomDorfHint,
    this.header,
    this.nameFocusNode,
    this.emptyNameError,
  });

  final TextEditingController name;
  final String nameLabel;
  final int nameMaxLength;
  final TextEditingController dorf;
  final int gender;
  final ValueChanged<int> onGenderChanged;

  /// Realm slot 1–[maxSlot], or null = "Zufällig".
  final int? countrySlot;
  final ValueChanged<int?> onCountryChanged;

  /// Chosen map color (ARGB from [RealmPalette.setupChoices]), or null =
  /// the slot-derived default ("Automatisch").
  final int? color;
  final ValueChanged<int?> onColorChanged;

  /// Colors (ARGB) already claimed by other players — greyed out and
  /// unselectable so two realms never share a map color.
  final Set<int> takenColors;

  /// Highest selectable realm slot — the game's realm count (local setup:
  /// the configured value; online joiners see the full 1–30 list, the
  /// server validates against the match settings).
  final int maxSlot;

  /// Realm slots already claimed by other players (online join) — shown
  /// greyed out and unselectable. Empty for local setup and hosting.
  final Set<int> takenSlots;

  /// Helper text under the Dorf field while "Zufällig" is selected: an
  /// empty Dorf falls back to the drawn realm's village (locally and on
  /// the server).
  final String? randomDorfHint;

  /// Optional first row inside the card (local setup: "Spieler N" + remove).
  final Widget? header;

  /// Focus of the name field, so the setup can jump to it when it is empty.
  final FocusNode? nameFocusNode;

  /// Shown under the name field while it is empty; null = no error (yet).
  final String? emptyNameError;

  /// True while [dorf] holds a value this card itself may overwrite: empty
  /// or one of the historical village names (i.e. a previous auto-fill).
  bool get _dorfIsAutoFill {
    final text = dorf.text.trim();
    return text.isEmpty || cityNames.contains(text);
  }

  void _countryChanged(int? slot) {
    if (_dorfIsAutoFill) {
      dorf.text = slot == null ? '' : cityNames[slot - 1];
    }
    onCountryChanged(slot);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ?header,
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: name,
              builder: (context, value, _) => TextField(
                controller: name,
                focusNode: nameFocusNode,
                maxLength: nameMaxLength,
                decoration: InputDecoration(
                  labelText: nameLabel,
                  errorText: value.text.trim().isEmpty ? emptyNameError : null,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text(tr('game.male'))),
                      ButtonSegment(value: 1, label: Text(tr('game.female'))),
                    ],
                    selected: {gender},
                    onSelectionChanged: (s) => onGenderChanged(s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    // The FormField owns its selection state; the key
                    // rebuilds it whenever the parent-managed value or the
                    // slot range changes (map-size shrink resets picks
                    // beyond the new realm count — without the key the
                    // stale internal value would not even be in `items`).
                    key: ValueKey('land-$countrySlot-$maxSlot'),
                    initialValue: countrySlot,
                    decoration: InputDecoration(
                      labelText: tr('game.landLabel'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(tr('game.random')),
                      ),
                      for (var slot = 1; slot <= maxSlot; slot++)
                        if (takenSlots.contains(slot))
                          // Already claimed by another player — greyed and
                          // unselectable (the server still validates on join).
                          DropdownMenuItem(
                            value: slot,
                            enabled: false,
                            child: Text(
                              tr('game.landTaken', {'name': realmName(slot)}),
                              style: TextStyle(
                                color: Theme.of(context).disabledColor,
                              ),
                            ),
                          )
                        else
                          DropdownMenuItem(
                            value: slot,
                            child: Text(realmName(slot)),
                          ),
                    ],
                    onChanged: _countryChanged,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: dorf,
                    maxLength: nameMaxLength,
                    decoration: InputDecoration(
                      labelText: tr('game.firstVillage'),
                      helperText: countrySlot == null ? randomDorfHint : null,
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                tr('game.colorLabel'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                // No gaps: each swatch already brings a 48 px tap area.
                children: [
                  _colorSwatch(context, null, tr('game.colorAuto')),
                  for (var i = 0; i < RealmPalette.setupChoices.length; i++)
                    _colorSwatch(
                      context,
                      RealmPalette.setupChoices[i].toARGB32(),
                      tr('game.color.${RealmPalette.setupChoiceNames[i]}'),
                    ),
                ],
              ),
            ),
            // Warn, don't block: two near-identical realms are hard to
            // tell apart on the map, but the pick stays the player's.
            if (color != null && _similarToTaken(color!))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber,
                      size: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tr('setup.colorSimilar'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Whether [argb] comes close to a color another player already picked
  /// (the same color counts as taken, not similar).
  bool _similarToTaken(int argb) => takenColors.any(
    (other) =>
        other != argb && RealmPalette.looksSimilar(Color(argb), Color(other)),
  );

  /// One tappable color dot; null = "Automatisch" (the slot-derived
  /// default). A color another player already claimed is greyed out, one
  /// close to it carries a warning mark.
  /// [label] names the color for the tooltip and screen readers.
  Widget _colorSwatch(BuildContext context, int? argb, String label) {
    final theme = Theme.of(context);
    final selected = color == argb;
    final taken = argb != null && !selected && takenColors.contains(argb);
    final similar = argb != null && !taken && _similarToTaken(argb);
    final swatch = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: argb == null ? theme.colorScheme.surfaceContainerHigh : Color(argb),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? theme.colorScheme.onSurface : theme.dividerColor,
          width: selected ? 2.5 : 1,
        ),
      ),
      child: selected
          ? Icon(Icons.check,
              size: 18,
              color: argb == null ? theme.colorScheme.onSurface : Colors.white)
          : similar
          ? const Icon(Icons.warning_amber, size: 16, color: Colors.white)
          : argb == null
              ? Icon(Icons.shuffle,
                  size: 16, color: theme.colorScheme.onSurfaceVariant)
              : null,
    );
    // The dot stays 32 px, the tap area is the recommended 48 px.
    final target = SizedBox.square(dimension: 48, child: Center(child: swatch));
    return Tooltip(
      message: similar
          ? tr('setup.colorSimilarLabel', {'color': label})
          : label,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: !taken,
        label: taken
            ? tr('game.colorTaken', {'color': label})
            : similar
            ? tr('setup.colorSimilarLabel', {'color': label})
            : label,
        excludeSemantics: true,
        child: taken
            ? Opacity(opacity: 0.25, child: target)
            : InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onColorChanged(argb),
                child: target,
              ),
      ),
    );
  }
}
