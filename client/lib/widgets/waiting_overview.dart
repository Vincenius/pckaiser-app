import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'lobby_values.dart';
import 'event_feed.dart' show EventRow, importantEvents, showEventFeed;
import 'realm_shield.dart';
import 'turn_report.dart' show lowPopularityLimit;

/// Key figures of the player's own realms, for the online waiting view.
class MyRealmsCard extends StatelessWidget {
  const MyRealmsCard({super.key, required this.state, required this.slots});

  final gc.GameState state;

  /// Every realm this player controls.
  final List<int> slots;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, slot) in slots.indexed) ...[
              if (i > 0) const Divider(height: 24),
              ..._realm(context, state.realm(slot)),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _realm(BuildContext context, gc.Realm realm) {
    final theme = Theme.of(context);
    final low = realm.popularity < lowPopularityLimit;
    return [
      Row(
        children: [
          RealmShield.of(realm.slot, state: state, width: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('menus.myRealm', {'realm': realmName(realm.slot)}),
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      // A value grid like the in-game "Mein Reich" (design review
      // 2026-12-04, M05) instead of running text.
      LobbyValueGrid(
        values: [
          LobbyValue(
            tr('game.talerAmount', {'n': realm.treasury}),
            tr('treasury'),
          ),
          LobbyValue('${realm.popularity}', tr('popularity'), warn: low),
          LobbyValue(
            '${realm.grainHarvest + realm.livestockHarvest}',
            tr('food'),
          ),
          LobbyValue('${realm.population}', tr('population')),
          LobbyValue('${realm.armySize}', tr('uxl.army')),
        ],
      ),
      if (low && !state.isClassic)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            tr('game.uprisingRisk', {'limit': gc.uprisingPopularity}),
            style: TextStyle(color: context.pk.zinnober),
          ),
        ),
    ];
  }
}

/// The most important events since the player's last turn.
class RecentEventsCard extends StatelessWidget {
  const RecentEventsCard({
    super.key,
    required this.controller,
    required this.slots,
  });

  /// Read-only, keyed to the viewed seat.
  final GameController controller;
  final List<int> slots;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final events = importantEvents(state, slots.toSet(), limit: 5);
    final humans = {
      for (final d in state.dynasties)
        if (d.status == gc.DynastyStatus.human) d.index,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                tr('online.sinceLastTurn'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(tr('online.nothingNew')),
              ),
            for (final e in events)
              EventRow(
                event: e,
                mine: slots.toSet(),
                humanSlots: humans,
                sideBar: false,
                state: controller.visibleState,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextButton(
                onPressed: () => showEventFeed(context, controller),
                child: Text(tr('online.allEvents')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
