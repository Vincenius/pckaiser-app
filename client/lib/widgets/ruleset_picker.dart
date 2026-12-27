import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' show Ruleset;

import '../l10n/strings.dart';

/// "Regelwerk" picker of the local setup and the online host setup.
/// Server-hosted rooms and the championship are always modern.
class RulesetPicker extends StatelessWidget {
  const RulesetPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Ruleset value;
  final ValueChanged<Ruleset> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label above the full-width segments, like every setup picker.
        Text(tr('setup.rulesetLabel'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<Ruleset>(
            showSelectedIcon: false,
            segments: [
              // The default first.
              ButtonSegment(
                value: Ruleset.modern,
                label: Text(tr('setup.rulesetModern')),
              ),
              ButtonSegment(
                value: Ruleset.classic,
                label: Text(tr('setup.rulesetClassic')),
              ),
            ],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr(
              value == Ruleset.classic
                  ? 'setup.rulesetClassicDesc'
                  : 'setup.rulesetModernDesc',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
