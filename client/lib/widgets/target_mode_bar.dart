import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// "Pick a tile on the map" (design review M07, "ZielModus"): replaces the
/// top HUD while a pick is active. Cancel sits fixed on the left (48 dp),
/// so a long instruction can never push it off the screen; the text wraps
/// to three lines and the "?" opens the full text. A mandatory pick (lost
/// royal seat) has no way out: [onCancel] null.
class TargetModeBar extends StatelessWidget {
  const TargetModeBar({super.key, required this.instruction, this.onCancel});

  final String instruction;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: pk.eiche.withValues(alpha: 0.97),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: pk.messing, width: 1.5),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: onCancel == null
                    ? Icon(Icons.touch_app, color: pk.messing)
                    : IconButton(
                        tooltip: tr('cancel'),
                        onPressed: onCancel,
                        icon: const Icon(Icons.close),
                      ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('ux.targetTitle'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: pk.messing,
                        ),
                      ),
                      Text(
                        instruction,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: pk.leinen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 48,
                child: IconButton(
                  tooltip: tr('ux.targetHelp'),
                  icon: const Icon(Icons.help_outline),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(tr('ux.targetTitle')),
                      content: SingleChildScrollView(child: Text(instruction)),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(tr('ux.understood')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The confirm bar under the map while a multi-tile pick is active
/// ("Felder übertragen"): the count in the verb, cancel next to it.
class TargetConfirmBar extends StatelessWidget {
  const TargetConfirmBar({
    super.key,
    required this.label,
    required this.onConfirm,
    required this.onCancel,
  });

  final String label;
  final VoidCallback? onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Material(
      color: pk.eiche,
      shape: Border(top: BorderSide(color: pk.fuge)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Row(
          children: [
            TextButton(onPressed: onCancel, child: Text(tr('cancel'))),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: onConfirm,
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
