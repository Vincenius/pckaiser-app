import 'package:game_core/game_core.dart';

import '../l10n/labels.dart';
import '../l10n/strings.dart';

/// One short line on what a successful action did ([what]) plus the
/// treasury change it caused ([delta], e.g. "−300 T"), for the snackbar
/// after the action and the "Rückgängig: …" note after undoing it.
class ActionFeedback {
  const ActionFeedback(this.what, [this.delta]);

  final String what;
  final String? delta;

  String get message => delta == null ? what : '$what · $delta';
}

/// Feedback for [action], or null when the result already shows on screen
/// or in a dialog of its own (spying, marriage, war, tile claims …) —
/// only the listed cases get a snackbar, so nothing is reported twice.
ActionFeedback? describeAction(
  PlayerAction action,
  ActionResult result,
  int treasuryBefore,
) {
  final slot = action.slot;
  final after = slot >= 1 && slot <= result.state.realms.length
      ? result.state.realm(slot).treasury
      : treasuryBefore;
  final change = after - treasuryBefore;
  final delta = change == 0
      ? null
      : change > 0
      ? '+$change T'
      : '−${-change} T';
  final own = [
    for (final e in result.events)
      if (e.slot == slot) e,
  ];
  GameEvent? first(String type) {
    for (final e in own) {
      if (e.type == type) return e;
    }
    return null;
  }

  final town = first('townFounded');
  if (town != null) {
    return ActionFeedback(
      tr('game.fbTownFounded', {
        'building': buildingName(Building.dorf),
        'name': town.payload['name'],
      }),
      delta,
    );
  }
  final built = own.where((e) => e.type == 'buildingBuilt').toList();
  if (built.isNotEmpty) {
    final building = buildingName(built.first.payload['building'] as int);
    return ActionFeedback(
      built.length == 1
          ? tr('game.fbBuilt', {'building': building})
          : tr('game.fbBuiltMany', {'n': built.length, 'building': building}),
      delta,
    );
  }
  final sold = first('goodsSold');
  if (sold != null) {
    return ActionFeedback(
      tr(
        sold.payload['good'] == MarketGood.grain.name
            ? 'game.fbGrainSold'
            : 'game.fbCattleSold',
        {'n': sold.payload['amount']},
      ),
      delta,
    );
  }
  if (first('troopsRecruited') != null && action is RecruitTroops) {
    return ActionFeedback(
      tr('game.fbRecruited', {'name': action.name}),
      delta,
    );
  }
  if (first('soeldnerHired') != null && action is HireSoeldner) {
    return ActionFeedback(tr('game.fbSoeldnerHired'), delta);
  }
  final sent = first('moneySent');
  if (sent != null) {
    // The amount is the whole message — no separate treasury delta.
    return ActionFeedback(
      tr('game.fbMoneySent', {
        'amount': sent.payload['amount'],
        'realm': realmName(sent.payload['targetSlot'] as int),
      }),
    );
  }
  final ships = first('shipsSent');
  if (ships != null) {
    return ActionFeedback(
      tr('game.fbShipsSent', {'amount': ships.payload['invested']}),
    );
  }
  if (first('tributeCollected') != null) {
    return ActionFeedback(tr('game.fbTributeCollected'), delta);
  }
  if (first('favouritesSet') != null) {
    return ActionFeedback(tr('game.fbFavourites'));
  }
  if (first('capitalRelocated') != null) {
    return ActionFeedback(tr('game.fbCapitalRelocated'), delta);
  }
  // Actions without an event of their own.
  return switch (action) {
    SetTaxRate() => ActionFeedback(
      tr('game.fbTaxRate', {'rate': action.rate}),
    ),
    ReinforceTroop() => ActionFeedback(tr('game.fbReinforced'), delta),
    _ => null,
  };
}
