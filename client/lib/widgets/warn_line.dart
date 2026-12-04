import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import '../wiki_link.dart';

/// One warning for the warn line above the dock (design 2026-12-04).
typedef Warning = ({IconData icon, String text, WikiTopic wiki});

/// The most urgent warning for [slot] in [state], or null. Only one shows
/// at a time, in this order: the realm would be lost to an uprising at the
/// end of this turn (modern), the fields cannot feed the people, the
/// treasury is in debt. Numbers instead of sentences; the rules behind
/// them are in the wiki.
Warning? warningFor(gc.GameState state, int slot) {
  final realm = state.realm(slot);
  if (realm.isVacant) return null;
  if (!state.isClassic && realm.popularity < gc.uprisingPopularity) {
    return (
      icon: Icons.local_fire_department_outlined,
      wiki: WikiTopics.popularity,
      text: tr('game.warnUprising', {
        'pop': realm.popularity,
        'limit': gc.uprisingPopularity,
      }),
    );
  }
  final missing = gc.missingFields(state, realm);
  if (missing != 0) {
    return (
      icon: Icons.agriculture_outlined,
      wiki: WikiTopics.famine,
      text: missing == null
          ? tr('game.warnHungerArmy')
          : tr('game.warnHunger', {'n': missing}),
    );
  }
  if (realm.treasury < 0) {
    return (
      icon: Icons.money_off_outlined,
      wiki: WikiTopics.economy,
      text: tr('game.warnDebt', {'t': realm.treasury}),
    );
  }
  return null;
}

/// The warn line: symbol + short text on dark wood with a red rim.
class WarnLine extends StatelessWidget {
  const WarnLine({super.key, required this.warning});

  final Warning warning;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Semantics(
        liveRegion: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            color: pk.eicheHell.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: pk.zinnoberFlaeche),
          ),
          child: Row(
            children: [
              Icon(warning.icon, color: pk.zinnober),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  warning.text,
                  style: TextStyle(fontSize: 15, color: pk.leinen),
                ),
              ),
              WikiButton.topic(warning.wiki),
            ],
          ),
        ),
      ),
    );
  }
}
