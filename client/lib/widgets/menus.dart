import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../l10n/tile_labels.dart' show tileLocation;
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'campaign_sheet.dart';
import 'confirm_dialog.dart';
import 'decisions.dart' show seatCandidates;
import 'electors_sheet.dart';
import 'event_feed.dart';
import 'family_tree.dart' show showFamilyTree;
import 'menu_sheet.dart';
import 'realm_picker.dart';
import 'realm_shield.dart';
import 'toast_stack.dart';

void _toast(BuildContext context, String message) =>
    showGameToast(context, message);

Future<void> _tryAction(
  BuildContext context,
  GameController controller,
  gc.PlayerAction action, {
  bool undoable = false,
}) async {
  try {
    undoable
        ? await controller.applyUndoable(action)
        : await controller.applyIrreversible(action);
  } on gc.ActionException catch (e) {
    if (context.mounted) _toast(context, e.message);
  }
}

/// Merge gate, mirrored from the engine: no merging while either realm
/// fights the active war.
bool _mergeAtWar(gc.GameState state, int slot, int source) {
  final war = state.activeWar;
  return war != null && (war.isParticipant(slot) || war.isParticipant(source));
}

/// "Es fehlen 1485 T" — the reason a priced row is locked.
String _missing(int cost, int treasury) =>
    tr('uxm.missing', {'amount': cost - treasury});

/// One realm for [showRealmPicker]: arms, name, the ruler and — for a
/// realm a person plays — "Spieler: Bernd", so a gift reaches the person
/// the player means.
RealmChoice _realmChoice(
  GameController controller,
  int slot, {
  String? lockedReason,
}) {
  final state = controller.visibleState;
  final ruler = state.person(state.realm(slot).rulerId)?.name;
  final human = state.dynasty(slot).status == gc.DynastyStatus.human;
  final player = controller.playerNameOf(slot);
  final parts = [
    ?ruler,
    if (human)
      player == null
          ? tr('menus.humanPlayer')
          : tr('uxm.playerName', {'name': player}),
  ];
  return RealmChoice(
    slot,
    subtitle: parts.isEmpty ? null : parts.join(' · '),
    lockedReason: lockedReason,
  );
}

// --- Commerce ---------------------------------------------------------

/// The Handel sheet — opened directly from the bottom action bar. Groups:
/// Markt (sell, ships), Einnahmen (taxes), Andere Reiche (gifts); the final
/// "Reich oder Land abgeben" actions sit last, after a divider.
void showCommerceMenu(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  final state = controller.visibleState;
  final mergeable = gc.mergeableSlots(controller.state, slot);
  final transferable = gc.transferableSlots(controller.state, slot).isNotEmpty;
  final atWar = state.activeWar?.isParticipant(slot) ?? false;
  final harbors = realm.tileCount[gc.Building.hafen];
  final shipCap = gc.shipInvestmentCap(realm);

  String? sellBlocked(bool sold, int stock) => sold
      ? tr('uxm.soldThisTurn')
      : stock <= 0
      ? tr('uxm.noSurplus')
      : null;
  final investBlocked = realm.investedThisTurn
      ? tr('uxm.investedThisTurn')
      : harbors <= 0
      ? tr('uxm.needHarbor')
      : realm.treasury <= 0
      ? tr('uxm.emptyTreasury')
      : null;

  // Follow-up sheets use the stable screen [context] — the sheet's own
  // context dies with the pop (see showMilitaryMenu).
  showMenuSheet<void>(
    context,
    builder: (sheetContext) {
      void next(void Function() open) {
        Navigator.pop(sheetContext);
        open();
      }

      Widget sellRow(gc.MarketGood good) {
        final grain = good == gc.MarketGood.grain;
        final stock = grain ? realm.grainHarvest : realm.livestockHarvest;
        final price = grain ? state.grainPrice : state.cattlePrice;
        final blocked = sellBlocked(
          grain ? realm.soldGrainThisTurn : realm.soldCattleThisTurn,
          stock,
        );
        // The market price is what the player weighs here: brass and bold
        // next to the plain surplus.
        final pk = sheetContext.pk;
        final subStyle = Theme.of(
          sheetContext,
        ).textTheme.bodyMedium?.copyWith(fontSize: 14, color: pk.leinenMatt);
        return MenuRow(
          icon: grain ? Icons.grass : Icons.pets,
          title: grain ? tr('sellGrain') : tr('sellCattle'),
          subtitleWidget: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: tr('uxm.surplus', {'surplus': stock})),
                const TextSpan(text: ' · '),
                TextSpan(
                  text: tr('uxm.unitPrice', {'price': formatDecimal(price)}),
                  style: TextStyle(
                    color: pk.messing,
                    fontWeight: FontWeight.w700,
                    fontFeatures: pkTabular,
                  ),
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: subStyle,
          ),
          value: blocked == null
              ? tr('uxm.upTo', {'amount': (stock * price).round()})
              : null,
          disabledReason: blocked,
          onTap: () =>
              next(() => _sellSheet(context, controller, good, stock, price)),
        );
      }

      return MenuSheet(
        title: tr('commerce'),
        value: tr('uxm.taler', {'n': realm.treasury}),
        children: [
          MenuGroupHeader(tr('uxm.groupMarket')),
          sellRow(gc.MarketGood.grain),
          sellRow(gc.MarketGood.cattle),
          MenuRow(
            icon: Icons.sailing,
            title: tr('investShips'),
            subtitle: tr('uxm.investSubtitle', {'n': harbors}),
            value: investBlocked == null
                ? tr('uxm.maxAmount', {'amount': shipCap})
                : null,
            disabledReason: investBlocked,
            onTap: () => next(() => _investSheet(context, controller)),
          ),
          if (!state.isClassic) ...[
            MenuGroupHeader(tr('uxm.groupIncome')),
            MenuRow(
              icon: Icons.account_balance_outlined,
              title: tr('taxes'),
              subtitle: taxPreview(state, realm, realm.taxRate),
              value: '${realm.taxRate}${tr('menus.percentSuffix')}',
              onTap: () => next(() => _taxSheet(context, controller)),
            ),
          ],
          MenuGroupHeader(tr('uxm.groupRealms')),
          MenuRow(
            icon: Icons.payments_outlined,
            title: tr('menus.sendMoney'),
            subtitle: tr('menus.sendMoneySubtitle'),
            disabledReason: realm.treasury > 0 ? null : tr('uxm.emptyTreasury'),
            onTap: () => next(() => _sendMoney(context, controller)),
          ),
          // Final: merging, handing over the realm, giving land away. Last
          // in the sheet, after a divider, in vermilion; each asks first.
          if (mergeable.isNotEmpty || transferable) ...[
            const MenuFinalDivider(),
            MenuGroupHeader(tr('menus.realmSection')),
            for (final source in mergeable)
              MenuRow(
                icon: Icons.merge_type,
                destructive: true,
                title: tr('menus.mergeWith', {'realm': realmName(source)}),
                subtitle: tr('uxm.final'),
                // No merging mid-war (engine gate, mirrored).
                disabledReason: _mergeAtWar(state, slot, source)
                    ? tr('menus.notMidWar')
                    : null,
                onTap: () =>
                    next(() => _mergeRealms(context, controller, source)),
              ),
            if (transferable)
              MenuRow(
                icon: Icons.grid_view,
                destructive: true,
                title: tr('menus.transferTiles'),
                subtitle: tr('menus.transferTilesSubtitle', {
                  'n': gc.tileGivesLeft(controller.state.realm(slot)),
                }),
                // No transferring mid-war (engine gate, mirrored); the
                // per-turn limit (engine `tileGivesLeft`).
                disabledReason: atWar
                    ? tr('menus.notMidWar')
                    : gc.tileGivesLeft(controller.state.realm(slot)) <= 0
                    ? gc.coreMessage('tileGiveLimit', {
                        'n': gc.tileGiveAllowance(controller.state.realm(slot)),
                      })
                    : null,
                onTap: () =>
                    next(() => _transferTilesSheet(context, controller)),
              ),
          ],
        ],
      );
    },
  );
}

/// "Geld schicken": recipient (arms, ruler, player), amount from 0, then
/// one confirmation naming amount and recipient.
Future<void> _sendMoney(BuildContext context, GameController controller) =>
    _targetThenAmount(
      context,
      controller,
      pickerTitle: tr('uxm.sendMoneyPick'),
      max: controller.currentRealm.treasury,
      titlePrefix: tr('menus.taler'),
      confirmLabel: (n) => tr('menus.confirmSendMoney', {'n': n}),
      cost: (n) => n,
      // From 0, so no share of the treasury goes out by accident.
      initial: 0,
      onSubmit: (target, amount) async {
        // Online a gift is final — name amount and recipient first.
        final sure = await confirmAction(
          context,
          title: tr('uxm.sendMoneyTitle', {'realm': realmName(target)}),
          body: controller.supportsUndo ? null : tr('menus.sendMoneyFinal'),
          summary: tr('uxm.sendMoneySummary', {
            'amount': amount,
            'recipient': _recipientName(controller, target),
          }),
          confirmLabel: tr('menus.confirmSendMoney', {'n': amount}),
        );
        if (!sure || !context.mounted) return;
        await _tryAction(
          context,
          controller,
          gc.SendMoney(
            slot: controller.currentSlot,
            targetSlot: target,
            amount: amount,
          ),
          undoable: true,
        );
      },
    );

/// "Reiche zusammenlegen": the current realm is vacated — final, so ask.
Future<void> _mergeRealms(
  BuildContext context,
  GameController controller,
  int source,
) async {
  final sure = await confirmAction(
    context,
    title: tr('uxm.mergeTitle', {'realm': realmName(source)}),
    body: tr('menus.mergeConfirmBody', {'realm': realmName(source)}),
    confirmLabel: tr('uxm.mergeConfirm'),
    destructive: true,
  );
  if (!sure || !context.mounted) return;
  await _tryAction(
    context,
    controller,
    gc.MergeRealms(slot: controller.currentSlot, sourceSlot: source),
  );
}

/// Slider sheet for the tax rate (§7.1 tuning): opens on the CURRENT rate
/// (the default is the current value), steps in [gc.taxRateStep], clamped
/// to [gc.taxRateMin]..[gc.taxRateMax] (never below 0). The caption above
/// the slider previews the chosen rate ([taxPreview]).
void _taxSheet(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  final state = controller.state;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: _AmountSlider(
        title: tr('taxes'),
        max: gc.taxRateMax,
        min: gc.taxRateMin,
        initial: realm.taxRate.toDouble(),
        divisions: (gc.taxRateMax - gc.taxRateMin) ~/ gc.taxRateStep,
        allowZero: true,
        unit: tr('menus.percentSuffix'),
        confirmLabel: (rate) => tr('menus.confirmTax', {'n': rate}),
        detail: (rate) => taxPreview(state, realm, rate),
        onSubmit: (rate) {
          Navigator.pop(sheetContext);
          _tryAction(
            context,
            controller,
            gc.SetTaxRate(slot: slot, rate: rate),
            undoable: true,
          );
        },
      ),
    ),
  );
}

/// Live caption of the tax slider: the yearly tax range at [rate] and its
/// yearly popularity effect, both from the engine's own formulas.
@visibleForTesting
String taxPreview(gc.GameState state, gc.Realm realm, int rate) {
  final range = gc.taxRange(realm.population, rate);
  final popularity = gc.taxRatePopularityDelta(state, realm, rate);
  final income = tr(
    realm.hungerYears > 0 ? 'menus.taxPreviewHungry' : 'menus.taxPreview',
    {'min': range.min, 'max': range.max},
  );
  // Low taxes would buy goodwill, but not during or right after a war.
  final withheld =
      rate < gc.taxRateDefault &&
      (gc.taxRateDefault - rate) >= gc.taxPopularityStep &&
      gc.taxGoodwillWithheld(state, realm);
  final signed = popularity > 0
      ? '+$popularity'
      : popularity < 0
      ? '−${-popularity}'
      : '±0';
  final mood = tr(withheld ? 'menus.taxPopularityWar' : 'menus.taxPopularity', {
    'n': signed,
  });
  return '$income\n$mood';
}

/// "Felder übertragen": pick a bordering foreign realm, then tap your own
/// tiles on the map to select them (multi-select). Each tile must touch
/// the recipient or a tile already selected (a chain), up to the per-turn
/// limit. The banner confirms the whole batch — no per-tile modal.
Future<void> _transferTilesSheet(
  BuildContext context,
  GameController controller,
) async {
  final state = controller.state;
  final slot = controller.currentSlot;
  final neighbors = state.map.realmNeighbors(slot);
  final target = await showRealmPicker(
    context,
    title: tr('menus.transferTiles'),
    state: controller.visibleState,
    choices: [
      for (final t in gc.transferableSlots(state, slot))
        _realmChoice(
          controller,
          t,
          lockedReason: _mergeAtWar(state, slot, t)
              ? tr('menus.notMidWar')
              : !neighbors.contains(t)
              ? tr('menus.transferNoBorder')
              : null,
        ),
    ],
  );
  if (target == null || !context.mounted) return;
  controller.startTransferSelection(target);
  controller.startTilePick(
    hint: tr('menus.transferTilePickHint'),
    onPick: (x, y) async {
      // Re-read the slot at pick time: a war handoff may have moved the
      // turn between opening the sheet and the tap.
      final currentSlot = controller.currentSlot;
      final stateNow = controller.state;
      final map = stateNow.map;
      if (map.ownerAt(x, y) != currentSlot) {
        _toast(context, tr('menus.transferTileOwnOnly'));
        return false;
      }
      // Mirror the engine gates so only transferable tiles enter the
      // selection (the batch confirm relies on it).
      final realmNow = stateNow.realm(currentSlot);
      if (x == realmNow.capitalX && y == realmNow.capitalY) {
        _toast(context, gc.coreMessage('cannotTransferCapital'));
        return false;
      }
      if (realmNow.troops.any((t) => t.x == x && t.y == y)) {
        _toast(context, gc.coreMessage('tileHasTroops'));
        return false;
      }
      if (realmNow.ships.any((s) => s.x == x && s.y == y)) {
        _toast(context, gc.coreMessage('tileHasShips'));
        return false;
      }
      final index = map.index(x, y);
      final selection = controller.transferSelection;
      if (!selection.contains(index)) {
        // Engine gates, mirrored for a NEW tile: it borders the recipient
        // or a selected tile (the confirm hands the chain over in order),
        // and the per-turn limit has room.
        if (!map.bordersSlot(x, y, target) &&
            !map
                .neighborsOf(x, y)
                .any((n) => selection.contains(map.index(n.$1, n.$2)))) {
          _toast(context, gc.coreMessage('tileNotBorderingTarget'));
          return false;
        }
        if (selection.length >= gc.tileGivesLeft(realmNow)) {
          _toast(
            context,
            gc.coreMessage('tileGiveLimit', {
              'n': gc.tileGiveAllowance(realmNow),
            }),
          );
          return false;
        }
      }
      // Tap toggles the tile in/out of the batch; the pick stays armed
      // until the banner's confirm/cancel.
      controller.toggleTransferTile(index);
      return false;
    },
  );
}

/// Recipient for handing a single troop unit to another realm.
Future<void> _transferTroopSheet(
  BuildContext context,
  GameController controller,
  int unitIndex,
) async {
  final state = controller.state;
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  final troop = unitIndex < realm.troops.length
      ? realm.troops[unitIndex]
      : null;
  if (troop == null) return;
  final target = await showRealmPicker(
    context,
    title: tr('menus.transferTroop'),
    state: controller.visibleState,
    choices: [
      for (final r in state.realms)
        if (r.slot != slot && !r.isVacant)
          _realmChoice(
            controller,
            r.slot,
            // The engine's mid-war gate covers BOTH sides — a realm
            // fighting someone else takes no reinforcements either.
            lockedReason: _mergeAtWar(state, slot, r.slot)
                ? tr('menus.notMidWar')
                : null,
          ),
    ],
  );
  if (target == null || !context.mounted) return;
  final sure = await confirmAction(
    context,
    title: tr('uxm.transferTroopTitle'),
    body: [
      tr('menus.transferTroopConfirmBody', {
        'name': troop.name,
        'men': troop.men,
        'realm': realmName(target),
      }),
      if (troop.quarteredMen > 0)
        tr('menus.transferTroopQuarters', {'n': troop.quarteredMen}),
    ].join(' '),
    confirmLabel: tr('uxm.transferTroopConfirm'),
  );
  if (!sure || !context.mounted) return;
  await _tryAction(
    context,
    controller,
    gc.TransferTroop(slot: slot, unitIndex: unitIndex, targetSlot: target),
    undoable: true,
  );
}

void _sellSheet(
  BuildContext context,
  GameController controller,
  gc.MarketGood good,
  int stock,
  double price,
) {
  _amountSheet(
    context,
    title: good == gc.MarketGood.grain ? tr('sellGrain') : tr('sellCattle'),
    max: stock,
    treasury: controller.currentRealm.treasury,
    gain: (amount) => (amount * price).round(),
    confirmLabel: (n) => tr(
      good == gc.MarketGood.grain
          ? 'menus.confirmSellGrain'
          : 'menus.confirmSellCattle',
      {'n': n},
    ),
    onSubmit: (amount) => _tryAction(
      context,
      controller,
      gc.SellGood(slot: controller.currentSlot, good: good, amount: amount),
    ),
  );
}

void _investSheet(BuildContext context, GameController controller) {
  final realm = controller.currentRealm;
  final cap = gc.shipInvestmentCap(realm);
  _amountSheet(
    context,
    title: tr('investShips'),
    max: cap < realm.treasury ? cap : realm.treasury,
    treasury: realm.treasury,
    cost: (amount) => amount,
    confirmLabel: (n) => tr('menus.confirmInvest', {'n': n}),
    onSubmit: (amount) => _tryAction(
      context,
      controller,
      gc.InvestShips(slot: controller.currentSlot, amount: amount),
    ),
  );
}

// --- Military ---------------------------------------------------------

/// Regulars the quarters allow: no limit beyond the levy while mobilizing
/// (field camp), else the free quarters.
int _recruitRoom(gc.GameState state, gc.Realm realm, int levyLeft) =>
    gc.mayMobilize(state, realm.slot)
    ? math.max(1, levyLeft)
    : gc.freeQuarters(realm);

/// The Militär sheet — opened directly from the bottom action bar. Groups:
/// Truppen bilden (recruit, hire), Krieg, Truppenliste (the troops
/// themselves).
void showMilitaryMenu(BuildContext context, GameController controller) {
  final slot = controller.militarySlot;
  final realm = controller.militaryRealm;
  final state = controller.state;
  final camp = gc.mayMobilize(state, slot);
  final freeCapacity = gc.freeQuarters(realm);
  final levyLeft = gc.levyLeft(realm, ruleset: state.ruleset);
  // No recruiting/hiring while at war, except to mobilize before the first
  // round (engine gate, mirrored).
  final atWar = (state.activeWar?.isParticipant(slot) ?? false) && !camp;

  // The §11.1 war gates — the engine's own blocker, so the disabled
  // row shows exactly the reason a tap would fail with.
  final warBlocked = gc.warDeclarationBlocker(state, realm);

  final recruitBlocked = atWar
      ? tr('menus.notMidWar')
      : !camp && freeCapacity <= 0
      ? tr('uxm.noQuarters')
      : levyLeft <= 0
      ? tr('menus.levyExhausted')
      : realm.treasury < gc.recruitCostPerMan
      ? _missing(gc.recruitCostPerMan, realm.treasury)
      : null;
  final soeldnerBlocked = atWar
      ? tr('menus.notMidWar')
      : realm.treasury < gc.soeldnerCostPerMan
      ? _missing(gc.soeldnerCostPerMan, realm.treasury)
      : null;
  // The levy limit only matters once it is tighter than the quarters. While
  // mobilizing it is the only limit: recruits sleep in the field camp.
  final levyNote = !state.isClassic && (camp || levyLeft < freeCapacity);

  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('military'),
      value: tr('uxm.taler', {'n': realm.treasury}),
      children: [
        MenuGroupHeader(tr('uxm.groupRecruit')),
        MenuRow(
          icon: Icons.person_add_alt_1,
          title: tr('recruit'),
          subtitle: levyNote
              ? tr('uxm.recruitFromLevy', {
                  'cost': gc.recruitCostPerMan,
                  'levy': levyLeft,
                })
              : tr('uxm.recruitFrom', {'cost': gc.recruitCostPerMan}),
          trailing: MenuChip(
            camp
                ? tr('uxm.fieldCamp')
                : tr('uxm.freeQuarters', {'n': freeCapacity}),
          ),
          disabledReason: recruitBlocked,
          onTap: () {
            Navigator.pop(sheetContext);
            // Position first, then class and amount. Follow-up sheets use
            // the stable screen [context] — the sheet's own context dies
            // with the pop and must not leak into later steps.
            _stationSheet(
              context,
              controller,
              title: tr('recruit'),
              onPicked: (x, y) => _recruitSheet(context, controller, x, y),
            );
          },
        ),
        MenuRow(
          icon: Icons.paid_outlined,
          title: tr('hireSoeldner'),
          subtitle: tr('menus.soeldnerSubtitle', {
            'cost': gc.soeldnerCostPerMan,
          }),
          disabledReason: soeldnerBlocked,
          onTap: () {
            Navigator.pop(sheetContext);
            _stationSheet(
              context,
              controller,
              title: tr('hireSoeldner'),
              onPicked: (x, y) {
                _amountSheet(
                  context,
                  title: tr('hireSoeldner'),
                  max:
                      controller.militaryRealm.treasury ~/
                      gc.soeldnerCostPerMan,
                  treasury: controller.militaryRealm.treasury,
                  cost: gc.soeldnerCost,
                  confirmLabel: (n) => tr('menus.confirmSoeldner', {'n': n}),
                  onSubmit: (men) => _tryAction(
                    context,
                    controller,
                    gc.HireSoeldner(
                      slot: slot,
                      men: men,
                      name: defaultTroopName(
                        controller.militaryRealm,
                        tr('menus.soeldnerName'),
                      ),
                      x: x,
                      y: y,
                    ),
                    undoable: true,
                  ),
                );
              },
            );
          },
        ),
        MenuGroupHeader(tr('uxm.groupWar')),
        MenuRow(
          icon: Icons.gavel,
          title: tr('declareWar'),
          subtitle: tr('menus.warOncePerYear'),
          disabledReason: warBlocked,
          onTap: () {
            Navigator.pop(sheetContext);
            showCampaignSheet(context, controller);
          },
        ),
        // The troops themselves, not a door to them (design 2026-12-04).
        MenuGroupHeader(
          _armyText(
            realm,
            'menus.troopListTitle',
            'menus.troopListTitleSoeldner',
          ),
        ),
        if (realm.troops.isEmpty)
          MenuEmptyState(
            icon: Icons.groups_2_outlined,
            text: tr('uxm.noTroops'),
          )
        else
          ..._troopRows(context, sheetContext, controller),
      ],
    ),
  );
}

/// Position picker for a new unit ("ask for the place first"): the
/// capital directly, or any own map tile via "Feld auswählen" — the
/// sheet closes, the player taps the tile, then the unit is configured.
void _stationSheet(
  BuildContext context,
  GameController controller, {
  required String title,
  required void Function(int x, int y) onPicked,
}) {
  final realm = controller.militaryRealm;
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: title,
      subtitle: tr('menus.stationWhere'),
      children: [
        MenuRow(
          icon: Icons.flag,
          title: tr('menus.capital'),
          subtitle: tileLocation(
            controller.visibleState,
            realm.capitalX,
            realm.capitalY,
          ),
          onTap: () {
            Navigator.pop(sheetContext);
            onPicked(realm.capitalX, realm.capitalY);
          },
        ),
        MenuRow(
          icon: Icons.touch_app,
          title: tr('menus.pickTile'),
          subtitle: tr('menus.pickTileSubtitle'),
          onTap: () {
            Navigator.pop(sheetContext);
            controller.startTilePick(
              hint: tr('menus.pickTileHint'),
              onPick: (x, y) async {
                if (controller.state.map.ownerAt(x, y) !=
                    controller.militarySlot) {
                  _toast(context, tr('menus.stationOwnTerritory'));
                  return false;
                }
                onPicked(x, y);
                return true;
              },
            );
          },
        ),
      ],
    ),
  );
}

/// "Ausheben": title → troop class (with its price) → number of men →
/// name (prefilled, at the bottom).
void _recruitSheet(
  BuildContext context,
  GameController controller,
  int x,
  int y,
) {
  final slot = controller.militarySlot;
  final realm = controller.militaryRealm;
  var troopClass = gc.TroopClass.infanterie;
  String classDefault() => defaultTroopName(realm, troopClassName(troopClass));
  final nameController = TextEditingController(text: classDefault());
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setState) {
        final pk = sheetContext.pk;
        // 5 T per man plus the one-time class surcharge — the slider only
        // offers what the quarters, the treasury and this year's levy
        // limit can carry.
        final levyLeft = gc.levyLeft(realm, ruleset: controller.state.ruleset);
        final capacity = _recruitRoom(controller.state, realm, levyLeft);
        final maxMen = [
          capacity,
          levyLeft,
          (realm.treasury - gc.classSurcharge(troopClass)) ~/
              gc.recruitCostPerMan,
        ].reduce(math.min);
        final blocked = maxMen >= 1
            ? null
            : capacity < 1
            ? tr('uxm.noQuarters')
            : levyLeft < 1
            ? tr('menus.levyExhausted')
            : _missing(gc.recruitCost(1, troopClass), realm.treasury);

        // FittedBox: three two-line class labels overflow narrow phones in
        // a fixed SegmentedButton — scale the whole control down instead.
        final classPicker = FittedBox(
          fit: BoxFit.scaleDown,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (var cls = 0; cls <= 2; cls++)
                ButtonSegment(
                  value: cls,
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(troopClassName(cls)),
                        Text(
                          gc.classSurcharge(cls) == 0
                              ? tr('uxm.perMan', {'cost': gc.recruitCostPerMan})
                              : tr('uxm.perManPlus', {
                                  'cost': gc.recruitCostPerMan,
                                  'extra': gc.classSurcharge(cls),
                                }),
                          style: const TextStyle(
                            fontSize: 12,
                            fontFeatures: pkTabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            selected: {troopClass},
            onSelectionChanged: (s) => setState(() {
              // An untouched default follows the class.
              final keepName = nameController.text.trim() != classDefault();
              troopClass = s.first;
              if (!keepName) nameController.text = classDefault();
            }),
          ),
        );
        final nameField = TextField(
          controller: nameController,
          maxLength: gc.maxNameLength,
          decoration: InputDecoration(
            labelText: tr('menus.troopNameLabel'),
            counterText: '',
            isDense: true,
          ),
        );

        return Padding(
          // Keep the sheet above the on-screen keyboard.
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SafeArea(
            child: blocked != null
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr('recruit'),
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        classPicker,
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: pk.zinnober,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                blocked,
                                style: TextStyle(color: pk.zinnober),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : _AmountSlider(
                    key: ValueKey(troopClass),
                    title: tr('recruit'),
                    head: classPicker,
                    foot: nameField,
                    max: maxMen,
                    treasury: realm.treasury,
                    cost: (men) => gc.recruitCost(men, troopClass),
                    confirmLabel: (n) => tr('menus.confirmRecruit', {'n': n}),
                    detail: (men) => tr('uxm.newStrength', {
                      'strength': gc.previewTroopStrength(
                        men,
                        troopClass,
                        gc.TroopQuality.regular,
                      ),
                    }),
                    onSubmit: (men) {
                      Navigator.pop(sheetContext);
                      _tryAction(
                        context,
                        controller,
                        gc.RecruitTroops(
                          slot: slot,
                          men: men,
                          troopClass: troopClass,
                          name: nameController.text.trim().isEmpty
                              ? classDefault()
                              : nameController.text.trim(),
                          x: x,
                          y: y,
                        ),
                        // The quartering roll replays from the snapshot's
                        // rngSeed, so undo cannot be used to re-roll.
                        undoable: true,
                      );
                    },
                  ),
          ),
        );
      },
    ),
  );
}

/// Default unit name "{base} {n}" with the lowest n not yet used in
/// [realm] — so a fresh unit is told apart from the others in every list.
@visibleForTesting
String defaultTroopName(gc.Realm realm, String base) {
  final taken = {for (final t in realm.troops) t.name};
  var n = 1;
  while (taken.contains('$base $n')) {
    n++;
  }
  return '$base $n';
}

/// One row per troop of the military realm: name and men, class,
/// strength and where it stands; a tap opens the troop's actions.
List<Widget> _troopRows(
  BuildContext context,
  BuildContext sheetContext,
  GameController controller,
) {
  final realm = controller.militaryRealm;
  return [
    for (var i = 0; i < realm.troops.length; i++)
      MenuRow(
        icon: Icons.groups_2,
        title: tr('menus.troopTitle', {
          'name': realm.troops[i].name,
          'men': realm.troops[i].men,
        }),
        subtitle: tr('menus.troopSubtitle', {
          'cls': troopClassName(realm.troops[i].troopClass),
          'tag': !realm.troops[i].garrisonCounted
              ? tr('menus.soeldnerTag')
              : '',
          'strength': gc.troopStrength(realm.troops[i]).round(),
          'place': tileLocation(
            controller.visibleState,
            realm.troops[i].x,
            realm.troops[i].y,
          ),
        }),
        onTap: () {
          Navigator.pop(sheetContext);
          showTroopActions(context, controller, i);
        },
      ),
  ];
}

/// Per-unit info & edit sheet (§10.2): verlegen, verstärken, vereinigen,
/// auflösen. Public — the tile sheet opens it when tapping a stationed army.
/// The head (name, men, strength, place) stays pinned while the rows
/// scroll; "Truppe auflösen" sits last, after a divider, in vermilion.
void showTroopActions(
  BuildContext context,
  GameController controller,
  int index,
) {
  // The screen's context — onPick of the move tile fires long after the
  // sheet (and its builder context) is gone.
  final screenContext = context;
  final slot = controller.militarySlot;
  showMenuSheet<void>(
    context,
    // Rebuilt on every controller change: drilling keeps the sheet open
    // (the player drills repeatedly), so cost/quality lines must refresh
    // in place.
    builder: (sheetContext) => ListenableBuilder(
      listenable: controller,
      builder: (sheetContext, _) {
        final realm = controller.militaryRealm;
        if (index >= realm.troops.length) {
          // The unit is gone (e.g. undone recruit) — nothing to show.
          return const SafeArea(child: SizedBox(height: 80));
        }
        final troop = realm.troops[index];
        // Mercenaries are identified by NOT counting against the garrison —
        // never by quality == 3, which a drilled regular also reaches and
        // would then be wrongly treated as a Söldner (drill/retrain hidden).
        final soeldner = !troop.garrisonCounted;
        final costPerMan = soeldner
            ? gc.soeldnerCostPerMan
            : gc.recruitCostPerMan;
        final affordable = realm.treasury ~/ costPerMan;
        // Regulars are capped by quarters AND this year's levy limit;
        // Söldner (hired abroad) by the treasury alone.
        final levyLeft = gc.levyLeft(realm, ruleset: controller.state.ruleset);
        final capacity = _recruitRoom(controller.state, realm, levyLeft);
        final maxReinforce = soeldner
            ? affordable
            : [capacity, affordable, levyLeft].reduce(math.min);
        // Merging/disbanding is forbidden while at war (the war state is
        // keyed to the troop list) — mirror the engine gate so the options
        // grey out (the gate covers reinforcing as well).
        final atWar = controller.state.activeWar?.isParticipant(slot) ?? false;
        final armingBlocked = atWar && !gc.mayMobilize(controller.state, slot);
        final mergeTargets = [
          for (var i = 0; i < realm.troops.length; i++)
            if (i != index && gc.canMergeTroops(realm.troops[i], troop)) i,
        ];
        final notMidWar = tr('menus.notMidWar');
        final reinforceBlocked = armingBlocked
            ? notMidWar
            : maxReinforce > 0
            ? null
            : affordable < 1
            ? _missing(costPerMan, realm.treasury)
            : capacity < 1
            ? tr('uxm.noQuarters')
            : tr('menus.levyExhausted');
        final drillCost = gc.drillCost(
          troop,
          ruleset: controller.state.ruleset,
        );
        // Disabled (greyed out), never hidden — a vanishing row shifts the
        // others up and causes accidental taps.
        final drillBlocked = soeldner
            ? tr('menus.soeldnerNoDrill')
            : armingBlocked
            ? notMidWar
            : troop.quality >= gc.Troop.drillCap
            ? tr('menus.fullyDrilled', {'quality': troop.quality})
            : realm.treasury < drillCost
            ? _missing(drillCost, realm.treasury)
            : null;

        return MenuSheet(
          title: troop.name,
          subtitle: tr('uxm.troopHead', {
            'men': troop.men,
            'cls': troopClassName(troop.troopClass),
            'tag': soeldner ? tr('menus.soeldnerTag') : '',
            'strength': gc.troopStrength(troop).round(),
            'place': tileLocation(controller.visibleState, troop.x, troop.y),
          }),
          head: Divider(height: 12, color: sheetContext.pk.fuge),
          children: [
            // Per-unit stance for an UNATTENDED war round (online war clock
            // run out, or the player left): the engine autopilots the side
            // by each unit's stance. Offline the player moves every unit by
            // hand, so the stance is never consulted — only shown online.
            if (controller.isOnline) ...[
              MenuGroupHeader(tr('menus.autoWarStance')),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: gc.TroopStance.holdPosition,
                      icon: const Icon(Icons.shield_outlined, size: 16),
                      label: Text(tr('menus.stanceHold')),
                    ),
                    ButtonSegment(
                      value: gc.TroopStance.attack,
                      icon: const Icon(Icons.gps_fixed, size: 16),
                      label: Text(tr('menus.stanceAttack')),
                    ),
                  ],
                  selected: {troop.stance},
                  onSelectionChanged: (selection) async {
                    try {
                      await controller.applyUndoable(
                        gc.SetTroopStance(
                          slot: slot,
                          unitIndex: index,
                          stance: selection.first,
                          // The picked march target survives a re-set to
                          // attack; "hold" drops it.
                          targetX: selection.first == gc.TroopStance.attack
                              ? troop.stanceTargetX
                              : null,
                          targetY: selection.first == gc.TroopStance.attack
                              ? troop.stanceTargetY
                              : null,
                        ),
                      );
                    } on gc.ActionException catch (e) {
                      if (screenContext.mounted) {
                        _toast(screenContext, e.message);
                      }
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  troop.stance == gc.TroopStance.holdPosition
                      ? tr('menus.stanceHoldDesc')
                      : tr('menus.stanceAttackDesc'),
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ),
              // The attack stance's march target — the enemy royal seat
              // by default, any land tile the player picks otherwise
              // (2026-09-01, user request).
              if (troop.stance == gc.TroopStance.attack)
                MenuRow(
                  icon: Icons.my_location,
                  title:
                      tr('war.stanceTargetLabel') +
                      (troop.stanceTargetX != null &&
                              troop.stanceTargetY != null
                          ? tr('war.stanceTargetTile', {
                              'place': tileLocation(
                                controller.visibleState,
                                troop.stanceTargetX!,
                                troop.stanceTargetY!,
                              ),
                            })
                          : tr('war.stanceTargetSeat')),
                  subtitle: tr('war.stanceTargetPick'),
                  trailing:
                      troop.stanceTargetX != null && troop.stanceTargetY != null
                      ? TextButton(
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            try {
                              await controller.applyUndoable(
                                gc.SetTroopStance(
                                  slot: slot,
                                  unitIndex: index,
                                  stance: gc.TroopStance.attack,
                                ),
                              );
                            } on gc.ActionException catch (e) {
                              if (screenContext.mounted) {
                                _toast(screenContext, e.message);
                              }
                            }
                          },
                          child: Text(tr('war.stanceTargetReset')),
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    controller.startTilePick(
                      hint: tr('war.stanceTargetHint', {'name': troop.name}),
                      onPick: (x, y) async {
                        try {
                          await controller.applyUndoable(
                            gc.SetTroopStance(
                              slot: slot,
                              unitIndex: index,
                              stance: gc.TroopStance.attack,
                              targetX: x,
                              targetY: y,
                            ),
                          );
                          return true;
                        } on gc.ActionException catch (e) {
                          if (screenContext.mounted) {
                            _toast(screenContext, e.message);
                          }
                          return false;
                        }
                      },
                    );
                  },
                ),
              MenuGroupHeader(tr('uxm.groupActions')),
            ],
            MenuRow(
              icon: Icons.open_with,
              title: tr('menus.moveTroop'),
              // Relocating troops is free — only building costs Züge.
              subtitle: tr('menus.moveTroopSubtitle'),
              // A mobilization action: open before the rounds, then the
              // engine refuses it (war moves go through the war panel).
              disabledReason: armingBlocked ? notMidWar : null,
              onTap: () {
                Navigator.pop(sheetContext);
                controller.startTilePick(
                  hint: tr('menus.moveTroopHint', {'name': troop.name}),
                  onPick: (x, y) async {
                    try {
                      await controller.applyUndoable(
                        gc.MoveTroop(slot: slot, unitIndex: index, x: x, y: y),
                      );
                      return true;
                    } on gc.ActionException catch (e) {
                      if (screenContext.mounted) {
                        _toast(screenContext, e.message);
                      }
                      return false;
                    }
                  },
                );
              },
            ),
            MenuRow(
              icon: Icons.group_add,
              title: tr('menus.reinforceTroop'),
              subtitle: tr('menus.costPerMan', {'cost': costPerMan}),
              disabledReason: reinforceBlocked,
              onTap: () {
                Navigator.pop(sheetContext);
                _amountSheet(
                  context,
                  title: tr('menus.reinforceTroop'),
                  max: maxReinforce,
                  treasury: realm.treasury,
                  cost: (men) => gc.reinforceCost(troop, men),
                  detail: (men) {
                    // Recruits dilute a drilled unit: say so, the strength
                    // then grows by less than the men suggest.
                    final quality = gc.reinforcedQuality(
                      troop,
                      men,
                      ruleset: controller.state.ruleset,
                    );
                    final strength = tr('uxm.newStrengthFrom', {
                      'from': gc.troopStrength(troop).round(),
                      'strength': gc.previewTroopStrength(
                        troop.men + men,
                        troop.troopClass,
                        quality,
                      ),
                    });
                    return quality == troop.quality
                        ? strength
                        : '$strength\n${tr('uxm.newQuality', {'from': troop.quality, 'to': quality})}';
                  },
                  confirmLabel: (n) => tr('menus.confirmReinforce', {'n': n}),
                  onSubmit: (men) => _tryAction(
                    context,
                    controller,
                    gc.ReinforceTroop(slot: slot, unitIndex: index, men: men),
                    undoable: true,
                  ),
                );
              },
            ),
            // Drill (the original "Truppe ausbilden"): +1 quality for
            // 5 T/man, class unchanged; as often per turn as the treasury
            // allows. Kept high in the list (right after "verstärken") so
            // its position never shifts while it is tapped repeatedly —
            // the merge options below come and go as drilling changes this
            // troop's quality.
            MenuRow(
              icon: Icons.fitness_center,
              title: tr('menus.drillTroop'),
              subtitle: troop.quality >= gc.Troop.drillCap || soeldner
                  ? null
                  : tr('uxm.drillDetail', {
                      'from': troop.quality,
                      'to': troop.quality + 1,
                    }),
              value: drillBlocked == null
                  ? tr('uxm.taler', {'n': drillCost})
                  : null,
              disabledReason: drillBlocked,
              // The sheet stays open: drilling is repeatable and the
              // ListenableBuilder refreshes quality/cost in place.
              chevron: false,
              onTap: () => _tryAction(
                context,
                controller,
                gc.DrillTroop(slot: slot, unitIndex: index),
                undoable: true,
              ),
            ),
            if (!controller.state.isClassic)
              MenuRow(
                icon: Icons.military_tech,
                title: tr('menus.retrainTroop'),
                subtitle: tr('menus.retrainSubtitle', {
                  'cost': gc.recruitCostPerMan,
                }),
                disabledReason: soeldner
                    ? tr('menus.soeldnerNoRetrain')
                    : armingBlocked
                    ? notMidWar
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _trainSheet(context, controller, index);
                },
              ),
            for (final other in mergeTargets)
              MenuRow(
                icon: Icons.merge,
                title: tr('menus.mergeWithTroop', {
                  'name': realm.troops[other].name,
                  'men': realm.troops[other].men,
                }),
                disabledReason: atWar ? notMidWar : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _tryAction(
                    context,
                    controller,
                    gc.MergeTroops(
                      slot: slot,
                      fromIndex: index,
                      toIndex: other,
                    ),
                    undoable: true,
                  );
                },
              ),
            if (!controller.state.isClassic)
              MenuRow(
                icon: Icons.send,
                title: tr('menus.transferTroop'),
                subtitle: tr('menus.transferTroopSubtitle'),
                // Janitscharen serve the house the Ottoman arrival
                // installed and never follow a new master (§18.4) — the
                // engine rejects them, so the row is locked with the reason.
                disabledReason: troop.janissary
                    ? gc.coreMessage('troopCannotTransfer')
                    : atWar
                    ? notMidWar
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _transferTroopSheet(screenContext, controller, index);
                },
              ),
            MenuRow(
              icon: Icons.drive_file_rename_outline,
              title: tr('menus.renameTroop'),
              disabledReason: atWar ? notMidWar : null,
              onTap: () {
                Navigator.pop(sheetContext);
                _renameTroopDialog(context, controller, index);
              },
            ),
            // Final: set apart at the very bottom so a stray tap (e.g.
            // while spamming "ausbilden" above) never lands here, and
            // confirmed before anything happens.
            const MenuFinalDivider(),
            MenuRow(
              icon: Icons.delete_outline,
              destructive: true,
              title: tr('menus.disbandTroop'),
              subtitle: tr('uxm.final'),
              disabledReason: atWar ? notMidWar : null,
              onTap: () async {
                final confirmed = await confirmAction(
                  context,
                  title: tr('menus.disbandTroop'),
                  body: tr('menus.disbandTroopConfirm', {
                    'name': troop.name,
                    'men': troop.men,
                  }),
                  confirmLabel: tr('uxm.disbandConfirm'),
                  destructive: true,
                );
                if (!confirmed) return;
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                if (!context.mounted) return;
                await _tryAction(
                  context,
                  controller,
                  gc.DisbandTroop(slot: slot, unitIndex: index),
                  undoable: true,
                );
              },
            ),
          ],
        );
      },
    ),
  );
}

/// "Truppe umrüsten": retrain to another class — 5 T/man plus
/// the class surcharge; the new strength is shown per option.
void _trainSheet(BuildContext context, GameController controller, int index) {
  final slot = controller.militarySlot;
  final realm = controller.militaryRealm;
  final troop = realm.troops[index];
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('menus.retrainTroop'),
      subtitle: tr('menus.retrainTitle', {
        'name': troop.name,
        'strength': gc.troopStrength(troop).round(),
      }),
      children: [
        for (
          var cls = gc.TroopClass.infanterie;
          cls <= gc.TroopClass.artillerie;
          cls++
        )
          if (cls != troop.troopClass)
            Builder(
              builder: (_) {
                final cost = gc.retrainCost(troop, cls);
                return MenuRow(
                  icon: Icons.military_tech,
                  title: tr('menus.retrainTo', {'cls': troopClassName(cls)}),
                  subtitle: tr('uxm.newStrength', {
                    'strength': gc.previewTroopStrength(
                      troop.men,
                      cls,
                      troop.quality,
                    ),
                  }),
                  value: tr('uxm.taler', {'n': cost}),
                  disabledReason: realm.treasury >= cost
                      ? null
                      : _missing(cost, realm.treasury),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _tryAction(
                      context,
                      controller,
                      gc.TrainTroop(
                        slot: slot,
                        unitIndex: index,
                        troopClass: cls,
                      ),
                      undoable: true,
                    );
                  },
                );
              },
            ),
      ],
    ),
  );
}

void _renameTroopDialog(
  BuildContext context,
  GameController controller,
  int index,
) {
  final troop = controller.currentRealm.troops[index];
  final nameController = TextEditingController(text: troop.name);
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('menus.renameTroop')),
      content: TextField(
        controller: nameController,
        maxLength: gc.maxNameLength,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            _tryAction(
              context,
              controller,
              gc.RenameTroop(
                slot: controller.currentSlot,
                unitIndex: index,
                name: nameController.text,
              ),
              undoable: true,
            );
          },
          child: Text(tr('uxm.rename')),
        ),
      ],
    ),
  );
}

/// Every realm the seat could ever fight, with the engine's reason why not
/// right now (null = war can be declared). Realms without a shared border
/// are listed too, greyed out, so the player learns why they are missing;
/// open targets come first.
List<(int, String?)> declareWarTargets(gc.GameState state, int slot) {
  final own = state.realm(slot);
  final targets = [
    for (final realm in state.realms)
      // No war against a slot your own ruler already holds.
      if (realm.slot != slot && !realm.isVacant && realm.rulerId != own.rulerId)
        (realm.slot, gc.declareWarBlocker(state, own, realm.slot)),
  ];
  // Stable: within each group the slot order stays.
  return [
    for (final t in targets)
      if (t.$2 == null) t,
    for (final t in targets)
      if (t.$2 != null) t,
  ];
}

/// Two people, one of the seat's house and one of [targetSlot]'s ruling
/// house, married to each other — the ruler pair first. Null when the
/// houses are not related by marriage.
(gc.Person, gc.Person)? inLawCouple(
  gc.GameState state,
  int slot,
  int targetSlot,
) {
  final ownRuler = state.person(state.realm(slot).rulerId);
  final targetRuler = state.person(state.realm(targetSlot).rulerId);
  if (ownRuler == null || targetRuler == null) return null;
  (gc.Person, gc.Person)? found;
  for (final p in state.persons.values) {
    if (p.dynasty != ownRuler.dynasty) continue;
    final spouse = state.person(p.spouseId);
    if (spouse == null || spouse.dynasty != targetRuler.dynasty) continue;
    if (p.id == ownRuler.id || spouse.id == targetRuler.id) return (p, spouse);
    found ??= (p, spouse);
  }
  return found;
}

// --- Espionage --------------------------------------------------------

/// The Spionage sheet — opened directly from the bottom action bar.
/// Groups: Aufträge, Abwehr, Was du weißt.
void showEspionageMenu(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  String? priced(int cost) =>
      realm.treasury >= cost ? null : _missing(cost, realm.treasury);
  final guardsOpen =
      (realm.guardLevel < gc.guardCap && realm.treasury >= gc.guardCost) ||
      realm.guardLevel > 0;
  // Follow-up sheets/dialogs use the stable screen [context] — the
  // sheet's own context dies with the pop (see showMilitaryMenu).
  showMenuSheet<void>(
    context,
    builder: (sheetContext) {
      void next(void Function() open) {
        Navigator.pop(sheetContext);
        open();
      }

      return MenuSheet(
        title: tr('espionage'),
        value: tr('uxm.taler', {'n': realm.treasury}),
        children: [
          MenuGroupHeader(tr('uxm.groupMissions')),
          MenuRow(
            icon: Icons.bar_chart,
            title: tr('menus.spyEconomy'),
            subtitle: tr('menus.costPerAgent', {'cost': gc.economySpyCost}),
            disabledReason: priced(gc.economySpyCost),
            onTap: () =>
                next(() => _spySheet(context, controller, gc.SpyKind.economy)),
          ),
          MenuRow(
            icon: Icons.visibility_outlined,
            title: tr('menus.spyMilitary'),
            subtitle: tr('menus.costPerAgent', {'cost': gc.militarySpyCost}),
            disabledReason: priced(gc.militarySpyCost),
            onTap: () =>
                next(() => _spySheet(context, controller, gc.SpyKind.military)),
          ),
          MenuRow(
            icon: Icons.dangerous_outlined,
            title: tr('menus.assassinate'),
            subtitle: tr('menus.costPerAgent', {'cost': gc.assassinCost}),
            disabledReason: priced(gc.assassinCost),
            onTap: () => next(() => _assassinSheet(context, controller)),
          ),
          MenuGroupHeader(tr('uxm.groupDefense')),
          MenuRow(
            icon: Icons.security,
            title: tr('guards'),
            subtitle: tr('menus.costPerMan', {'cost': gc.guardCost}),
            value: tr('uxm.ofCap', {'n': realm.guardLevel, 'cap': gc.guardCap}),
            disabledReason: guardsOpen
                ? null
                : _missing(gc.guardCost, realm.treasury),
            onTap: () => next(
              () => _amountSheet(
                context,
                title: tr('guards'),
                max: math.min(
                  gc.guardCap - controller.currentRealm.guardLevel,
                  math.max(0, controller.currentRealm.treasury ~/ gc.guardCost),
                ),
                allowNegative: controller.currentRealm.guardLevel,
                treasury: controller.currentRealm.treasury,
                cost: (delta) => delta > 0 ? delta * gc.guardCost : null,
                detail: (delta) => delta < 0 ? tr('menus.dismissFree') : null,
                confirmLabel: (delta) => delta >= 0
                    ? tr('menus.confirmGuardsHire', {'n': delta})
                    : tr('menus.confirmGuardsDismiss', {'n': -delta}),
                onSubmit: (delta) => _tryAction(
                  context,
                  controller,
                  gc.AdjustGuards(slot: slot, delta: delta),
                ),
              ),
            ),
          ),
          MenuGroupHeader(tr('menus.whatYouKnow')),
          ..._knownIntelRows(sheetContext, controller),
        ],
      );
    },
  );
}

void _spySheet(
  BuildContext context,
  GameController controller,
  gc.SpyKind kind,
) {
  final costPerAgent = kind == gc.SpyKind.economy
      ? gc.economySpyCost
      : gc.militarySpyCost;
  // No more agents than the treasury can pay (engine cap stays at 30).
  _targetThenAmount(
    context,
    controller,
    pickerTitle: kind == gc.SpyKind.economy
        ? tr('menus.spyEconomy')
        : tr('menus.spyMilitary'),
    max: math.min(30, controller.currentRealm.treasury ~/ costPerAgent),
    initial: 1,
    cost: (agents) => agents * costPerAgent,
    confirmLabel: (n) => tr('menus.confirmSpies', {'n': n}),
    onSubmit: (target, agents) async {
      // The mission resolves within the action — the dialog waits for it
      // (spinner, no button), then shows the outcome. On a failure with
      // caught agents the original's torture line tells the player their
      // cover is blown (the target realm learns the sponsor).
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RevealDialog(
          title: tr('menus.spyTitle', {'realm': realmName(target)}),
          waitingText: tr('menus.spiesUnderway'),
          run: () async {
            final gc.ActionResult result;
            try {
              result = await controller.applyIrreversible(
                gc.SpyMission(
                  slot: controller.currentSlot,
                  targetSlot: target,
                  agents: agents,
                  spyKind: kind,
                ),
              );
            } on gc.ActionException catch (e) {
              if (context.mounted) _toast(context, e.message);
              return null;
            }
            gc.GameEvent? failure;
            for (final e in result.events) {
              if (e.type == 'missionFailed') failure = e;
            }
            final caught = failure?.payload['caught'] as int? ?? 0;
            // Show the fresh report right in the result — read from the
            // own realm's filtered view, the same fuzzed intel Info →
            // Dynastien shows.
            gc.IntelReport? report;
            if (failure == null) {
              final military = kind == gc.SpyKind.military;
              for (final r
                  in controller.visibleState
                      .realm(controller.currentSlot)
                      .intelReports) {
                if (r.targetSlot == target &&
                    r.values.containsKey('unitCount') == military) {
                  report = r;
                }
              }
            }
            return (
              text: failure != null
                  ? (caught > 0
                        ? tr(
                            caught == 1
                                ? 'menus.spyCaughtOne'
                                : 'menus.spyCaughtMany',
                            {
                              'caught': caught,
                              'realm': realmName(controller.currentSlot),
                            },
                          )
                        : tr('menus.spyNothing'))
                  : tr('menus.spySuccess'),
              success: failure == null,
              detail: report == null
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IntelTable([report]),
                        const SizedBox(height: 6),
                        Builder(
                          builder: (context) => Text(
                            tr('uxm.intelEstimate'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
            );
          },
        ),
      );
    },
  );
}

void _assassinSheet(BuildContext context, GameController controller) {
  final state = controller.visibleState;
  // One attempt per realm per round (engine gate) — a realm already
  // targeted this turn stays listed, locked with the reason (the classic
  // rules know no such limit).
  final already = controller.state.isClassic
      ? const <int>{}
      : controller.currentRealm.assassinatedThisTurnSlots.toSet();
  // No more agents than the treasury can pay (engine cap stays at 30).
  _targetThenAmount(
    context,
    controller,
    pickerTitle: tr('menus.assassinate'),
    max: math.min(30, controller.currentRealm.treasury ~/ gc.assassinCost),
    initial: 1,
    cost: (agents) => agents * gc.assassinCost,
    confirmLabel: (n) => tr('menus.confirmAssassins', {'n': n}),
    lockedSlots: already,
    lockedReason: tr('menus.assassinAlready'),
    onSubmit: (target, agents) async {
      final ruler =
          state.person(state.realm(target).rulerId)?.name ?? realmName(target);
      final sure = await confirmAction(
        context,
        title: tr('uxm.assassinTitle', {'name': ruler}),
        body: tr('uxm.assassinBody', {'realm': realmName(target)}),
        summary: tr('uxm.assassinSummary', {
          'n': agents,
          'cost': agents * gc.assassinCost,
        }),
        confirmLabel: tr('uxm.assassinConfirm'),
        destructive: true,
      );
      if (!sure || !context.mounted) return;
      try {
        await controller.applyIrreversible(
          gc.OrderAssassination(
            slot: controller.currentSlot,
            targetSlot: target,
            agents: agents,
          ),
        );
      } on gc.ActionException catch (e) {
        if (context.mounted) _toast(context, e.message);
        return;
      }
      if (!context.mounted) return;
      // Assassinations resolve later (event phase) — confirm the dispatch
      // so the player knows the order went through. A short notice, not a
      // dialog: there is nothing to decide (design 2026-12-04).
      _toast(context, tr('menus.assassinOrdered'));
    },
  );
}

// --- Dynasty ----------------------------------------------------------

/// The Dynastie sheet (menu key 'misc') — opened directly from the
/// bottom action bar. Groups: Aktionen, Haus & Titel.
void showMiscMenu(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final state = controller.state;
  final realm = controller.currentRealm;
  final seatMoveFree = gc.seatMoveIsFree(state, slot);
  // After a cross-dynasty inheritance the ruling house differs from the
  // slot: the "Dynastie" sheet and the marriage pickers follow the ruler's
  // home dynasty, so the ruler themself stays listed and marriageable.
  final houseSlot = state.persons[realm.rulerId]?.dynasty ?? slot;
  final hasProposer = state.persons.values.any(
    (p) => gc.memberOfRulingHouse(state, realm, p) && _marriageable(state, p),
  );
  // The royal proposal is limited to one per PERSON per turn — blocked only
  // once every marriageable member has already proposed this turn.
  final hasRoyalProposer = state.persons.values.any(
    (p) =>
        gc.memberOfRulingHouse(state, realm, p) &&
        _marriageable(state, p) &&
        (state.isClassic || !realm.proposedThisTurnIds.contains(p.id)),
  );
  final String? marriageBlocked = !hasProposer
      ? tr('menus.nobodyMarriageable')
      : !hasRoyalProposer
      ? tr('menus.allProposed')
      : null;
  // Commoner marriage is always available — it does not count against the
  // per-person proposal limit.
  final String? commonerBlocked = hasProposer
      ? null
      : tr('menus.nobodyMarriageable');
  final isKaiser = state.kaiserId != null && realm.rulerId == state.kaiserId;
  final isSultan = state.sultanId != null && realm.rulerId == state.sultanId;
  // Engine gates of RelocateCapital, mirrored: no move mid-war, and a
  // target other than the current seat (every realm starts on a Burg, so
  // that tile alone used to unlock the row — and then failed on tap).
  final seatBlocked = gc.seatChoiceBlocked(state, slot)
      ? tr('menus.notMidWar')
      : relocationTargets(state, slot).isEmpty
      ? tr('menus.needSeatBuilding')
      : !seatMoveFree && realm.treasury < gc.relocateCapitalCost
      ? _missing(gc.relocateCapitalCost, realm.treasury)
      : null;
  // Follow-up sheets use the stable screen [context] — the sheet's own
  // context dies with the pop (see showMilitaryMenu).
  showMenuSheet<void>(
    context,
    builder: (sheetContext) {
      void next(void Function() open) {
        Navigator.pop(sheetContext);
        open();
      }

      return MenuSheet(
        title: tr('misc'),
        value: tr('uxm.taler', {'n': realm.treasury}),
        children: [
          MenuGroupHeader(tr('uxm.groupActions')),
          MenuRow(
            icon: Icons.favorite_border,
            title: tr('proposeMarriage'),
            disabledReason: marriageBlocked,
            onTap: () =>
                next(() => _showMarriageProposers(context, controller)),
          ),
          MenuRow(
            icon: Icons.favorite,
            title: tr('menus.marryCommoner'),
            subtitle: state.isClassic
                ? null
                : tr('menus.marryCommonerSubtitle'),
            disabledReason: commonerBlocked,
            onTap: () => next(() => _showCommonerMarriage(context, controller)),
          ),
          // §17.5: the office holder plunders the crown pot manually — the
          // gottgegebene Recht of every Kaiser/Sultan. A ruler can hold
          // BOTH offices (a Kaiser whose dynasty converted to Islam may
          // win the Sultan election) — then both pots are theirs.
          // (Classic pays it out automatically.)
          if (!state.isClassic && (isKaiser || isSultan))
            MenuRow(
              icon: Icons.account_balance_wallet,
              title: tr('menus.plunderTreasury'),
              subtitle: [
                if (isKaiser)
                  tr('menus.kaiserPot', {'amount': state.kaiserPot}),
                if (isSultan)
                  tr('menus.sultanPot', {'amount': state.sultanPot}),
              ].join(' · '),
              disabledReason:
                  (isKaiser && state.kaiserPot > 0) ||
                      (isSultan && state.sultanPot > 0)
                  ? null
                  : tr('uxm.potEmpty'),
              onTap: () => next(
                () => _tryAction(
                  context,
                  controller,
                  gc.CollectTribute(slot: slot),
                  undoable: true,
                ),
              ),
            ),
          // Classic: only a lost seat may move.
          if (!state.isClassic || seatMoveFree)
            MenuRow(
              icon: Icons.location_city,
              title: tr('menus.relocateSeat'),
              subtitle: seatMoveFree
                  ? tr('menus.relocateSeatLost')
                  : tr('menus.relocateSeatSubtitle', {
                      'cost': gc.relocateCapitalCost,
                    }),
              disabledReason: seatBlocked,
              onTap: () =>
                  next(() => _showRelocateCapital(context, controller)),
            ),
          // §15.2 religion availability and prices straight from the
          // engine ([religionAvailable]/[religionChangeCost]) — hidden
          // entirely until a faith exists.
          for (final (religion, nameKey) in const [
            (gc.Religion.katholisch, 'menus.religionCatholic'),
            (gc.Religion.evangelisch, 'menus.religionProtestant'),
            (gc.Religion.moslemisch, 'menus.religionMuslim'),
          ])
            if (gc.religionAvailable(state, religion) &&
                state.dynasty(slot).religion != religion)
              MenuRow(
                icon: Icons.church_outlined,
                title: tr('menus.religionOption', {'religion': tr(nameKey)}),
                subtitle: tr('uxm.religionPopularity', {
                  'pop': gc.religionChangePopularity(state),
                }),
                value: tr('uxm.taler', {'n': gc.religionChangeCost(religion)}),
                disabledReason:
                    realm.treasury >= gc.religionChangeCost(religion)
                    ? null
                    : _missing(gc.religionChangeCost(religion), realm.treasury),
                // A faith change is momentous and easy to tap by accident
                // once the options appear — always confirm first.
                onTap: () async {
                  final sure = await confirmAction(
                    context,
                    title: tr('uxm.religionTitle', {'religion': tr(nameKey)}),
                    body: tr('menus.religionConfirmBody', {
                      'cost': gc.religionChangeCost(religion),
                      'pop': gc.religionChangePopularity(state),
                    }),
                    confirmLabel: tr('menus.change'),
                  );
                  if (!sure || !context.mounted) return;
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  _tryAction(
                    context,
                    controller,
                    gc.ChangeReligion(slot: slot, religion: religion),
                  );
                },
              ),
          MenuGroupHeader(tr('uxm.groupHouse')),
          MenuRow(
            icon: Icons.people,
            title: tr('misc'),
            subtitle: tr('menus.dynastySubtitle', {
              'n': state.dynasty(houseSlot).memberIds.length,
            }),
            onTap: () =>
                next(() => _showDynastyOf(context, controller, houseSlot)),
          ),
          MenuRow(
            icon: Icons.account_tree,
            title: tr('menus.familyTree'),
            subtitle: tr('menus.familyTreeSubtitle'),
            onTap: () => next(
              () => showFamilyTree(context, controller.state, houseSlot),
            ),
          ),
          MenuRow(
            icon: Icons.how_to_vote_outlined,
            title: tr('uxm.electorsTitle'),
            // The own ruler in bold when they hold a vote.
            subtitleWidget: Text.rich(
              TextSpan(
                children: [
                  for (final (i, id) in state.kurfuerstenIds.indexed) ...[
                    if (i > 0) const TextSpan(text: ', '),
                    TextSpan(
                      text: state.persons[id]?.name ?? '?',
                      style: id == realm.rulerId
                          ? const TextStyle(fontWeight: FontWeight.w700)
                          : null,
                    ),
                  ],
                ],
              ),
              style: TextStyle(fontSize: 14, color: sheetContext.pk.leinenMatt),
            ),
            onTap: () => next(() => showElectors(context, controller)),
          ),
        ],
      );
    },
  );
}

/// "Sitz verlegen" (§6.2): pick one of the own Stadt/Burg/Palast tiles
/// directly on the map (highlighted). Allowed any time — 5000 T
/// voluntarily, free when the seat is lost.
Future<void> _showRelocateCapital(
  BuildContext context,
  GameController controller,
) async {
  final slot = controller.currentSlot;
  final state = controller.state;
  final free = gc.seatMoveIsFree(state, slot);
  final candidates = relocationTargets(state, slot);
  if (candidates.isEmpty) {
    _toast(context, tr('menus.needSeatBuilding'));
    return;
  }
  // Map pick: highlight the eligible tiles and let the player tap one.
  final pick = await controller.pickSeatOnMap(
    hint: free
        ? tr('menus.relocateSeatMapHintLost')
        : tr('menus.relocateSeatMapHint', {'cost': gc.relocateCapitalCost}),
    candidates: candidates,
    cancellable: true,
  );
  if (pick == null || !context.mounted) return;
  _tryAction(
    context,
    controller,
    gc.RelocateCapital(slot: slot, x: pick.$1, y: pick.$2),
    undoable: true,
  );
}

/// Tiles "Sitz verlegen" may move [slot]'s seat to: its own Stadt/Burg/
/// Palast tiles except the current seat, which the engine rejects
/// (`alreadyYourSeat`).
@visibleForTesting
Set<int> relocationTargets(gc.GameState state, int slot) {
  final realm = state.realm(slot);
  return seatCandidates(state, slot)
    ..remove(state.map.index(realm.capitalX, realm.capitalY));
}

/// Dynasty overview ("Dynastien-Info"): every living member of [slot]'s
/// dynasty with age, spouse and children; chips mark the heir and who can
/// marry. Dynasty composition is public information, so foreign dynasties
/// may be viewed too.
void _showDynastyOf(BuildContext context, GameController controller, int slot) {
  final state = controller.state;
  final members = [
    for (final id in state.dynasty(slot).memberIds)
      if (state.persons[id] != null) state.persons[id]!,
  ];
  final heirId = gc.presumptiveHeir(state, slot)?.id;
  // A pending proposal is hidden information: foreign houses show who is
  // free to wed, not who is waiting on an answer.
  final own = controller.ownedSlots.contains(slot);
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('menus.dynastyOf', {'realm': realmName(slot)}),
      actions: [
        IconButton(
          tooltip: tr('menus.familyTree'),
          icon: const Icon(Icons.account_tree),
          onPressed: () => showFamilyTree(sheetContext, state, slot),
        ),
      ],
      children: [
        for (final p in members)
          MenuRow(
            leading: Icon(
              p.isMale ? Icons.male : Icons.female,
              size: 24,
              color: sheetContext.pk.messing,
            ),
            title:
                '${p.name} (${p.age})'
                '${state.realm(slot).rulerId == p.id ? ' — ${titleName(state.realm(slot).titleClass)}' : ''}',
            subtitle: [
              _spouseLine(state, p),
              if (p.childrenIds.isNotEmpty)
                tr(
                  p.childrenIds.length == 1
                      ? 'menus.childCount'
                      : 'menus.childrenCount',
                  {'n': p.childrenIds.length},
                ),
            ].join(' · '),
            chips: [
              if (p.id == heirId) tr('uxm.chipHeir'),
              if (marriageableChip(state, p, own: own))
                tr('uxm.chipMarriageable'),
            ],
          ),
      ],
    ),
  );
}

/// Army size for display. [gc.Realm.armySize] leaves out mercenaries (they
/// do not count against the garrison limit), so they are named separately
/// — otherwise the total disagrees with the troop list.
String _armyText(gc.Realm realm, String key, String keyWithSoeldner) {
  var soeldner = 0;
  for (final troop in realm.troops) {
    if (!troop.garrisonCounted) soeldner += troop.men;
  }
  return soeldner == 0
      ? tr(key, {'n': realm.armySize})
      : tr(keyWithSoeldner, {'n': realm.armySize, 's': soeldner});
}

/// Marital status line: spouses from another dynasty carry their country
/// ("verheiratet mit Anna von Sachsen"); commoner spouses share the
/// member's dynasty and are marked "(bürgerlich)".
String _spouseLine(gc.GameState state, gc.Person p) {
  if (p.spouseId == null) return tr('menus.single');
  final spouse = state.persons[p.spouseId!];
  if (spouse == null) return tr('menus.married');
  return spouse.dynasty == p.dynasty
      ? tr('menus.marriedToCommoner', {'name': spouse.name})
      : tr('menus.marriedTo', {
          'name': spouse.name,
          'realm': realmName(spouse.dynasty),
        });
}

// --- Marriage -----------------------------------------------------------

/// Unmarried, of age, and not sitting on an unanswered proposal (either
/// side of a pending `marriageConsent` — mirrors the engine's guard).
bool _marriageable(gc.GameState state, gc.Person p) =>
    _freeToWed(state, p) && !gc.awaitingMarriageConsent(state, p.id);

/// Whether the Dynastie overview marks [p] "heiratsfähig". On a foreign
/// house ([own] false) a pending proposal stays hidden.
@visibleForTesting
bool marriageableChip(gc.GameState state, gc.Person p, {required bool own}) =>
    own ? _marriageable(state, p) : _freeToWed(state, p);

/// Unmarried and of age, whatever proposal may be pending.
bool _freeToWed(gc.GameState state, gc.Person p) =>
    p.spouseId == null && p.age >= 14 && !gc.isBarredCommoner(state, p);

/// The own house members who may marry now, as person rows.
void _showProposerSheet(
  BuildContext context,
  GameController controller, {
  required String title,
  required List<gc.Person> proposers,
  required void Function(gc.Person) onPick,
}) {
  if (proposers.isEmpty) {
    _toast(context, tr('menus.noPartner'));
    return;
  }
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: title,
      subtitle: tr('menus.whoShallMarry'),
      children: [
        for (final p in proposers)
          MenuRow(
            leading: Icon(
              p.isMale ? Icons.male : Icons.female,
              size: 24,
              color: sheetContext.pk.messing,
            ),
            title: '${p.name} (${p.age})',
            onTap: () {
              Navigator.pop(sheetContext);
              onPick(p);
            },
          ),
      ],
    ),
  );
}

/// Step 1 of "Heirat vorschlagen" (§14.1): pick the own dynasty member.
/// Members who already proposed this turn are filtered out (one royal
/// proposal per person per turn — mirrors the engine's guard).
void _showMarriageProposers(BuildContext context, GameController controller) {
  final state = controller.state;
  final realm = controller.currentRealm;
  _showProposerSheet(
    context,
    controller,
    title: tr('proposeMarriage'),
    proposers: [
      for (final p in state.persons.values)
        if (gc.memberOfRulingHouse(state, realm, p) &&
            _marriageable(state, p) &&
            (state.isClassic || !realm.proposedThisTurnIds.contains(p.id)))
          p,
    ],
    onPick: (p) => _showMarriageCandidates(context, controller, p),
  );
}

/// Step 2: pick the partner — each with the arms of their house. Uses the
/// engine's own §14.1 pair predicate ([gc.marriageEligible]) so only
/// proposals `applyAction` accepts are offered.
void _showMarriageCandidates(
  BuildContext context,
  GameController controller,
  gc.Person proposer,
) {
  final slot = controller.currentSlot;
  final state = controller.state;
  final candidates = [
    for (final p in state.persons.values)
      if (gc.marriageEligible(state, proposer, p) &&
          !gc.awaitingMarriageConsent(state, p.id))
        p,
  ];
  if (candidates.isEmpty) {
    _toast(context, tr('menus.noPartner'));
    return;
  }
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('proposeMarriage'),
      subtitle: tr('menus.partnerFor', {
        'name': proposer.name,
        'age': proposer.age,
      }),
      children: [
        for (final p in candidates)
          MenuRow(
            leading: RealmShield.of(
              p.dynasty,
              state: controller.visibleState,
              width: 28,
            ),
            title: '${p.name} (${p.age})',
            subtitle: realmName(p.dynasty),
            onTap: () {
              Navigator.pop(sheetContext);
              _proposeAndReveal(
                context,
                controller,
                gc.ProposeMarriage(
                  slot: slot,
                  proposerId: proposer.id,
                  targetId: p.id,
                ),
              );
            },
          ),
      ],
    ),
  );
}

/// "(B)ürgerlich heiraten": pick the dynasty member, then roll the 25%
/// commoner acceptance with the reveal modal.
void _showCommonerMarriage(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final state = controller.state;
  _showProposerSheet(
    context,
    controller,
    title: tr('menus.marryCommoner'),
    proposers: [
      for (final p in state.persons.values)
        if (gc.memberOfRulingHouse(state, controller.currentRealm, p) &&
            _marriageable(state, p))
          p,
    ],
    onPick: (p) => _proposeAndReveal(
      context,
      controller,
      gc.MarryCommoner(slot: slot, personId: p.id),
    ),
  );
}

/// Sends the proposal and shows the answer: a waiting state while the
/// proposal travels (spinner, no button), then "Angenommen !" /
/// "Abgelehnt !". A human target answers at their next turn instead
/// (pending decision) — then a short notice replaces the dialog.
Future<void> _proposeAndReveal(
  BuildContext context,
  GameController controller,
  gc.PlayerAction action,
) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _RevealDialog(
    title: tr('menus.marriageProposal'),
    waitingText: tr('menus.proposalUnderway'),
    run: () async {
      final gc.ActionResult result;
      try {
        result = await controller.applyIrreversible(action);
      } on gc.ActionException catch (e) {
        if (context.mounted) _toast(context, e.message);
        return null;
      }
      final accepted = result.events.any((e) => e.type == 'wedding');
      final rejected = result.events.any((e) => e.type == 'marriageRejected');
      if (!accepted && !rejected) {
        // Human target: the answer arrives as a pending decision next
        // turn — confirm the dispatch with a short notice.
        if (context.mounted) _toast(context, tr('menus.proposalPending'));
        return null;
      }
      return (
        text: accepted ? tr('menus.accepted') : tr('menus.rejected'),
        success: accepted,
        detail: null,
      );
    },
  ),
);

/// What [_RevealDialog] shows once the action is through.
typedef _Reveal = ({String text, bool success, Widget? detail});

/// Runs an action with an outcome (marriage answers, spy missions): a
/// waiting state with a spinner and no button while it runs (at least a
/// short suspense beat), then the outcome in moss or vermilion and a
/// close button. [run] returning null closes the dialog (error or a
/// notice already shown).
class _RevealDialog extends StatefulWidget {
  const _RevealDialog({
    required this.title,
    required this.waitingText,
    required this.run,
  });

  final String title;
  final String waitingText;
  final Future<_Reveal?> Function() run;

  @override
  State<_RevealDialog> createState() => _RevealDialogState();
}

class _RevealDialogState extends State<_RevealDialog> {
  _Reveal? _reveal;

  @override
  void initState() {
    super.initState();
    // After the first frame: the action notifies the game controller, which
    // must not happen while the dialog route is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final running = widget.run();
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final reveal = await running;
    if (!mounted) return;
    if (reveal == null) {
      Navigator.pop(context);
      return;
    }
    setState(() => _reveal = reveal);
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final reveal = _reveal;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: reveal != null
              ? Column(
                  key: const ValueKey('answer'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reveal.text,
                      // Body font: the outcome is a sentence, which the
                      // blackletter of titleLarge makes hard to read.
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: reveal.success ? pk.moos : pk.zinnober,
                      ),
                    ),
                    if (reveal.detail != null) ...[
                      const SizedBox(height: 12),
                      reveal.detail!,
                    ],
                  ],
                )
              : Row(
                  key: const ValueKey('waiting'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Flexible(child: Text(widget.waitingText)),
                  ],
                ),
        ),
      ),
      actions: reveal == null
          ? null
          : [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr('uxm.close')),
              ),
            ],
    );
  }
}

// --- Info ---------------------------------------------------------------

/// The Info sheet — "Mein Reich" key figures as a value grid, then
/// events, settlements, dynasties and the chronicle.
void showInfoMenu(BuildContext context, GameController controller) {
  final state = controller.visibleState;
  final realm = controller.currentRealm;
  final ruler = rulerLabelOf(state, realm.slot);
  showMenuSheet<void>(
    context,
    builder: (sheetContext) {
      void next(void Function() open) {
        Navigator.pop(sheetContext);
        open();
      }

      return MenuSheet(
        title: realmName(realm.slot),
        subtitle: ruler == null
            ? tr('uxm.myRealm')
            : '${tr('uxm.myRealm')} · $ruler',
        children: [
          // "Mein Reich" — the stats that used to crowd the HUD.
          RealmFigures(state: state, realm: realm),
          if (realm.recentWars > 0) _WearinessNote(realm: realm),
          MenuGroupHeader(tr('uxm.groupLookUp')),
          MenuRow(
            icon: Icons.article_outlined,
            title: tr('eventFeed'),
            subtitle: tr('uxm.eventFeedSubtitle'),
            onTap: () => next(() => showEventFeed(context, controller)),
          ),
          MenuRow(
            icon: Icons.home_work_outlined,
            title: tr('menus.settlements', {'n': realm.towns.length}),
            subtitle: tr('uxm.settlementsSubtitle'),
            onTap: () => next(() => _showSettlements(context, controller)),
          ),
          MenuRow(
            icon: Icons.people_outline,
            title: tr('menus.dynasties'),
            subtitle: tr('menus.dynastiesSubtitle'),
            onTap: () => next(() => _showDynasties(context, controller)),
          ),
          MenuRow(
            icon: Icons.history_edu,
            title: tr('chronicle'),
            subtitle: tr('menus.chronicleSubtitle'),
            onTap: () => next(() => _showChronicle(context, controller)),
          ),
        ],
      );
    },
  );
}

/// What war weariness does to the realm right now; shown only while there
/// is any (the classic rules never raise it).
class _WearinessNote extends StatelessWidget {
  const _WearinessNote({required this.realm});

  final gc.Realm realm;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('uxm.weariness', {'n': realm.recentWars}),
            style: TextStyle(fontWeight: FontWeight.w700, color: pk.leinen),
          ),
          Text(
            tr('uxm.wearinessEffect', {
              'max': gc.warWearinessCeiling(realm),
              'years': gc.wearinessDecayYears,
            }),
            style: TextStyle(color: pk.leinenMatt),
          ),
        ],
      ),
    );
  }
}

/// "Mein Reich" key figures as a grid: three columns, two with large
/// text so no value is cut. Food store and fields take a full row each.
class RealmFigures extends StatelessWidget {
  const RealmFigures({super.key, required this.state, required this.realm});

  final gc.GameState state;
  final gc.Realm realm;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    var soeldner = 0;
    for (final troop in realm.troops) {
      if (!troop.garrisonCounted) soeldner += troop.men;
    }
    final figures = [
      (tr('treasury'), tr('uxm.taler', {'n': realm.treasury})),
      (tr('population'), '${realm.population}'),
      (tr('popularity'), '${realm.popularity}'),
      (
        tr('uxm.army'),
        soeldner == 0 ? '${realm.armySize}' : '${realm.armySize} + $soeldner',
      ),
      (tr('guards'), '${realm.guardLevel}'),
    ];
    // Only fields that yield food, as the hunger warning counts them.
    final fields = gc.workingFields(state, realm);
    final devastated =
        realm.tileCount[gc.Building.kornfeld] +
        realm.tileCount[gc.Building.weide] -
        fields.grain -
        fields.livestock;
    final guards = figures.length - 1;
    // What is left after this year's meals — not the turn report's
    // harvest-plus-store figure.
    figures.add((
      tr('uxm.foodStore'),
      '${realm.grainHarvest} / ${realm.livestockHarvest}',
    ));
    figures.add((
      tr('uxm.fields'),
      '${fields.grain} / ${fields.livestock}'
          '${devastated > 0 ? ' ${tr('uxm.fieldsDevastated', {'n': devastated})}' : ''}',
    ));
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final columns = constraints.maxWidth / (100 * scale) >= 3 ? 3 : 2;
          final cell = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final (i, (label, value)) in figures.indexed)
                Semantics(
                  label: '$label $value',
                  excludeSemantics: true,
                  child: Container(
                    // The fifth cell fills its row, the rows below it are
                    // full width.
                    width: i > guards
                        ? constraints.maxWidth
                        : i == guards
                        ? constraints.maxWidth -
                              (guards % columns) * (cell + gap)
                        : cell,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: pk.eicheHell,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: pk.leinenSchwach,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            value,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              fontFeatures: pkTabular,
                              color: pk.leinen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// "S(i)edlungs-Info": the own towns with tier, population and garrison.
/// The whole row jumps to the settlement on the map.
void _showSettlements(BuildContext context, GameController controller) {
  final realm = controller.currentRealm;
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('menus.settlementsOf', {'realm': realmName(realm.slot)}),
      children: [
        if (realm.towns.isEmpty)
          MenuEmptyState(
            icon: Icons.home_work_outlined,
            text: tr('uxm.noSettlements'),
          ),
        for (final town in realm.towns)
          MenuRow(
            icon: Icons.home_work,
            title:
                '${town.name} — ${buildingName(town.buildingType, empty: '?')}',
            subtitle: tr('menus.settlementSubtitle', {
              'pop': town.population,
              'garrison': town.garrison,
              'cap': town.troopCapacity,
            }),
            trailing: Icon(
              Icons.my_location,
              size: 20,
              color: sheetContext.pk.messing,
            ),
            chevron: false,
            // Jumps to the settlement: coordinates alone were no help
            // for finding it on a big map (UX test 2026-12).
            onTap: () {
              Navigator.pop(sheetContext);
              controller.focusTile?.call(town.x, town.y);
            },
          ),
      ],
    ),
  );
}

/// "Kaiserchronik" (the original's "Urkunde" screen): every Kaiser and
/// Sultan reign with home country, years and epithet.
void _showChronicle(BuildContext context, GameController controller) {
  final state = controller.visibleState;
  Widget row(gc.ChronicleRecord r, IconData icon) {
    // Pre-`slot` records (older saves): the person's dynasty is the home
    // realm, as long as the person still exists.
    final slot = r.slot ?? state.persons[r.personId]?.dynasty;
    final country = slot == null
        ? ''
        : tr('menus.ofRealm', {'realm': realmName(slot)});
    return MenuRow(
      icon: icon,
      title: '${r.name}$country',
      subtitle:
          '${r.accessionYear}–${r.deathYear ?? r.endYear ?? ''}'
          '${r.epithet == null ? '' : ' · „${r.epithet}"'}',
    );
  }

  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('chronicle'),
      children: [
        if (state.kaiserChronicle.isEmpty && state.sultanChronicle.isEmpty)
          MenuEmptyState(
            icon: Icons.history_edu,
            text: '${tr('menus.noKaiserYet')} ${tr('menus.chronicleGoal')}',
          ),
        if (state.kaiserChronicle.isNotEmpty) ...[
          MenuGroupHeader(tr('menus.kaiser')),
          for (final r in state.kaiserChronicle)
            row(r, Icons.workspace_premium),
        ],
        if (state.sultanChronicle.isNotEmpty) ...[
          MenuGroupHeader(tr('menus.sultans')),
          for (final r in state.sultanChronicle) row(r, Icons.nights_stay),
        ],
      ],
    ),
  );
}

/// "Dynastien" (formerly Statistiken): every realm ranked by territory
/// size, from public information only (size, settlements, title) plus
/// the own intel reports — hidden numbers stay hidden. Tapping a realm
/// opens its dynasty.
void _showDynasties(BuildContext context, GameController controller) {
  final state = controller.visibleState;
  final rows = [
    for (final realm in state.realms)
      if (!realm.isVacant) (realm, realm.tileCount.fold(0, (a, b) => a + b)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  var anyUnknown = false;
  var anyIntel = false;
  for (final (realm, _) in rows) {
    if (controller.ownedSlots.contains(realm.slot)) continue;
    final (economy, military) = _newestIntel(controller, realm.slot);
    if (economy == null && military == null) {
      anyUnknown = true;
    } else {
      anyIntel = true;
    }
  }
  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('menus.dynasties'),
      subtitle: tr('uxm.dynastiesBySize'),
      children: [
        // Said once here instead of in every row.
        if (anyUnknown) MenuHint(tr('uxm.intelHint')),
        for (var i = 0; i < rows.length; i++)
          MenuRow(
            leading: SizedBox(
              width: 28,
              child: Text(
                '${i + 1}.',
                textAlign: TextAlign.end,
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleSmall?.copyWith(fontFeatures: pkTabular),
              ),
            ),
            title:
                '${realmName(rows[i].$1.slot)}'
                '${controller.ownedSlots.contains(rows[i].$1.slot) ? tr('menus.youTag') : ''}'
                ' — ${state.person(rows[i].$1.rulerId)?.name ?? '?'}',
            subtitleWidget: _realmInfo(controller, rows[i].$1, rows[i].$2),
            trailing: Icon(
              Icons.people_outline,
              size: 18,
              color: sheetContext.pk.leinenSchwach,
            ),
            chevron: false,
            onTap: () {
              Navigator.pop(sheetContext);
              _showDynastyOf(context, controller, rows[i].$1.slot);
            },
          ),
        if (anyIntel) const IntelEstimateNote(),
      ],
    ),
  );
}

/// Own realms (a player can hold several — control follows the ruler):
/// full numbers. Foreign realms: only public data plus the newest economy
/// and military intel reports as a value list; "—" when nothing is known.
Widget _realmInfo(GameController controller, gc.Realm realm, int tiles) {
  final own = controller.ownedSlots.contains(realm.slot);
  final title = titleName(realm.titleClass);
  final size = tr('menus.realmSizeLine', {
    'tiles': tiles,
    'towns': realm.towns.length,
  });
  if (own) {
    return Text(
      '$size\n${tr('menus.ownRealmInfo', {'title': title, 'pop': realm.population, 'treasury': realm.treasury, 'army': realm.armySize})}',
    );
  }
  final (economy, military) = _newestIntel(controller, realm.slot);
  if (economy == null && military == null) {
    return Text('$size\n$title · —');
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$size\n$title'),
      IntelTable([?economy, ?military]),
    ],
  );
}

/// The newest economy and military report on realm [slot] (the list is
/// in chronological order).
(gc.IntelReport?, gc.IntelReport?) _newestIntel(
  GameController controller,
  int slot,
) {
  gc.IntelReport? economy;
  gc.IntelReport? military;
  for (final report in controller.currentRealm.intelReports) {
    if (report.targetSlot != slot) continue;
    if (report.values.containsKey('unitCount')) {
      military = report;
    } else {
      economy = report;
    }
  }
  return (economy, military);
}

/// "Was du weißt": the espionage menu's intel section (design
/// 2026-12-04). One hint naming the realms nothing is known about, then
/// one row per spied realm with its newest reports as a value list.
List<Widget> _knownIntelRows(BuildContext context, GameController controller) {
  final state = controller.visibleState;
  final known = <Widget>[];
  final unknown = <int>[];
  for (final realm in state.realms) {
    if (realm.isVacant || controller.ownedSlots.contains(realm.slot)) continue;
    final (economy, military) = _newestIntel(controller, realm.slot);
    if (economy == null && military == null) {
      unknown.add(realm.slot);
      continue;
    }
    known.add(
      MenuRow(
        leading: RealmShield.of(realm.slot, state: state, width: 28),
        title: realmName(realm.slot),
        subtitleWidget: IntelTable([?economy, ?military]),
      ),
    );
  }
  return [
    if (unknown.isNotEmpty)
      MenuHint(
        unknown.length <= 4
            ? tr('uxm.nothingKnownOf', {
                'realms': unknown.map(realmName).join(', '),
              })
            : tr('uxm.nothingKnownCount', {'n': unknown.length}),
      ),
    ...known,
    if (known.isNotEmpty) const IntelEstimateNote(),
  ];
}

// --- Shared amount pickers ---------------------------------------------

/// The amount sheet (design review "BetragsSheet"): −/+ and a number
/// field, slider with bounds, quick picks, a result line set against the
/// treasury ([cost] → "kostet 875 T von 40000 T", [gain] → "bringt 336 T ·
/// Kasse danach …") and a verb with the number on the button.
void _amountSheet(
  BuildContext context, {
  required String title,
  required int max,
  int allowNegative = 0,
  int? treasury,
  int? Function(int amount)? cost,
  int Function(int amount)? gain,
  String? Function(int amount)? detail,
  String Function(int amount)? confirmLabel,
  double? initial,
  required void Function(int amount) onSubmit,
}) {
  if (max <= 0 && allowNegative <= 0) return;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      // Lift the sheet above the keyboard while the number field is used.
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SafeArea(
        child: _AmountSlider(
          title: title,
          confirmLabel: confirmLabel,
          max: max,
          min: -allowNegative,
          treasury: treasury,
          cost: cost,
          gain: gain,
          detail: detail,
          initial: initial,
          onSubmit: (amount) {
            Navigator.pop(sheetContext);
            onSubmit(amount);
          },
        ),
      ),
    ),
  );
}

/// A realm with its player's name when a person plays it ("Bayern (Bernd)").
String _recipientName(GameController controller, int slot) {
  final player = controller.playerNameOf(slot);
  return player == null ? realmName(slot) : '${realmName(slot)} ($player)';
}

/// Realm first ([showRealmPicker]: arms, ruler, player; [lockedSlots]
/// stay listed with [lockedReason]), then the amount.
Future<void> _targetThenAmount(
  BuildContext context,
  GameController controller, {
  required String pickerTitle,
  required int max,
  String? titlePrefix,
  int? Function(int amount)? cost,
  String? Function(int amount)? detail,
  String Function(int amount)? confirmLabel,
  double? initial,
  Set<int> lockedSlots = const {},
  String? lockedReason,
  required void Function(int targetSlot, int amount) onSubmit,
}) async {
  final state = controller.visibleState;
  // [context] must be the stable screen context: the amount sheet and
  // the caller's onSubmit run after the picker is gone.
  final target = await showRealmPicker(
    context,
    title: pickerTitle,
    state: state,
    choices: [
      for (final realm in state.realms)
        if (realm.slot != controller.currentSlot && !realm.isVacant)
          _realmChoice(
            controller,
            realm.slot,
            lockedReason: lockedSlots.contains(realm.slot)
                ? lockedReason
                : null,
          ),
    ],
  );
  if (target == null || !context.mounted) return;
  _amountSheet(
    context,
    title: '${titlePrefix ?? tr('menus.agents')} → ${realmName(target)}',
    max: max,
    treasury: controller.currentRealm.treasury,
    cost: cost,
    detail: detail,
    confirmLabel: confirmLabel,
    initial: initial,
    onSubmit: (amount) => onSubmit(target, amount),
  );
}

/// Slider + confirm, the touch replacement for the original's number
/// input (PROJECT_REQUIREMENTS "Sliders for numeric inputs").
class _AmountSlider extends StatefulWidget {
  const _AmountSlider({
    super.key,
    required this.title,
    required this.max,
    this.min = 0,
    this.treasury,
    this.cost,
    this.gain,
    this.detail,
    this.initial,
    this.divisions,
    this.allowZero = false,
    this.unit = '',
    this.confirmLabel,
    this.head,
    this.foot,
    required this.onSubmit,
  });

  final String title;

  /// The confirm button's text for the chosen amount, verb + amount
  /// ("70 Korn verkaufen").
  final String Function(int value)? confirmLabel;

  /// Localized suffix for the value in the header — the tax sheet's rate is
  /// a percentage ('130 %'), every other slider counts bare Taler or men.
  final String unit;
  final int max;
  final int min;

  /// The treasury the [cost] / [gain] line is set against.
  final int? treasury;

  /// What the chosen amount costs (null = no cost line for this value).
  final int? Function(int value)? cost;

  /// What the chosen amount brings in.
  final int Function(int value)? gain;

  /// Extra live caption under the result line (new strength, tax range).
  final String? Function(int value)? detail;

  /// Starting value (the slider default is the midpoint). Used by the tax
  /// sheet so it opens on the CURRENT rate — "the default is the current
  /// value" — and by the agent sliders, which start at 1 so a mission
  /// never spends half the treasury by accident.
  final double? initial;

  /// Fixed slider divisions (null = one per unit, capped at 1000). The tax
  /// sheet passes `(max - min) ~/ taxRateStep` so the rate snaps to whole
  /// steps.
  final int? divisions;

  /// Whether the zero value is a valid submission (tax rate 0% is legal;
  /// an amount of 0 is not).
  final bool allowZero;

  /// Between the title and the amount (the recruit sheet's troop class).
  final Widget? head;

  /// Above the buttons (the recruit sheet's troop name).
  final Widget? foot;

  final void Function(int) onSubmit;

  @override
  State<_AmountSlider> createState() => _AmountSliderState();
}

class _AmountSliderState extends State<_AmountSlider> {
  late double _value =
      widget.initial ?? (widget.max > 0 ? (widget.max / 2).ceilToDouble() : 0);
  late final TextEditingController _field = TextEditingController(
    text: '${_value.round()}',
  );

  int get _amount => _value.round();

  /// One −/+ tap: a slider division (tax steps) or one unit.
  int get _step => widget.divisions != null && widget.divisions! > 0
      ? ((widget.max - widget.min) / widget.divisions!).round()
      : 1;

  void _set(num value, {bool fromField = false}) {
    final v = value.clamp(widget.min, widget.max).toDouble();
    setState(() => _value = v);
    if (!fromField) _field.text = '${v.round()}';
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    final max = widget.max.toDouble();
    final min = widget.min.toDouble();
    final treasury = widget.treasury;
    final cost = widget.cost?.call(_amount);
    final gain = widget.gain?.call(_amount);
    final short = cost != null && treasury != null && cost > treasury
        ? cost - treasury
        : 0;
    final empty = !widget.allowZero && _amount == 0;
    final canSubmit = !empty && short == 0;
    final label = empty
        ? tr('uxm.chooseAmount')
        : short > 0
        ? tr('uxm.missing', {'amount': short})
        : widget.confirmLabel?.call(_amount) ?? tr('uxm.confirm');
    final detail = widget.detail?.call(_amount);
    // Quick picks only for plain amounts from 0 (not tax rates or the
    // guards' signed delta) with room for three distinct values.
    final quick = widget.min == 0 && widget.unit.isEmpty && widget.max >= 4;
    final outline = IconButton.styleFrom(
      side: BorderSide(color: pk.fuge),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    final result = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      fontFeatures: pkTabular,
      color: pk.leinen,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: theme.textTheme.titleLarge),
          if (widget.head != null) ...[
            const SizedBox(height: 12),
            widget.head!,
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.outlined(
                tooltip: tr('menus.amountLess'),
                style: outline,
                onPressed: _amount > widget.min
                    ? () => _set(_amount - _step)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _field,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.numberWithOptions(
                    signed: widget.min < 0,
                  ),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    fontFeatures: pkTabular,
                    color: pk.leinen,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    suffixText: widget.unit.trim().isEmpty
                        ? null
                        : widget.unit.trim(),
                  ),
                  onChanged: (text) {
                    final parsed = int.tryParse(text.trim());
                    if (parsed != null) _set(parsed, fromField: true);
                  },
                  onSubmitted: (_) => _field.text = '$_amount',
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(
                tooltip: tr('menus.amountMore'),
                style: outline,
                onPressed: _amount < widget.max
                    ? () => _set(_amount + _step)
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          Slider(
            value: _value.clamp(min, max),
            min: min,
            max: max <= min ? min + 1 : max,
            divisions:
                widget.divisions ??
                ((max - min) > 0 && (max - min) <= 1000
                    ? (max - min).round()
                    : null),
            onChanged: (v) => _set(v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Text(
                  '${widget.min}${widget.unit}',
                  style: theme.textTheme.bodySmall,
                ),
                const Spacer(),
                Text(
                  '${widget.max}${widget.unit}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (quick) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, share) in [
                  ('25${tr('menus.percentSuffix')}', 0.25),
                  ('50${tr('menus.percentSuffix')}', 0.5),
                  (tr('menus.amountAll'), 1.0),
                ])
                  // Marked only while the value is exactly that share.
                  ChoiceChip(
                    label: Text(label),
                    selected: _amount == (widget.max * share).ceil(),
                    onSelected: (_) => _set((widget.max * share).ceil()),
                  ),
              ],
            ),
          ],
          if (cost != null) ...[
            const SizedBox(height: 12),
            Text(
              treasury == null
                  ? tr('menus.costs', {'cost': cost})
                  : short > 0
                  ? tr('uxm.missing', {'amount': short})
                  : tr('uxm.costOf', {'cost': cost, 'treasury': treasury}),
              style: short > 0 ? result.copyWith(color: pk.zinnober) : result,
            ),
          ],
          if (gain != null) ...[
            const SizedBox(height: 12),
            Text(
              treasury == null
                  ? tr('menus.yields', {'amount': gain})
                  : tr('uxm.gainAfter', {
                      'gain': gain,
                      'after': treasury + gain,
                    }),
              style: result,
            ),
          ],
          if (detail != null) ...[
            SizedBox(height: cost == null && gain == null ? 12 : 4),
            Text(
              detail,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: pk.leinenMatt,
                fontFeatures: pkTabular,
              ),
            ),
          ],
          if (widget.foot != null) ...[
            const SizedBox(height: 12),
            widget.foot!,
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('menus.back')),
              ),
              FilledButton(
                key: const ValueKey('amount-confirm'),
                onPressed: canSubmit ? () => widget.onSubmit(_amount) : null,
                child: Text(label, textAlign: TextAlign.center),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
