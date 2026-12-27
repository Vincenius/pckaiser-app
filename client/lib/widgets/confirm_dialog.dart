import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// The one confirmation dialog (design review 2026-12-04, "Bestätigungs-
/// Dialog"): the title names the action and its object ("Truppe
/// übergeben"), never a yes/no question; one sentence says what follows;
/// an optional [summary] line carries the amount or recipient. The buttons
/// are "Abbrechen" and a verb ([confirmLabel]) — never "OK", "Ja", "Nein".
///
/// [destructive] marks what cannot be taken back (leave, give away,
/// disband): the verb button turns vermilion. Buttons stack full width
/// when they do not fit side by side (German, large text).
///
/// Returns true only when the verb was chosen.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? body,
  String? summary,
  bool destructive = false,
  String? cancelLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: title,
      confirmLabel: confirmLabel,
      body: body,
      summary: summary,
      destructive: destructive,
      cancelLabel: cancelLabel,
    ),
  );
  return result == true;
}

/// The widget behind [confirmAction]; public for dialogs that need an
/// extra child (e.g. a "don't ask again" checkbox) via [extra].
class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.body,
    this.summary,
    this.destructive = false,
    this.cancelLabel,
    this.extra,
    this.onConfirm,
  });

  final String title;
  final String confirmLabel;
  final String? body;
  final String? summary;
  final bool destructive;
  final String? cancelLabel;
  final Widget? extra;

  /// Called instead of popping `true` when set (the caller pops).
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final cancel = TextButton(
      onPressed: () => Navigator.pop(context, false),
      child: Text(cancelLabel ?? tr('cancel')),
    );
    final confirm = FilledButton(
      style: destructive
          ? FilledButton.styleFrom(
              backgroundColor: pk.zinnoberFlaeche,
              foregroundColor: Colors.white,
            )
          : null,
      onPressed: onConfirm ?? () => Navigator.pop(context, true),
      child: Text(confirmLabel, textAlign: TextAlign.center),
    );
    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (body != null) Text(body!),
            if (summary != null) ...[
              if (body != null) const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: pk.eicheHell,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: pk.fuge),
                ),
                child: Text(
                  summary!,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: pkTabular,
                  ),
                ),
              ),
            ],
            if (extra != null) ...[const SizedBox(height: 8), extra!],
          ],
        ),
      ),
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 4,
      actions: [cancel, confirm],
    );
  }
}
