import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../game/map_game.dart';
import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../l10n/tile_labels.dart';
import '../state/game_controller.dart';
import 'confirm_dialog.dart';
import 'menu_sheet.dart';
import 'menus.dart' show showTroopActions;
import 'toast_stack.dart' show showGameToast;

/// Icon of a build option in the tile sheet.
IconData _buildingIcon(int building) => switch (building) {
  gc.Building.kornfeld => Icons.grass,
  gc.Building.weide => Icons.pets,
  gc.Building.dorf => Icons.cottage_outlined,
  gc.Building.burg => Icons.castle_outlined,
  gc.Building.palast => Icons.account_balance_outlined,
  gc.Building.hafen => Icons.anchor,
  _ => Icons.construction,
};

/// Tap-tile action sheet (PROJECT_REQUIREMENTS "Tap tile → action sheet"):
/// the head names the tile, its owner and coordinate; below the available
/// builds with price and Zug cost, then what else the tile offers.
/// Tapping an unowned tile next to own territory shows the build menu
/// directly — the claim happens implicitly with the build.
Future<void> showTileActionSheet(
  BuildContext context,
  GameController controller,
  int x,
  int y, {
  MapGame? mapGame,
}) async {
  final state = controller.visibleState;
  final map = state.map;
  final slot = controller.currentSlot;
  final realm = controller.currentRealm;
  final owner = map.ownerAt(x, y);
  final building = map.buildingAt(x, y);
  final terrain = map.terrainAt(x, y);

  final builds = <Widget>[];
  final actions = <Widget>[];

  Future<void> run(gc.PlayerAction action, {bool undoable = true}) async {
    try {
      undoable
          ? await controller.applyUndoable(action)
          : await controller.applyIrreversible(action);
    } on gc.ActionException catch (e) {
      if (context.mounted) showGameToast(context, e.message);
    }
  }

  final isLand = gc.Terrain.isLand(terrain);
  // The build menu: on own empty tiles directly, on unowned adjacent land
  // with an implicit claim (game_core claims as part of the build). Every
  // build costs exactly 1 movement point. What the treasury or the Züge
  // cannot pay for stays listed, locked with the reason, so the player
  // still sees what the tile could take.
  // A war side only fights while another realm's turn is paused.
  final paused = controller.warPauseActive;
  final hasMoves = !paused && realm.movementPoints >= 1;
  final expandable =
      !paused &&
      owner == gc.World.niemand &&
      isLand &&
      // The engine's own border test (claim-on-build rule).
      map.bordersSlot(x, y, slot);
  final buildable =
      !paused && owner == slot && building == gc.Building.none && isLand;
  // The engine's own Hafen anchoring rule, so the menu never offers a
  // harbor the engine refuses.
  final hafenSite =
      !paused &&
      gc.Terrain.isWater(terrain) &&
      gc.hafenSiteAnchored(state, slot, x, y);
  final money = realm.treasury;

  // Build prices come straight from the engine's Building.cost table; the
  // engine re-validates the price on apply, so the two can never drift.
  int costOf(int b) => gc.Building.cost[b]!;

  // Why the player cannot afford an option right now; null = they can.
  String? blocker(int cost) => !hasMoves
      ? tr('game.noMovesShort')
      : money < cost
      ? tr('uxm.missing', {'amount': cost - money})
      : null;

  void buildOption(int b, Future<void> Function() onBuild) {
    final reason = blocker(costOf(b));
    builds.add(
      Builder(
        builder: (sheetContext) => MenuRow(
          icon: _buildingIcon(b),
          title: buildingName(b),
          subtitle: tr('uxm.oneMove'),
          value: tr('uxm.taler', {'n': costOf(b)}),
          disabledReason: reason,
          chevron: false,
          onTap: () async {
            Navigator.pop(sheetContext);
            await onBuild();
          },
        ),
      ),
    );
  }

  Future<void> Function() build(int b) =>
      () => run(gc.Build(slot: slot, x: x, y: y, building: b));

  // Classic: claiming land is a step (and a Zug) of its own.
  final classic = state.isClassic;
  if (classic && expandable) {
    builds.add(
      Builder(
        builder: (sheetContext) => MenuRow(
          icon: Icons.flag_outlined,
          title: tr('game.claimTile'),
          subtitle: tr('game.claimTileCost'),
          disabledReason: hasMoves ? null : tr('game.noMovesShort'),
          chevron: false,
          onTap: () async {
            Navigator.pop(sheetContext);
            await run(gc.ClaimTile(slot: slot, x: x, y: y));
          },
        ),
      ),
    );
  }
  if (buildable || (expandable && !classic)) {
    for (final field in [gc.Building.kornfeld, gc.Building.weide]) {
      if (!gc.fieldFitsTerrain(state, field, terrain)) continue;
      buildOption(field, build(field));
    }
    buildOption(gc.Building.dorf, () async {
      final name = await _askTownName(context, _suggestTownName(state, slot));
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
    });
    buildOption(gc.Building.burg, build(gc.Building.burg));
    buildOption(gc.Building.palast, build(gc.Building.palast));
  }

  if (hafenSite) {
    buildOption(gc.Building.hafen, build(gc.Building.hafen));
  }

  // Colony ships: buy at an own Hafen, steer over water (1 Zug per
  // tile), colonize a free coastal tile into a Dorf.
  if (!paused && owner == slot && building == gc.Building.hafen) {
    actions.add(
      Builder(
        builder: (sheetContext) => MenuRow(
          icon: Icons.sailing,
          title: tr('game.buyShip'),
          subtitle: tr('game.buyShipHint'),
          value: tr('uxm.taler', {'n': gc.Building.shipCost}),
          disabledReason: !hasMoves
              ? tr('game.noMovesShort')
              : money < gc.Building.shipCost
              ? tr('uxm.missing', {'amount': gc.Building.shipCost - money})
              : null,
          chevron: false,
          onTap: () async {
            Navigator.pop(sheetContext);
            await run(gc.BuyShip(slot: slot, x: x, y: y));
          },
        ),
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
      Builder(
        builder: (sheetContext) => MenuRow(
          icon: Icons.sailing,
          title: tr('game.steerShip'),
          subtitle: tr(
            classic ? 'game.steerShipHintClassic' : 'game.steerShipHint',
          ),
          disabledReason: hasMoves ? null : tr('game.noMovesShort'),
          onTap: () {
            Navigator.pop(sheetContext);
            controller.startTilePick(
              hint: tr('game.steerShipPickHint'),
              onPick: (px, py) =>
                  _steerShip(context, controller, slot, shipIndex, px, py),
            );
          },
        ),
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
        Builder(
          builder: (sheetContext) => MenuRow(
            icon: Icons.flag,
            title: tr(classic ? 'game.colonizeClassic' : 'game.colonize'),
            subtitle: tr(
              classic ? 'game.colonizeHintClassic' : 'game.colonizeHint',
            ),
            disabledReason: hasMoves ? null : tr('game.noMovesShort'),
            onTap: () async {
              Navigator.pop(sheetContext);
              final name = await _askColonyName(context, state, slot);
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
    actions.add(
      Builder(
        builder: (sheetContext) => MenuRow(
          icon: Icons.construction,
          title: tr('demolish'),
          value: tr('uxm.taler', {'n': gc.demolishCost}),
          chevron: false,
          onTap: () async {
            Navigator.pop(sheetContext);
            final sure = await confirmAction(
              context,
              title: tr('uxm.demolishTitle', {
                'building': buildingName(building),
              }),
              body: tr('uxm.demolishBody', {'cost': gc.demolishCost}),
              confirmLabel: tr('uxm.demolish'),
            );
            if (!sure) return;
            await run(gc.Demolish(slot: slot, x: x, y: y));
          },
        ),
      ),
    );
  }

  // Armies standing on the tapped tile: info & edit sheet.
  if (owner == slot) {
    for (var i = 0; i < realm.troops.length; i++) {
      final troop = realm.troops[i];
      if (troop.x != x || troop.y != y) continue;
      actions.add(
        Builder(
          builder: (sheetContext) => MenuRow(
            icon: Icons.groups_2,
            title: tr('game.troopTileTitle', {
              'name': troop.name,
              'men': troop.men,
            }),
            subtitle: tr('game.troopTileSubtitle'),
            onTap: () {
              Navigator.pop(sheetContext);
              showTroopActions(context, controller, i);
            },
          ),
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
        MenuRow(
          icon: Icons.visibility,
          title: tr('game.spiedArmyTitle', {
            'realm': realmName(report.targetSlot),
          }),
          subtitle: tr('game.spiedArmySubtitle', {
            'men': men ?? '?',
            'troopClass': troopClassName(cls),
            'year': report.year,
          }),
        ),
      );
    }
  }

  // Own coast: the Hafen is built on the water tile, not on this one.
  final coastHint =
      owner == slot &&
      isLand &&
      map
          .neighborsOf(x, y)
          .any(
            (n) =>
                map.isWaterAt(n.$1, n.$2) &&
                gc.hafenSiteAnchored(state, slot, n.$1, n.$2),
          );

  final ownerLine = owner == gc.World.niemand
      ? tr('uxm.noOwner')
      : realmName(owner);
  final town = owner != gc.World.niemand
      ? state.realm(owner).towns.where((t) => t.x == x && t.y == y).toList()
      : const <gc.Town>[];

  final tileTitle = tileTitleOf(state, x, y);
  // Owner and coordinate instead of the treasury and Züge the HUD shows;
  // own settlements add their size.
  var tileSubtitle = tr('uxm.tileHead', {
    'owner': ownerLine,
    'coords': tileCoords(x, y),
  });
  if (town.isNotEmpty && owner == slot) {
    tileSubtitle +=
        ' · ${tr('game.townPopulation', {'pop': town.first.population})}'
        ' · ${tr('game.townQuarters', {'garrison': town.first.garrison, 'cap': town.first.troopCapacity})}';
  }

  // The concrete reason when the tile offers nothing at all.
  String fallbackReason() {
    if (paused) return tr('game.noMovesLeft');
    if (owner == gc.World.niemand) {
      return tr(isLand ? 'game.notBordering' : 'game.hafenNeedsLand');
    }
    if (owner != slot) return tr('game.foreignTile', {'realm': ownerLine});
    if (!hasMoves) return tr('game.noMovesLeft');
    return tr('game.noActionHere');
  }

  if (!context.mounted) return;
  // Mark the tapped tile while its sheet is open. Not via selectedTile:
  // that ring means "selected army" in the war preparation.
  final mark = {map.index(x, y)};
  final previousHighlight = mapGame?.highlightTiles;
  mapGame?.highlightTiles = mark;
  await showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title:
          '$tileTitle'
          // A war-plundered field lies fallow until it recovers
          // (engine rule 2026-07-19).
          '${state.map.isDevastatedAt(x, y, state.year) ? tr('game.devastatedUntil', {'year': state.map.devastatedUntil[state.map.index(x, y)]}) : ''}',
      titleIsName: false,
      subtitle: tileSubtitle,
      children: [
        // Not tappable, no ripple: nothing to do here.
        if (builds.isEmpty && actions.isEmpty)
          MenuEmptyState(icon: Icons.block, text: fallbackReason()),
        if (builds.isNotEmpty) ...[
          MenuGroupHeader(tr('uxm.groupBuild')),
          ...builds,
        ],
        if (actions.isNotEmpty) ...[
          if (builds.isNotEmpty) MenuGroupHeader(tr('uxm.groupHere')),
          ...actions,
        ],
        if (coastHint)
          MenuEmptyState(icon: Icons.anchor, text: tr('game.hafenCoastHint')),
      ],
    ),
  );
  if (mapGame != null && identical(mapGame.highlightTiles, mark)) {
    mapGame.highlightTiles = previousHighlight!;
  }
}

/// Batch-cultivation sheet for a map box selection (long-press + drag):
/// the same bottom sheet as the single-tile tap, offering Kornfeld/Weide
/// with the engine-planned build count, its Züge and total price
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
  List<({int x, int y})> planFor(int building) =>
      gc.planFieldCultivation(controller.state, slot, selectedFields, building);
  final plans = {
    for (final b in [gc.Building.kornfeld, gc.Building.weide]) b: planFor(b),
  };
  // The cheapest field that fits a selected tile's terrain: a Weide-only
  // box (Berg) needs the Weide's price, not the cheaper Kornfeld's.
  final state = controller.state;
  int? cheapest;
  for (final b in plans.keys) {
    final fits = selectedFields.any(
      (i) => gc.fieldFitsTerrain(state, b, state.map.terrain[i]),
    );
    final cost = gc.Building.cost[b]!;
    if (fits && (cheapest == null || cost < cheapest)) cheapest = cost;
  }
  var built = false;

  if (!context.mounted) return false;
  await showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('game.fieldSheetTitle', {'count': selectedFields.length}),
      titleIsName: false,
      children: [
        // Same fallback wording as the single-tile sheet.
        if (plans.values.every((p) => p.isEmpty))
          MenuEmptyState(
            icon: Icons.block,
            text: realm.movementPoints < 1
                ? tr('game.noMovesLeft')
                : cheapest != null && realm.treasury < cheapest
                ? tr('game.notEnoughTaler')
                : tr('game.noActionHere'),
          ),
        for (final MapEntry(key: building, value: plan) in plans.entries)
          if (plan.isNotEmpty)
            MenuRow(
              icon: _buildingIcon(building),
              title: '${buildingName(building)} ×${plan.length}',
              subtitle: tr('uxm.moves', {'n': plan.length}),
              value: tr('uxm.taler', {
                'n': plan.length * gc.Building.cost[building]!,
              }),
              chevron: false,
              onTap: () async {
                Navigator.pop(sheetContext);
                built = true;
                try {
                  await controller.applyUndoable(
                    gc.BuildFields(slot: slot, building: building, tiles: plan),
                  );
                } on gc.ActionException catch (e) {
                  if (context.mounted) showGameToast(context, e.message);
                }
              },
            ),
      ],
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
    if (context.mounted) showGameToast(context, message);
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
    final name = await _askColonyName(context, controller.visibleState, slot);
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
  int slot,
) async {
  if (state.isClassic) return '';
  final name = await _askTownName(context, _suggestTownName(state, slot));
  return name == null || name.isEmpty ? null : name;
}

/// A [gc.cityNames] entry no town carries yet, so the name dialog opens
/// with a usable default (the engine refuses a nameless Dorf). Starts at
/// the realm's slot so neighbours get different suggestions; empty once
/// every name is taken.
String _suggestTownName(gc.GameState state, int slot) {
  final used = {
    for (final realm in state.realms)
      for (final town in realm.towns) town.name,
  };
  final names = gc.cityNames;
  for (var i = 0; i < names.length; i++) {
    final name = names[(slot + i) % names.length];
    if (!used.contains(name)) return name;
  }
  return '';
}

Future<String?> _askTownName(BuildContext context, String suggestion) {
  final controller = TextEditingController(text: suggestion)
    // Pre-selected, so typing replaces the suggestion.
    ..selection = TextSelection(baseOffset: 0, extentOffset: suggestion.length);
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
        // A Dorf needs a name: OK stays disabled while the field is blank.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, value.text.trim()),
            child: Text(tr('uxm.foundVillage')),
          ),
        ),
      ],
    ),
  );
}
