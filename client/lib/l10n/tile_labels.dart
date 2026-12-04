/// Readable names for map tiles — ONE place for the tile sheet header and
/// the war reports, so both describe a field the same way ("Grinz (Dorf)",
/// "Weide (Ebene)", "Freies Feld (Ebene)"). Callers pass the viewer's
/// filtered state (`visibleStateFor`), so nothing hidden leaks into a label.
library;

import 'package:game_core/game_core.dart' as gc;

import 'labels.dart';
import 'strings.dart' show tr;

String terrainName(int terrain) => terrain == gc.Terrain.ebene
    ? tr('game.terrainPlain')
    : terrain == gc.Terrain.berg
    ? tr('game.terrainMountain')
    : tr('game.terrainWater');

/// The settlement on the tile, if one stands there in [state].
gc.Town? townOnTile(gc.GameState state, int x, int y) {
  if (!state.map.inBounds(x, y)) return null;
  final owner = state.map.ownerAt(x, y);
  if (owner == gc.World.niemand || owner > state.realms.length) return null;
  return state.realm(owner).townAt(x, y);
}

/// Tile sheet header: what stands on the tile and on which terrain.
String tileTitleOf(gc.GameState state, int x, int y) {
  final map = state.map;
  final terrain = map.terrainAt(x, y);
  final building = map.buildingAt(x, y);
  final isLand = gc.Terrain.isLand(terrain);
  final town = townOnTile(state, x, y);
  if (town != null) return '${town.name} (${buildingName(building)})';
  if (building != gc.Building.none) {
    return isLand
        ? '${buildingName(building)} (${terrainName(terrain)})'
        : buildingName(building);
  }
  if (!isLand) return terrainName(terrain);
  return tr(
    map.ownerAt(x, y) == gc.World.niemand ? 'game.freeTile' : 'game.emptyTile',
    {'terrain': terrainName(terrain)},
  );
}

/// Running-text place for reports: the town's name, else what the tile is
/// and whose ("Weide von Böhmen", "Berg von Mähren"), else a free tile.
String tilePlace(gc.GameState state, int x, int y) {
  if (!state.map.inBounds(x, y)) return tileCoords(x, y);
  final town = townOnTile(state, x, y);
  if (town != null) return town.name;
  final map = state.map;
  final terrain = map.terrainAt(x, y);
  final building = map.buildingAt(x, y);
  final owner = map.ownerAt(x, y);
  final tile = building != gc.Building.none
      ? buildingName(building)
      : terrainName(terrain);
  if (owner == gc.World.niemand) {
    return gc.Terrain.isLand(terrain) && building == gc.Building.none
        ? tr('game.freeTile', {'terrain': tile})
        : tile;
  }
  return tr('war.tileOf', {'tile': tile, 'realm': realmName(owner)});
}

/// Towns farther than this (in tiles) are not "near" a field.
const double nearTownTiles = 5;

/// Where a field is, for lists (troops, march targets, battles): the town
/// on it, else `bei <nearest town>` within [nearTownTiles], else
/// [tilePlace]. Players think in places, not grid coordinates (design
/// 2026-12-04). Pass the viewer's filtered state.
String tileLocation(gc.GameState state, int x, int y) {
  if (!state.map.inBounds(x, y)) return tileCoords(x, y);
  final here = townOnTile(state, x, y);
  if (here != null) return here.name;
  gc.Town? nearest;
  var best = nearTownTiles * nearTownTiles;
  for (final realm in state.realms) {
    for (final town in realm.towns) {
      final dx = town.x - x, dy = town.y - y;
      final d = (dx * dx + dy * dy).toDouble();
      if (d <= best) {
        best = d;
        nearest = town;
      }
    }
  }
  return nearest != null
      ? tr('game.nearTown', {'town': nearest.name})
      : tilePlace(state, x, y);
}

/// The 1-based coordinates the map grid shows, e.g. "(31, 12)".
String tileCoords(int x, int y) => '(${x + 1}, ${y + 1})';
