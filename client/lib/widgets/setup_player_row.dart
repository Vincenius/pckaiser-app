import 'package:material_ui/material_ui.dart';

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'empire_card.dart' show SetupArmsPreview;

/// A hot-seat player from number 2 on, as one compact row of the new-game
/// setup (design review 2026-12-04, M09): arms in the chosen color, name,
/// land and first village; "Ändern" opens the edit sheet.
class SetupPlayerRow extends StatelessWidget {
  const SetupPlayerRow({
    super.key,
    required this.number,
    required this.name,
    required this.slot,
    required this.dorf,
    required this.gender,
    required this.onEdit,
    required this.onRemove,
    this.color,
    this.error,
  });

  final int number;
  final String name;

  /// Realm slot, or null = "Zufällig".
  final int? slot;
  final int? color;
  final String dorf;
  final int gender;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  /// Shown instead of the details while the row needs fixing.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    final s = slot;
    final details = [
      s == null ? tr('game.random') : realmName(s),
      if (dorf.isNotEmpty) dorf,
      gender == 1 ? tr('game.female') : tr('game.male'),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              SetupArmsPreview(slot: slot, color: color, width: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? tr('setup.playerN', {'n': number}) : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      error ?? details,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: error != null ? pk.zinnober : null,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onEdit, child: Text(tr('uxl.edit'))),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: tr('setup.removePlayer'),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
