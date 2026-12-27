import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart'
    show AiDifficulty, MapSize, defaultWarStartYear, minEventYear;

import '../l10n/strings.dart';
import 'ai_difficulty_picker.dart';
import 'map_size_picker.dart';

/// Latest year the setup accepts for the three event years. The engine has
/// no upper limit, but a game rarely lasts a century: a typo like "10101"
/// would silently switch the event (or every war) off for good.
const int maxEventYear = 1100;

/// Earliest year for "Krieg ab" — the first game year, so wars may be
/// allowed from the very start.
const int minWarStartYear = 1000;

/// Event years are four digits at most — longer input is a typo anyway.
const int _yearDigits = 4;

String? _yearError(
  String text, {
  required int min,
  required String tooEarlyKey,
  required String tooLateKey,
}) {
  final year = int.tryParse(text);
  if (year == null || year < min) return tr(tooEarlyKey, {'year': min});
  if (year > maxEventYear) return tr(tooLateKey, {'year': maxEventYear});
  return null;
}

/// Error for the Reformation year field, or null when valid.
String? reformationYearError(String text) => _yearError(
  text,
  min: minEventYear,
  tooEarlyKey: 'setup.tooEarlyReformation',
  tooLateKey: 'setup.tooLateReformation',
);

/// Error for the Ottoman invasion year field, or null when valid.
String? ottomanYearError(String text) => _yearError(
  text,
  min: minEventYear,
  tooEarlyKey: 'setup.tooEarlyOttoman',
  tooLateKey: 'setup.tooLateOttoman',
);

/// Error for the "Krieg ab" year field, or null when valid.
String? warStartYearError(String text) => _yearError(
  text,
  min: minWarStartYear,
  tooEarlyKey: 'setup.tooEarlyWar',
  tooLateKey: 'setup.tooLateWar',
);

/// Validates the three event-year fields of [AdvancedOptionsCard]; returns
/// the first localized error message or null. Shared by the local and the
/// online setup so both screens accept exactly the same years.
String? validateEventYears({
  required String reformation,
  required String ottoman,
  required String warStart,
}) =>
    reformationYearError(reformation) ??
    ottomanYearError(ottoman) ??
    warStartYearError(warStart);

/// Collapsed "Erweiterte Optionen" card shared by the local new-game screen
/// and the online create-match screen — ONE place for the option labels and
/// explanations so both setups look and read the same. Online-only rows
/// (e.g. the war round timer) slot in via [extras].
class AdvancedOptionsCard extends StatelessWidget {
  const AdvancedOptionsCard({
    super.key,
    required this.reformation,
    required this.ottoman,
    required this.warStart,
    required this.mapSize,
    required this.onMapSizeChanged,
    required this.realmCount,
    required this.onRealmCountChanged,
    required this.aiDifficulty,
    required this.onAiDifficultyChanged,
    required this.suggestChildNames,
    required this.onSuggestChildNamesChanged,
    this.extras = const [],
    this.controller,
  });

  final TextEditingController reformation;
  final TextEditingController ottoman;
  final TextEditingController warStart;
  final MapSize mapSize;

  /// Callers reset their realm count to the new size's default (see
  /// [MapSizePicker.onMapSizeChanged]).
  final ValueChanged<MapSize> onMapSizeChanged;
  final int realmCount;
  final ValueChanged<int> onRealmCountChanged;
  final AiDifficulty aiDifficulty;
  final ValueChanged<AiDifficulty> onAiDifficultyChanged;
  final bool suggestChildNames;
  final ValueChanged<bool> onSuggestChildNamesChanged;

  /// Extra option rows shown above the common ones (online: war round timer).
  final List<Widget> extras;

  /// Lets the setup open the card when a year field holds an error.
  final ExpansibleController? controller;

  /// One line for the collapsed card: "Groß · 30 Reiche · Computer: Mittel".
  String get summary => tr('uxl.advancedSummary', {
    'size': MapSizePicker.labelFor(mapSize),
    'n': realmCount,
    'ai': AiDifficultyPicker.labelFor(aiDifficulty),
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        // The card already frames the section — no open/closed borders
        // (narrower than overriding dividerColor for all descendants).
        shape: const Border(),
        collapsedShape: const Border(),
        controller: controller,
        // Collapsed by default: beginners need not touch any of it, the
        // summary says what they get (design review 2026-12-04, M09).
        leading: const Icon(Icons.tune),
        title: Text(tr('setup.advancedOptions')),
        subtitle: Text(summary),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          ...extras,
          MapSizePicker(
            mapSize: mapSize,
            onMapSizeChanged: onMapSizeChanged,
            realmCount: realmCount,
            onRealmCountChanged: onRealmCountChanged,
          ),
          const SizedBox(height: 16),
          AiDifficultyPicker(
            label: tr('setup.aiStrengthLabel'),
            value: aiDifficulty,
            onChanged: onAiDifficultyChanged,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _YearField(
                  controller: reformation,
                  label: tr('setup.reformationYearLabel'),
                  hint: tr('setup.originalYearHint', {'year': 1020}),
                  validate: reformationYearError,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _YearField(
                  controller: ottoman,
                  label: tr('setup.ottomanInvasionLabel'),
                  hint: tr('setup.originalYearHint', {'year': 1040}),
                  validate: ottomanYearError,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _YearField(
            controller: warStart,
            label: tr('setup.warStartYearLabel'),
            // The allowed range up front, so the host need not guess it
            // from an error.
            hint: tr('setup.warStartYearHint', {
              'min': minWarStartYear,
              'max': maxEventYear,
              'year': defaultWarStartYear,
            }),
            validate: warStartYearError,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: suggestChildNames,
            onChanged: onSuggestChildNamesChanged,
            title: Text(tr('setup.childNamesTitle')),
            subtitle: Text(tr('setup.childNamesSubtitle')),
          ),
        ],
      ),
    );
  }
}

/// A year input: digits only, at most four, and its error shown right at
/// the field while the value is out of range (it updates as you type).
class _YearField extends StatelessWidget {
  const _YearField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.validate,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final String? Function(String text) validate;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        maxLength: _yearDigits,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          helperText: hint,
          errorText: validate(value.text),
          errorMaxLines: 3,
          counterText: '',
        ),
      ),
    );
  }
}
