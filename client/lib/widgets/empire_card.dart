import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' show World, cityNames;

import '../game/realm_palette.dart';
import '../game/realm_arms.dart';
import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'realm_picker.dart';
import 'realm_shield.dart';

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
    this.takenReason,
    this.dorfFocusNode,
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

  /// Why a realm in [takenSlots] cannot be chosen ("Gewählt von Anna");
  /// null = the generic "already taken".
  final String Function(int slot)? takenReason;

  /// Focus of the Dorf field, so the setup can jump to an empty one.
  final FocusNode? dorfFocusNode;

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

  /// Opens the realm sheet (arms, "Zufällig" first; taken realms stay
  /// listed but locked with their reason) — replaces the dropdown that
  /// overflowed with "(belegt)" (design review 2026-12-04, 04/13).
  Future<void> _pickRealm(BuildContext context) async {
    final picked = await showRealmPicker(
      context,
      title: tr('game.landLabel'),
      randomLabel: tr('game.random'),
      selected: countrySlot ?? 0,
      choices: [
        for (var slot = 1; slot <= maxSlot; slot++)
          RealmChoice(
            slot,
            lockedReason: takenSlots.contains(slot)
                ? (takenReason?.call(slot) ?? tr('uxl.realmTaken'))
                : null,
          ),
      ],
    );
    if (picked == null) return;
    _countryChanged(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: header,
                ),
              ),
              const SizedBox(height: 12),
            ],
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: name,
              builder: (context, value, _) => TextField(
                controller: name,
                focusNode: nameFocusNode,
                maxLength: nameMaxLength,
                decoration: InputDecoration(
                  labelText: nameLabel,
                  errorText: value.text.trim().isEmpty ? emptyNameError : null,
                  errorMaxLines: 2,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(tr('game.male'))),
                ButtonSegment(value: 1, label: Text(tr('game.female'))),
              ],
              selected: {gender},
              onSelectionChanged: (s) => onGenderChanged(s.first),
            ),
            const SizedBox(height: 12),
            // "Land" at full width with the arms preview in the chosen
            // color; "Erstes Dorf" below (04/14: side by side overflowed).
            Row(
              children: [
                SetupArmsPreview(slot: countrySlot, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: RealmField(
                    label: tr('game.landLabel'),
                    slot: countrySlot,
                    placeholder: tr('game.random'),
                    onTap: () => _pickRealm(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: dorf,
              focusNode: dorfFocusNode,
              maxLength: nameMaxLength,
              decoration: InputDecoration(
                labelText: tr('game.firstVillage'),
                helperText: countrySlot == null ? randomDorfHint : null,
                helperMaxLines: 2,
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            Text(tr('game.colorLabel'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(
              // 40 dp dots in 48 dp tap areas: 8 dp between the dots.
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
                      color: context.pk.zinnober,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tr('setup.colorSimilar'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.pk.zinnober,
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
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: argb == null
            ? theme.colorScheme.surfaceContainerHigh
            : Color(argb),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? theme.colorScheme.onSurface : theme.dividerColor,
          width: selected ? 2.5 : 1,
        ),
      ),
      child: selected
          ? Icon(
              Icons.check,
              size: 18,
              color: argb == null ? theme.colorScheme.onSurface : Colors.white,
            )
          : similar
          ? const Icon(Icons.warning_amber, size: 16, color: Colors.white)
          : argb == null
          ? Icon(
              Icons.shuffle,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            )
          : null,
    );
    // A 40 dp dot in the recommended 48 dp tap area.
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

/// The realm's arms in the chosen map color (design review 2026-12-04,
/// 02/01–04: realms appear as arms in the game); a die while the realm is
/// drawn at random.
class SetupArmsPreview extends StatelessWidget {
  const SetupArmsPreview({
    super.key,
    required this.slot,
    this.color,
    this.width = 40,
  });

  /// Realm slot, or null = "Zufällig".
  final int? slot;

  /// Chosen map color (ARGB), or null = the realm's own.
  final int? color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    if (s == null) {
      final pk = context.pk;
      return Container(
        width: width,
        height: width * 1.2,
        decoration: BoxDecoration(
          color: color == null ? pk.nachtholz : Color(color!),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: pk.fuge),
        ),
        child: Icon(
          Icons.casino_outlined,
          color: color == null ? pk.leinenMatt : pk.leinen,
        ),
      );
    }
    final arms = RealmArms.of(s);
    return RealmShield(
      arms: color == null ? arms : RealmArms(Color(color!), arms.pattern),
      width: width,
    );
  }
}
