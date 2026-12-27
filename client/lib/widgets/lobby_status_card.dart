import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../screens/options_screen.dart';
import '../services/push_service.dart';
import '../theme/pk_theme.dart';

/// What the status card of an online match says (design review
/// 2026-12-04, M05).
enum LobbyStatusKind {
  /// This seat moves: brass border.
  yourTurn,

  /// Someone else moves, or the waiting room fills.
  waiting,

  /// A war is fought: header strip on the dark vermilion ground.
  war,

  /// The last server call failed: dark vermilion surface with a retry.
  error,

  /// The match is over.
  ended,
}

/// The card on top of the match overview: who moves, how long is left,
/// what comes next and whether a push will come. The ONE action button of
/// the screen stays pinned below the list; this card only offers a retry
/// in its error state.
class LobbyStatusCard extends StatelessWidget {
  const LobbyStatusCard({
    super.key,
    required this.kind,
    required this.title,
    this.lines = const [],
    this.header,
    this.icon,
    this.onRetry,
    this.showNotifications = false,
  });

  final LobbyStatusKind kind;
  final String title;

  /// Short facts under the title ("Brandenburg · noch 17 h 41 min",
  /// "Danach bist du dran.").
  final List<String> lines;

  /// War header ("Krieg mit Brandenburg · Runde 4/20").
  final String? header;
  final IconData? icon;

  /// Error state only.
  final Future<void> Function()? onRetry;

  /// Shows the global notification state with "Ändern" (to the options).
  final bool showNotifications;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final error = kind == LobbyStatusKind.error;
    final surface = error ? pk.zinnoberGrund : pk.eicheHell;
    final border = switch (kind) {
      LobbyStatusKind.yourTurn => BorderSide(color: pk.messing, width: 2),
      LobbyStatusKind.error || LobbyStatusKind.war => BorderSide(
        color: pk.zinnober.withValues(alpha: 0.4),
      ),
      _ => BorderSide(color: pk.fuge),
    };
    final accent = switch (kind) {
      LobbyStatusKind.yourTurn => pk.messing,
      LobbyStatusKind.error => pk.zinnober,
      _ => pk.leinenMatt,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Container(
              color: pk.zinnoberGrund,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, size: 18, color: pk.zinnober),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      header!,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: pk.leinen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (icon != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(icon, color: accent),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: kind == LobbyStatusKind.yourTurn
                              ? pk.messing
                              : pk.leinen,
                        ),
                      ),
                    ),
                  ],
                ),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      line,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: error ? pk.leinen : pk.leinenMatt,
                      ),
                    ),
                  ),
                if (error && onRetry != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: OutlinedButton.icon(
                      onPressed: () => onRetry!(),
                      icon: const Icon(Icons.refresh),
                      label: Text(tr('online.retry')),
                    ),
                  ),
                if (showNotifications) ...[
                  const SizedBox(height: 8),
                  const LobbyNotificationLine(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether "your turn" pushes reach this device, with "Ändern" leading to
/// the options — the setting is global, not per match.
class LobbyNotificationLine extends StatelessWidget {
  const LobbyNotificationLine({super.key});

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final push = PushService.instance != null;
    return Row(
      children: [
        Icon(
          push ? Icons.notifications_active_outlined : Icons.notifications_off,
          size: 18,
          color: pk.leinenSchwach,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            push ? tr('uxl.notifyOn') : tr('uxl.notifyOff'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: pk.leinenMatt),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const OptionsScreen())),
          child: Text(tr('uxl.change')),
        ),
      ],
    );
  }
}
