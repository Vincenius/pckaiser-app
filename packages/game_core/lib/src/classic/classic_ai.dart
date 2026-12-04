import '../actions/player_action.dart';
import '../ai/ai_tuning.dart';
import '../ai/place_names.dart';
import '../data/tables.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/game_state.dart';
import '../state/realm.dart';

/// Build loop of the classic AI (ORIGINAL_GAME.md §20.4): the first matching
/// tile of a map scan, land claimed and built on in separate steps. Null =
/// boxed in, which raises the war flag. FROZEN, see classic_rules.dart.
PlayerAction? pickClassicBuildAction(
    GameState state, Realm realm, Rng rng, AiTuning tuning) {
  final map = state.map;
  final slot = realm.slot;

  (int, int)? scan(bool Function(int x, int y) test) {
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (test(x, y)) return (x, y);
      }
    }
    return null;
  }

  bool bare(int x, int y) =>
      map.ownerAt(x, y) == slot &&
      map.buildingAt(x, y) == Building.none &&
      map.isLandAt(x, y);

  int fieldFor(int x, int y) =>
      map.terrainAt(x, y) == Terrain.berg ? Building.weide : Building.kornfeld;

  ClaimTile? claim() {
    final spot = scan((x, y) =>
        map.ownerAt(x, y) == World.niemand &&
        map.isLandAt(x, y) &&
        map.bordersSlot(x, y, slot));
    return spot == null ? null : ClaimTile(slot: slot, x: spot.$1, y: spot.$2);
  }

  Build? build(int building, (int, int)? spot) => spot == null
      ? null
      : Build(
          slot: slot,
          x: spot.$1,
          y: spot.$2,
          building: building,
          townName: building == Building.dorf
              ? freePlaceName(state, rng.nextInt(placeNames.length))
              : null,
        );

  if (realm.tileCount[Building.kornfeld] * 9 <
      realm.population * tuning.foodFactor) {
    final field = scan((x, y) =>
        bare(x, y) && realm.treasury >= Building.cost[fieldFor(x, y)]!);
    if (field != null) return build(fieldFor(field.$1, field.$2), field);
    final land = claim();
    if (land != null) return land;
  }
  // Before the Dorf, which would always take the tile (§20.4 lists them in
  // the other order, but then no AI ever raised a castle).
  for (final building in const [Building.burg, Building.palast]) {
    if (realm.treasury >= Building.cost[building]! &&
        rng.nextInt(tuning.burgChance) == 0) {
      final spot = build(building, scan(bare));
      if (spot != null) return spot;
    }
  }
  if (realm.treasury >= Building.cost[Building.dorf]!) {
    final dorf = build(Building.dorf, scan(bare));
    if (dorf != null) return dorf;
  }
  if (realm.treasury >= Building.cost[Building.hafen]!) {
    final hafen = build(
        Building.hafen,
        scan((x, y) =>
            map.isWaterAt(x, y) &&
            map.ownerAt(x, y) == World.niemand &&
            map.bordersSlot(x, y, slot)));
    if (hafen != null) return hafen;
  }
  return claim();
}
