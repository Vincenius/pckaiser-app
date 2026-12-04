import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../game/realm_palette.dart';
import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import 'event_feed.dart' show EventRow, importantEvents, showEventFeed;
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
              ..._realm(Theme.of(context), state.realm(slot)),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _realm(ThemeData theme, gc.Realm realm) {
    final low = realm.popularity < lowPopularityLimit;
    return [
      Row(
        children: [
          CircleAvatar(
            radius: 6,
            backgroundColor: RealmPalette.colorFor(realm.slot, state: state),
          ),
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
      Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          Text('${tr('treasury')}: ${realm.treasury} T'),
          Text('${tr('food')}: ${realm.grainHarvest + realm.livestockHarvest}'),
          Text('${tr('population')}: ${realm.population}'),
          Text(
            '${tr('popularity')}: ${realm.popularity}',
            style: low ? TextStyle(color: theme.colorScheme.error) : null,
          ),
          Text(tr('menus.armyStat', {'n': realm.armySize})),
        ],
      ),
      if (low && !state.isClassic)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            tr('game.uprisingRisk', {'limit': gc.uprisingPopularity}),
            style: TextStyle(color: theme.colorScheme.error),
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
