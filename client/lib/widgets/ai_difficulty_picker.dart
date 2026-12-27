import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' show AiDifficulty;

import '../l10n/strings.dart';

/// Shared "Stärke der KI-Gegner" picker for the local and online setup
/// screens — ONE place for the level labels and descriptions
/// (and the only spot to touch when a level is added: the segments iterate
/// the enum). Label on top, segments at full width below.
class AiDifficultyPicker extends StatelessWidget {
  const AiDifficultyPicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final AiDifficulty value;
  final ValueChanged<AiDifficulty> onChanged;

  static String labelFor(AiDifficulty difficulty) => switch (difficulty) {
    AiDifficulty.leicht => tr('setup.aiEasy'),
    AiDifficulty.mittel => tr('setup.aiMedium'),
    AiDifficulty.schwer => tr('setup.aiHard'),
  };

  static String descriptionFor(AiDifficulty difficulty) => switch (difficulty) {
    AiDifficulty.leicht => tr('setup.aiEasyDesc'),
    AiDifficulty.mittel => tr('setup.aiMediumDesc'),
    AiDifficulty.schwer => tr('setup.aiHardDesc'),
  };

  @override
  Widget build(BuildContext context) {
    // Label above a full-width segment row (design review 2026-12-04,
    // 02/07): side by side, "Stärke der Computergegner" broke mid-word.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<AiDifficulty>(
          showSelectedIcon: false,
          segments: [
            for (final difficulty in AiDifficulty.values)
              ButtonSegment(
                value: difficulty,
                label: Text(labelFor(difficulty), textAlign: TextAlign.center),
              ),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            descriptionFor(value),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
