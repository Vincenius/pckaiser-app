import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import 'menus.dart' show showTroopActions;

/// Tap-tile action sheet (PROJECT_REQUIREMENTS "Tap tile → action sheet"):
/// available builds with inline costs; confirmation before irreversible
/// actions (demolish). Tapping an unowned tile next to own territory shows
/// the build menu directly — the claim happens implicitly with the build.
Future<void> showTileActionSheet(
  BuildContext context,
  GameController controller,
  int x,
  int y,
) async {
  final state = controller.visibleState;
  final map = state.map;
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  final owner = map.ownerAt(x, y);
  final building = map.buildingAt(x, y);
  final terrain = map.terrainAt(x, y);

  final actions = <Widget>[];

  void toastError(gc.ActionException e) {
    if (context.mounted) {
      // Replace instead of queue, so repeated errors don't stack snackbars.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> run(gc.PlayerAction action, {bool undoable = true}) async {
    try {
      undoable
          ? await controller.applyUndoable(action)
          : await controller.applyIrreversible(action);
    } on gc.ActionException catch (e) {
      toastError(e);
    }
  }

  void act(
    String label,
    String cost,
    gc.PlayerAction action, {
    bool confirm = false,
  }) {
    actions.add(
      ListTile(
        title: Text(label),
        trailing: Text(cost),
        onTap: () async {
          Navigator.pop(context);
          if (confirm) {
            final sure = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('$label?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(tr('cancel')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(tr('game.ok')),
                  ),
                ],
              ),
            );
            if (sure != true) return;
          }
          await run(action);
        },
      ),
    );
  }

  final isLand = gc.Terrain.isLand(terrain);
  // The build menu: on own empty tiles directly, on unowned adjacent land
  // with an implicit claim (game_core claims as part of the build). Only
  // buildings the treasury can pay for are offered, and only while a
  // movement point is left (every build costs exactly 1).
  // A war side only fights while another realm's turn is paused.
  final paused = controller.warPauseActive;
  final hasMoves = !paused && realm.movementPoints >= 1;
  final expandable =
      owner == gc.World.niemand &&
      isLand &&
      hasMoves &&
      // The engine's own border test (claim-on-build rule).
      map.bordersSlot(x, y, slot);
  final buildable =
      owner == slot && building == gc.Building.none && isLand && hasMoves;
  final money = realm.treasury;

  // Build prices come straight from the engine's Building.cost table — the
  // menu only offers what the treasury can pay; the engine re-validates the
  // price on apply, so the two can never silently drift.
  int costOf(int b) => gc.Building.cost[b]!;

  // Classic: claiming land is a step (and a Zug) of its own.
  final classic = state.isClassic;
  if (classic && expandable) {
    act(
      tr('game.claimTile'),
      tr('game.claimTileCost'),
      gc.ClaimTile(slot: slot, x: x, y: y),
    );
  }
  if (buildable || (expandable && !classic)) {
    if (terrain == gc.Terrain.ebene && money >= costOf(gc.Building.kornfeld)) {
      act(
        buildingName(gc.Building.kornfeld),
        '${costOf(gc.Building.kornfeld)} T',
        gc.Build(slot: slot, x: x, y: y, building: gc.Building.kornfeld),
      );
    }
    if (gc.fieldFitsTerrain(state, gc.Building.weide, terrain) &&
        money >= costOf(gc.Building.weide)) {
      act(
        buildingName(gc.Building.weide),
        '${costOf(gc.Building.weide)} T',
        gc.Build(slot: slot, x: x, y: y, building: gc.Building.weide),
      );
    }
    if (money >= costOf(gc.Building.dorf)) {
      actions.add(
        ListTile(
          title: Text(buildingName(gc.Building.dorf)),
          trailing: Text('${costOf(gc.Building.dorf)} T'),
          onTap: () async {
            Navigator.pop(context);
            final name = await _askTownName(context);
            if (name == null || name.isEmpty) return;
            // Founding a Dorf rolls its starting population — randomized
            // actions clear the undo stack (PROJECT_REQUIREMENTS).
            await run(
              gc.Build(
                slot: slot,
                x: x,
                y: y,
                building: gc.Building.dorf,
                townName: name,
              ),
              undoable: false,
            );
          },
        ),
      );
    }
    if (money >= costOf(gc.Building.burg)) {
      act(
        buildingName(gc.Building.burg),
        '${costOf(gc.Building.burg)} T',
        gc.Build(slot: slot, x: x, y: y, building: gc.Building.burg),
      );
    }
    if (money >= costOf(gc.Building.palast)) {
      act(
        buildingName(gc.Building.palast),
        '${costOf(gc.Building.palast)} T',
        gc.Build(slot: slot, x: x, y: y, building: gc.Building.palast),
      );
    }
  }

  // Hafen: an unowned water tile next to own land.
  if (gc.Terrain.isWater(terrain) &&
      owner == gc.World.niemand &&
      hasMoves &&
      money >= costOf(gc.Building.hafen)) {
    act(
      buildingName(gc.Building.hafen),
      '${costOf(gc.Building.hafen)} T',
      gc.Build(slot: slot, x: x, y: y, building: gc.Building.hafen),
    );
  }

  // Colony ships: buy at an own Hafen, steer over water (1 Zug per
  // tile), colonize a free coastal tile into a Dorf.
  if (!paused && owner == slot && building == gc.Building.hafen) {
    actions.add(
      ListTile(
        leading: const Icon(Icons.sailing),
        title: Text(tr('game.buyShip')),
        trailing: Text('${gc.Building.shipCost} T'),
        subtitle: Text(
          !hasMoves
              ? tr('game.noMovesLeft')
              : money < gc.Building.shipCost
              ? tr('game.notEnoughTaler')
              : tr('game.buyShipHint'),
        ),
        enabled: hasMoves && money >= gc.Building.shipCost,
        onTap: () async {
          Navigator.pop(context);
          await run(gc.BuyShip(slot: slot, x: x, y: y));
        },
      ),
    );
  }

  // Own ship on the tapped tile: steer it. The voyage costs 1 Zug per
  // water tile of the shortest sea route (engine-validated).
  for (var i = 0; !paused && i < realm.ships.length; i++) {
    final ship = realm.ships[i];
    if (ship.x != x || ship.y != y) continue;
    final shipIndex = i;
    actions.add(
      ListTile(
        leading: const Icon(Icons.sailing),
        title: Text(tr('game.steerShip')),
        subtitle: Text(tr(
            classic ? 'game.steerShipHintClassic' : 'game.steerShipHint',
          )),
        enabled: hasMoves,
        onTap: () {
          Navigator.pop(context);
          controller.startTilePick(
            hint: tr('game.steerShipPickHint'),
            onPick: (px, py) =>
                _steerShip(context, controller, slot, shipIndex, px, py),
          );
        },
      ),
    );
  }

  // Free land tile next to one of the own ships: found the colony.
  if (!paused &&
      owner == gc.World.niemand &&
      isLand &&
      building == gc.Building.none) {
    final shipIndex = realm.ships.indexWhere(
      (s) => (s.x - x).abs() + (s.y - y).abs() == 1,
    );
    if (shipIndex >= 0) {
      actions.add(
        ListTile(
          leading: const Icon(Icons.flag),
          title: Text(tr(classic ? 'game.colonizeClassic' : 'game.colonize')),
          subtitle: Text(
            !hasMoves
                ? tr('game.noMovesLeft')
                : tr(
                    classic ? 'game.colonizeHintClassic' : 'game.colonizeHint',
                  ),
          ),
          enabled: hasMoves,
          onTap: () async {
            Navigator.pop(context);
            final name = await _askColonyName(context, state);
            if (name == null) return;
            // Founding rolls the starting population — randomized
            // actions clear the undo stack (PROJECT_REQUIREMENTS).
            await run(
              gc.ColonizeShip(
                slot: slot,
                shipIndex: shipIndex,
                x: x,
                y: y,
                townName: name,
              ),
              undoable: false,
            );
          },
        ),
      );
    }
  }
  if (!paused &&
      owner == slot &&
      building != gc.Building.none &&
      building != gc.Building.dorf &&
      building != gc.Building.markt &&
      building != gc.Building.stadt &&
      // The engine's rule: the modern royal seat stays.
      (state.isClassic ||
          x != state.realm(slot).capitalX ||
          y != state.realm(slot).capitalY)) {
    act(
      tr('demolish'),
      '${gc.demolishCost} T',
      gc.Demolish(slot: slot, x: x, y: y),
      confirm: true,
    );
  }

  // Armies standing on the tapped tile: info & edit sheet.
  if (owner == slot) {
    for (var i = 0; i < realm.troops.length; i++) {
      final troop = realm.troops[i];
      if (troop.x != x || troop.y != y) continue;
      actions.add(
        ListTile(
          leading: const Icon(Icons.groups_2),
          title: Text(
            tr('game.troopTileTitle', {
              'name': troop.name,
              'men': troop.men,
            }),
          ),
          subtitle: Text(tr('game.troopTileSubtitle')),
          onTap: () {
            Navigator.pop(context);
            showTroopActions(context, controller, i);
          },
        ),
      );
    }
  }

  // Spied enemy units on this tile (newest military intel per target):
  // a snapshot from the spy year, matching the map's ghost badges.
  final newestIntel = <int, gc.IntelReport>{};
  for (final report in realm.intelReports) {
    if (report.values.containsKey('unitCount')) {
      newestIntel[report.targetSlot] = report; // reports are in order
    }
  }
  for (final report in newestIntel.values) {
    final units = report.values['unitCount'] ?? 0;
    for (var i = 0; i < units; i++) {
      if (report.values['unit${i}X'] != x || report.values['unit${i}Y'] != y) {
        continue;
      }
      final men = report.values['unit${i}Men'];
      final cls = report.values['unit${i}Class'] ?? 0;
      actions.add(
        ListTile(
          leading: const Icon(Icons.visibility),
          title: Text(
            tr('game.spiedArmyTitle', {
              'realm': realmName(report.targetSlot),
            }),
          ),
          subtitle: Text(
            tr('game.spiedArmySubtitle', {
              'men': men ?? '?',
              'troopClass': troopClassName(cls),
              'year': report.year,
            }),
          ),
        ),
      );
    }
  }

  final ownerLine = realmName(owner);
  final town = owner != gc.World.niemand
      ? state.realm(owner).towns.where((t) => t.x == x && t.y == y).toList()
      : const <gc.Town>[];

  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              '(${x + 1}, ${y + 1}) — ${terrain == gc.Terrain.ebene
                  ? tr('game.terrainPlain')
                  : terrain == gc.Terrain.berg
                  ? tr('game.terrainMountain')
                  : tr('game.terrainWater')}'
              '${building == gc.Building.none ? '' : ' — ${buildingName(building)}'}'
              // A war-plundered field lies fallow until it recovers
              // (engine rule 2026-07-19).
              '${state.map.isDevastatedAt(x, y, state.year) ? tr('game.devastatedUntil', {'year': state.map.devastatedUntil[state.map.index(x, y)]}) : ''}',
            ),
            subtitle: Text(
              town.isNotEmpty ? '$ownerLine — ${town.first.name}' : ownerLine,
            ),
            trailing: Text(
              tr('game.tileHeaderTrailing', {
                'treasury': realm.treasury,
                'moves': realm.movementPoints,
              }),
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          const Divider(height: 1),
          if (actions.isEmpty)
            ListTile(
              title: Text(
                !hasMoves
                    ? tr('game.noMovesLeft')
                    : (buildable || expandable) && money < 100
                    ? tr('game.notEnoughTaler')
                    : tr('game.noActionHere'),
              ),
            ),
          ...actions,
        ],
      ),
    ),
  );
}

/// Batch-cultivation sheet for a map box selection (long-press + drag):
/// the same bottom sheet as the single-tile tap, offering Kornfeld/Weide
/// with the engine-planned build count and total price
/// (`planFieldCultivation` — the plan is exactly what dispatching builds).
/// Returns true when a batch was dispatched (the caller then leaves the
/// selection mode); dismissing keeps the selection alive for resizing.
Future<bool> showFieldBatchSheet(
  BuildContext context,
  GameController controller,
  Set<int> selectedFields,
) async {
  final realm = controller.currentRealm;
  final slot = controller.currentSlot;
  List<({int x, int y})> planFor(int building) => gc.planFieldCultivation(
        controller.state,
        slot,
        selectedFields,
        building,
      );
  final plans = {
    for (final b in [gc.Building.kornfeld, gc.Building.weide])
      b: planFor(b),
  };
  var built = false;

  if (!context.mounted) return false;
  await showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              tr('game.fieldSheetTitle', {'count': selectedFields.length}),
            ),
            trailing: Text(
              tr('game.tileHeaderTrailing', {
                'treasury': realm.treasury,
                'moves': realm.movementPoints,
              }),
              textAlign: TextAlign.right,
              style: Theme.of(sheetContext).textTheme.labelMedium,
            ),
          ),
          const Divider(height: 1),
          // Same fallback wording as the single-tile sheet.
          if (plans.values.every((p) => p.isEmpty))
            ListTile(
              title: Text(
                realm.movementPoints < 1
                    ? tr('game.noMovesLeft')
                    : realm.treasury < 100
                    ? tr('game.notEnoughTaler')
                    : tr('game.noActionHere'),
              ),
            ),
          for (final MapEntry(key: building, value: plan) in plans.entries)
            if (plan.isNotEmpty)
              ListTile(
                title: Text('${buildingName(building)} ×${plan.length}'),
                trailing:
                    Text('${plan.length * gc.Building.cost[building]!} T'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  built = true;
                  try {
                    await controller.applyUndoable(
                      gc.BuildFields(
                        slot: slot,
                        building: building,
                        tiles: plan,
                      ),
                    );
                  } on gc.ActionException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  }
                },
              ),
        ],
      ),
    ),
  );
  return built;
}

/// Tile-pick handler for "Schiff steuern": a water target sails the ship
/// there; a FREE land target colonizes it in one flow — the ship sails to
/// the nearest water tile beside the target and founds the Dorf (the
/// separate "move, then tap the coast" dance is no longer needed).
/// Returns false to keep the pick active on an invalid target.
Future<bool> _steerShip(
  BuildContext context,
  GameController controller,
  int slot,
  int shipIndex,
  int x,
  int y,
) async {
  void toast(String message) {
    if (context.mounted) {
      // Replace instead of queue, so repeated errors don't stack snackbars.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final map = controller.visibleState.map;
  if (map.isWaterAt(x, y)) {
    try {
      await controller.applyUndoable(
        gc.MoveShip(slot: slot, shipIndex: shipIndex, x: x, y: y),
      );
      return true;
    } on gc.ActionException catch (e) {
      toast(e.message);
      return false;
    }
  }

  if (map.ownerAt(x, y) != gc.World.niemand ||
      map.buildingAt(x, y) != gc.Building.none) {
    toast(tr('game.shipsWaterOnly'));
    return false;
  }

  final realm = controller.currentRealm;
  final ship = realm.ships[shipIndex];
  // Nearest water tile orthogonally beside the colony site.
  var distance = -1;
  var anchorX = 0;
  var anchorY = 0;
  for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
    final wx = x + dx;
    final wy = y + dy;
    if (!map.inBounds(wx, wy) || !map.isWaterAt(wx, wy)) continue;
    final d = map.waterPathLength(ship.x, ship.y, wx, wy);
    if (d >= 0 && (distance < 0 || d < distance)) {
      distance = d;
      anchorX = wx;
      anchorY = wy;
    }
  }
  if (distance < 0) {
    toast(tr('game.notReachableBySea'));
    return false;
  }
  final needed = distance + 1; // the voyage plus the founding Zug
  if (realm.movementPoints < needed) {
    toast(tr('game.voyageCostsMoves', {'moves': needed}));
    return false;
  }

  // Accept the pick; name dialog and founding continue asynchronously.
  () async {
    final name = await _askColonyName(context, controller.state);
    if (name == null) return;
    try {
      if (distance > 0) {
        await controller.applyIrreversible(
          gc.MoveShip(slot: slot, shipIndex: shipIndex, x: anchorX, y: anchorY),
        );
      }
      // Founding rolls the starting population — randomized actions
      // clear the undo stack (PROJECT_REQUIREMENTS).
      await controller.applyIrreversible(
        gc.ColonizeShip(
          slot: slot,
          shipIndex: shipIndex,
          x: x,
          y: y,
          townName: name,
        ),
      );
    } on gc.ActionException catch (e) {
      toast(e.message);
    }
  }();
  return true;
}

/// Name of the village a colony ship founds, null when cancelled. Classic
/// colonies are bare land and need none.
Future<String?> _askColonyName(
  BuildContext context,
  gc.GameState state,
) async {
  if (state.isClassic) return '';
  final name = await _askTownName(context);
  return name == null || name.isEmpty ? null : name;
}

Future<String?> _askTownName(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('game.askTownName')),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: gc.maxNameLength,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(tr('game.ok')),
        ),
      ],
    ),
  );
}
