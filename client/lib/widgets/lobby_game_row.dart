import 'package:flutter/material.dart';

import '../l10n/strings.dart' show formatTimestamp, tr;
import '../theme/pk_theme.dart';
import 'confirm_dialog.dart';
import 'decisions.dart' show formatWarStartTime;
import 'room_card.dart' show roomStartLine, roomTitle;

/// One entry of a row's ⋮ menu. [destructive] entries read in vermilion
/// and are expected to confirm with `confirmAction(destructive: true)`.
@immutable
class LobbyRowAction {
  const LobbyRowAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;
  final bool destructive;
}

/// The one row design for the player's games (design review 2026-12-04,
/// M08): online matches and local saves look the same. The whole row opens
/// the game; everything else (copy code, delete, leave) sits in the ⋮ menu,
/// never as an icon right next to the row's tap area.
class LobbyGameRow extends StatelessWidget {
  const LobbyGameRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.chip,
    this.actions = const [],
    this.highlight = false,
    this.locked = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// A short state mark under the subtitle, e.g. "Krieg · Runde 4/20".
  final String? chip;
  final VoidCallback onTap;
  final List<LobbyRowAction> actions;

  /// The player is expected here ("Du bist am Zug"): brass icon.
  final bool highlight;

  /// Cannot be opened by this build (save from a newer app version): lock
  /// icon, dimmed row; [onTap] explains instead of opening.
  final bool locked;

  /// Unread messages of an online match.
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final leading = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: pk.nachtholz,
        border: Border.all(color: highlight ? pk.messing : pk.fuge),
      ),
      child: Icon(
        locked ? Icons.lock_outline : icon,
        size: 22,
        color: highlight ? pk.messing : pk.leinenMatt,
      ),
    );
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(
        children: [
          Badge(
            isLabelVisible: badgeCount > 0,
            backgroundColor: pk.zinnober,
            textColor: pk.aufMessing,
            label: Text(badgeCount > 99 ? '99+' : '$badgeCount'),
            child: leading,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: highlight ? pk.messing : null,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                if (chip != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: LobbyChip(label: chip!, danger: true),
                  ),
              ],
            ),
          ),
          if (actions.isEmpty)
            const SizedBox(width: 8)
          else
            PopupMenuButton<int>(
              tooltip: tr('uxl.moreActions'),
              icon: const Icon(Icons.more_vert),
              onSelected: (i) => actions[i].onSelected(),
              itemBuilder: (context) => [
                for (final (i, a) in actions.indexed)
                  PopupMenuItem(
                    value: i,
                    child: Row(
                      children: [
                        Icon(
                          a.icon,
                          size: 20,
                          color: a.destructive ? pk.zinnober : null,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            a.label,
                            style: a.destructive
                                ? TextStyle(color: pk.zinnober)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: locked ? Opacity(opacity: 0.6, child: row) : row,
      ),
    );
  }
}

/// A small state mark (war, room type) — vermilion on its dark ground when
/// [danger], otherwise brass.
class LobbyChip extends StatelessWidget {
  const LobbyChip({super.key, required this.label, this.danger = false});

  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final color = danger ? pk.zinnober : pk.messing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: danger ? pk.zinnoberGrund : pk.nachtholz,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: color, fontSize: 13),
      ),
    );
  }
}

/// The status of one entry of `GET /players/:id/matches` as a row title:
/// who moves ("Du bist am Zug", "Anna ist am Zug"), or the waiting room.
String onlineMatchTitle(Map m) {
  final template = m['template'] as String?;
  switch (m['status']) {
    case 'waiting':
      // A template key only a NEWER server knows has no local name — fall
      // back like RoomCard instead of showing "null".
      return template != null
          ? '${roomTitle(template) ?? tr('online.openGame')} · '
                '${tr('online.seatsOf', {'n': m['joined'], 'max': m['seats']})}'
          : tr('online.waitingJoined', {'n': m['joined']});
    case 'active':
      if (m['your_turn'] == true) return tr('uxl.yourTurn');
      final awaited = m['awaited_name'] as String?;
      if (awaited != null) return tr('uxl.isPlaying', {'name': awaited});
      // Nobody awaited: with a running war preparation that is the duel
      // waiting for its (agreed) start, not "other players".
      final scheduled = m['war_scheduled_at'] as String?;
      if (scheduled != null) {
        return '${tr('onlineWarScheduledPrefix')}'
            '${formatWarStartTime(DateTime.parse(scheduled).millisecondsSinceEpoch)}';
      }
      if (m['war_preparing'] == true) return tr('onlineWarPending');
      return tr('onlineInProgress');
    default:
      return tr('online.finished');
  }
}

/// Room code plus deadline (or the room's start rule) as a row subtitle;
/// [online] prefixes "Online" where local and online games share a list.
String onlineMatchSubtitle(Map m, {bool online = false}) {
  final waitingRoom = m['status'] == 'waiting' && m['template'] != null;
  final deadline = m['turn_deadline'] as String?;
  return [
    if (online) tr('uxl.kindOnline'),
    tr('onlineRoom', {'id': m['id']}),
    if (waitingRoom)
      roomStartLine(
        joined: m['joined'] as int? ?? 0,
        seats: m['seats'] as int? ?? 0,
        autoStartAt: m['auto_start_at'] as String?,
      )
    else if (deadline != null)
      '${m['war_preparing'] == true ? tr('online.warStartLabel') : tr('online.deadlineLabel')} '
          '${formatTimestamp(deadline)}',
  ].join(' · ');
}

/// "Krieg" (with the round while it is fought) for a match with a war;
/// null without one.
String? warChipLabel(Map? war) {
  if (war == null) return null;
  if (war['phase'] == 'rounds') {
    return tr('uxl.warChipRound', {'round': (war['round'] as int? ?? 0) + 1});
  }
  return tr('uxl.warChip');
}

/// Icon of an online match row.
IconData onlineMatchIcon(Map m) => switch (m['status']) {
  'waiting' => Icons.hourglass_top,
  'active' when m['your_turn'] == true => Icons.play_arrow,
  'active' when m['war'] != null => Icons.shield_outlined,
  'active' => Icons.schedule,
  _ => Icons.emoji_events_outlined,
};

/// Confirms leaving (or, for the creator of a waiting match, deleting) an
/// online match — a destructive dialog: a running seat falls to the AI and
/// cannot come back.
Future<bool> confirmLeaveMatch(
  BuildContext context, {
  required String status,
  required bool isCreator,
  bool eliminated = false,
}) {
  final deletes = status == 'waiting' && isCreator;
  return confirmAction(
    context,
    title: deletes ? tr('online.deleteGame') : tr('online.leaveGame'),
    body: switch (status) {
      'waiting' when deletes => tr('online.deleteWaitingBody'),
      'waiting' => tr('online.leaveWaitingBody'),
      // Nothing left for the computer to take over.
      'active' when eliminated => tr('online.leaveEliminatedBody'),
      'active' => tr('online.leaveActiveBody'),
      _ => tr('online.removeFinishedBody'),
    },
    confirmLabel: deletes ? tr('uxl.deleteFinal') : tr('uxl.leaveFinal'),
    destructive: true,
  );
}

/// The "Weiterspielen" card on top of the main menu: the most urgent game
/// and the one filled button of the screen.
class LobbyContinueCard extends StatelessWidget {
  const LobbyContinueCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: pk.eicheHell,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: pk.messing, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('uxl.continue'),
              style: theme.textTheme.labelMedium?.copyWith(
                color: pk.leinenSchwach,
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: theme.textTheme.titleMedium),
            Text(subtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(actionLabel, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main-menu logo: a pixel sword on an oak circle with a brass ring.
class LobbyLogo extends StatelessWidget {
  const LobbyLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pk.eicheHell,
          border: Border.all(color: pk.messing, width: 2),
        ),
        child: CustomPaint(
          painter: _SwordPainter(
            blade: pk.leinenMatt,
            edge: pk.leinen,
            hilt: pk.zinnober,
          ),
        ),
      ),
    );
  }
}

class _SwordPainter extends CustomPainter {
  _SwordPainter({required this.blade, required this.edge, required this.hilt});

  final Color blade;
  final Color edge;
  final Color hilt;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      // Tip to the upper left, like the launcher icon.
      ..rotate(-0.785398);
    Rect r(double l, double t, double w, double h) =>
        Rect.fromLTWH(l * u, t * u, w * u, h * u);
    canvas
      ..drawRect(r(-7, -38, 14, 50), Paint()..color = edge)
      ..drawRect(r(-5, -36, 10, 46), Paint()..color = blade);
    final hiltPaint = Paint()..color = hilt;
    canvas
      ..drawRect(r(-14, 12, 28, 7), hiltPaint)
      ..drawRect(r(-4, 19, 8, 12), hiltPaint)
      ..drawRect(r(-6, 31, 12, 6), hiltPaint)
      ..restore();
  }

  @override
  bool shouldRepaint(_SwordPainter old) =>
      old.blade != blade || old.edge != edge || old.hilt != hilt;
}
