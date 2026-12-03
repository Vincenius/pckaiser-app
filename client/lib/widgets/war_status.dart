import 'package:flutter/material.dart';

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import 'decisions.dart' show formatWarStartTime;

/// One line on the running war, for players who only watch it. [war] is the
/// raw `activeWar` JSON, or the shortened copy in the server's match list.
/// Null without a war, or when an older server sends no war data.
String? warStatusLine(Map? war, {String? awaitedName}) {
  final attacker = war?['attackerSlot'] as int?;
  final defender = war?['defenderSlot'] as int?;
  if (war == null || attacker == null || defender == null) return null;
  final sides = {'a': realmName(attacker), 'b': realmName(defender)};
  switch (war['phase']) {
    case 'preparation':
      if (awaitedName != null) {
        return tr('online.warDeclaredWaiting', {...sides, 'name': awaitedName});
      }
      final startMs = war['scheduledStartMs'] as int? ?? 0;
      return startMs > 0
          ? tr('online.warStartsAt', {
              ...sides,
              'time': formatWarStartTime(startMs),
            })
          : tr('online.warStartsAtDeadline', sides);
    case 'settlement':
      final winner = war['winnerSlot'] as int? ?? attacker;
      return tr('online.warSettlement', {
        'a': realmName(winner),
        'b': realmName(winner == attacker ? defender : attacker),
      });
    default:
      final round = {...sides, 'round': (war['round'] as int? ?? 0) + 1};
      return awaitedName == null
          ? tr('online.warRound', round)
          : tr('online.warRoundAwaited', {...round, 'name': awaitedName});
  }
}

/// The public figures of a running war. Army strength stays hidden.
class WarStatusCard extends StatelessWidget {
  const WarStatusCard({
    super.key,
    required this.war,
    required this.playerOf,
    this.statusLine,
    this.startLine,
  });

  final Map war;

  /// What happens right now ([warStatusLine]).
  final String? statusLine;

  /// When a war in preparation begins.
  final String? startLine;

  /// Name of the player ruling a realm; null for a computer realm.
  final String? Function(int slot) playerOf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget side(String slotKey, String roleKey, String lossesKey) {
      final slot = war[slotKey] as int;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${realmName(slot)} (${playerOf(slot) ?? tr('online.warComputer')})',
              style: theme.textTheme.titleSmall,
            ),
            Text(
              '${tr(roleKey)} · '
              '${tr('online.warMenLost', {'n': war[lossesKey] as int? ?? 0})}',
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              war['phase'] == 'preparation'
                  ? tr('online.warCardPreparation')
                  : tr('online.warCardRounds', {
                      'round': (war['round'] as int? ?? 0) + 1,
                      'battles': war['battles'] as int? ?? 0,
                    }),
              style: theme.textTheme.titleMedium,
            ),
            for (final line in [?statusLine, ?startLine])
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line),
              ),
            side('attackerSlot', 'online.warAttacker', 'attackerMenLost'),
            side('defenderSlot', 'online.warDefender', 'defenderMenLost'),
          ],
        ),
      ),
    );
  }
}
