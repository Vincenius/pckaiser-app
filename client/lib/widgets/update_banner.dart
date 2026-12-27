import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// Play Store listing for the Android build. Opened from [UpdateRequiredBanner]
/// so a seat blocked by a newer match build can update in one tap. The id
/// matches the Android `applicationId` (`client/android/app/build.gradle.kts`).
const String playStoreUrl =
    'https://play.google.com/store/apps/details?id=com.pckaiser.app';

/// Shown on the online match screen when this build is older than the one the
/// match runs on (the server's `update_required` flag): the seat cannot take
/// its turn until the app is updated.
///
/// On Android it offers a one-tap link to the Play Store listing. iOS has no
/// published build yet, so the link is hidden there — the message alone tells
/// the player to update.
class UpdateRequiredBanner extends StatelessWidget {
  const UpdateRequiredBanner({super.key, this.serverVersion});

  /// The app version the match runs on (shown in the message); `'?'` when an
  /// older server doesn't report it.
  final String? serverVersion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    // Error surface on wood (design review 2026-12-04): linen text,
    // vermilion icon, brass action — never brass on light red.
    return Card(
      color: pk.zinnoberGrund,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: pk.zinnober.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.system_update, color: pk.zinnober),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('setup.updateRequiredTitle'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: pk.leinen,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              tr('setup.updateRequiredBody', {'version': serverVersion ?? '?'}),
              style: theme.textTheme.bodyMedium?.copyWith(color: pk.leinen),
            ),
            // Android only for now — no iOS release to link to yet.
            if (defaultTargetPlatform == TargetPlatform.android)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  onPressed: openPlayStore,
                  icon: const Icon(Icons.shop),
                  label: Text(tr('setup.updatePlayStore')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens the Play Store listing (Android).
Future<void> openPlayStore() =>
    launchUrl(Uri.parse(playStoreUrl), mode: LaunchMode.externalApplication);

/// A save (or match) from a newer app version was tapped: explain that
/// this build cannot open it and, on Android, offer the store update.
Future<void> showUpdateHintDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    icon: Icon(Icons.system_update, color: context.pk.messing),
    title: Text(tr('setup.updateRequiredTitle')),
    content: Text(tr('saveNeedsUpdate')),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('uxl.close')),
      ),
      if (defaultTargetPlatform == TargetPlatform.android)
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            openPlayStore();
          },
          child: Text(tr('setup.updatePlayStore')),
        ),
    ],
  ),
);
