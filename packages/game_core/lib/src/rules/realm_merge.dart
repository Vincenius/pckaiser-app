import '../rng/rng.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import 'dynasty.dart' show moveHouse;
import 'population.dart' show cutGarrisonTroops;
import 'titles.dart' show baseTitleClass;
import 'troops.dart' show disbandJanissaries;

/// "Reiche zusammenlegen" (§6.2): merge slot [sourceSlot] into
/// [targetSlot] — both under the same control (the same player, even across
/// different heirs of the dynasty; see [mergeableSlots]). Free; the only gate
/// is that the source owns ≥ 1 tile (validated by the caller).
///
/// Population, harvests, all map tiles, towns, troops and the dynasty
/// members move to the target; the target's popularity becomes the
/// population-weighted average (plain 50 if it had no population); the
/// source slot is vacated with its stat left at 60. The target gets a
/// one-off movement bonus `baseTitleClass(source) + random(6)`.
/// [INTERPRETATION: the treasury moves too — the spec lists "Reichtümer"
/// only implicitly.]
void mergeRealms(GameState state, int targetSlot, int sourceSlot, Rng rng,
    List<GameEvent> events, {bool emitEvent = true}) {
  final target = state.realm(targetSlot);
  final source = state.realm(sourceSlot);

  // §18.4 rework: the Ottoman guard serves the house it was installed
  // for — it disbands instead of marching into the absorbing realm. Must
  // run BEFORE the towns move: the garrison release walks source.towns.
  disbandJanissaries(state, sourceSlot, events);

  // Popularity: population-weighted average.
  if (target.population > 0) {
    final total = target.population + source.population;
    target.popularity = total == 0
        ? target.popularity
        : ((target.popularity * target.population +
                    source.popularity * source.population) /
                total)
            .round();
  } else {
    target.popularity = 50;
  }
  source.popularity = 60;

  // Map tiles.
  final map = state.map;
  for (var i = 0; i < map.terrain.length; i++) {
    if (map.owner[i] == sourceSlot) map.owner[i] = targetSlot;
  }
  for (var b = 0; b < source.tileCount.length; b++) {
    target.tileCount[b] += source.tileCount[b];
    source.tileCount[b] = 0;
  }

  // Towns, troops, ships, intel, pending trade-ship returns, sums, money,
  // stocks.
  target.towns.addAll(source.towns);
  source.towns.clear();
  target.troops.addAll(source.troops);
  source.troops.clear();
  target.ships.addAll(source.ships);
  source.ships.clear();
  target.intelReports.addAll(source.intelReports);
  source.intelReports.clear();
  // Trade ships still at sea must follow the ruler — the vacated source
  // never takes another turn, so its outstanding voyages would otherwise
  // never be credited (the staked Taler lost). The target resolves any
  // due voyage at its next turn-start (_resolveShipReturns).
  target.pendingShipReturns.addAll(source.pendingShipReturns);
  source.pendingShipReturns.clear();
  // An open troop gift comes back to the merged realm.
  for (final d in state.pendingDecisions) {
    if (d.type == 'troopTransfer' && d.payload['sourceSlot'] == sourceSlot) {
      d.payload['sourceSlot'] = targetSlot;
    }
  }
  target.population += source.population;
  target.troopCapacity += source.troopCapacity;
  target.grainHarvest += source.grainHarvest;
  target.livestockHarvest += source.livestockHarvest;
  target.treasury += source.treasury;
  source.population = 0;
  source.troopCapacity = 0;
  source.grainHarvest = 0;
  source.livestockHarvest = 0;
  source.treasury = 0;

  // Dynasty members move to the target's dynasty.
  final sourceDynasty = state.dynasty(sourceSlot);
  moveHouse(state, sourceSlot, targetSlot, events);

  // One-off movement bonus by RANK — the original's raw titleClass byte
  // gave a female ruler's realm 12 extra Züge (fixed 2026-12-03). Then
  // vacate the source slot. The vacated slot is no longer a human
  // seat — a captured-then-merged slot would otherwise keep counting as a
  // human player (handoffs, decision routing) forever.
  target.bonusMovementPoints +=
      source.bonusMovementPoints +
          baseTitleClass(source.titleClass) +
          rng.nextInt(6);
  source.bonusMovementPoints = 0;
  source.rulerId = null;
  sourceDynasty.status = DynastyStatus.ai;
  sourceDynasty.humanPlayer = null;

  if (emitEvent) {
    events.add(GameEvent(
      year: state.year,
      slot: targetSlot,
      type: 'realmsMerged',
      visibility: EventVisibility.public,
      payload: {'sourceSlot': sourceSlot},
    ));
  }
}

/// Recipients for "Felder übertragen": every realm under DIFFERENT control
/// that still has a ruler and ≥ 1 tile — the complement of
/// [mergeableSlots]' same-control gate (own seats consolidate via merge).
/// Each single tile must still border the recipient ([canGiveTileTo]).
/// "Reich übertragen" (whole realm to a foreign ruler) was removed
/// 2026-12-05: online it let a losing or befriended player crown another.
List<int> transferableSlots(GameState state, int slot) {
  // Handing over land is a modern rule.
  if (state.isClassic) return const [];
  final rulerId = state.realm(slot).rulerId;
  if (rulerId == null) return const [];
  final dynasty = state.dynasty(slot);

  bool sameController(Realm other) {
    if (dynasty.status == DynastyStatus.human) {
      final otherDynasty = state.dynasty(other.slot);
      return otherDynasty.status == DynastyStatus.human &&
          otherDynasty.humanPlayer == dynasty.humanPlayer;
    }
    return other.rulerId == rulerId;
  }

  return [
    for (final realm in state.realms)
      if (realm.slot != slot &&
          realm.rulerId != null &&
          !sameController(realm) &&
          realm.tileCount.fold(0, (a, b) => a + b) > 0)
        realm.slot,
  ];
}

/// Slots that own ≥ 1 tile, share a border with [slot], and are under the SAME
/// control as [slot] — merge candidates for the Handel menu and the AI
/// (§6.2, §20.7).
///
/// The shared-border gate is faithful to the original: "Reiche zusammenlegen"
/// builds its candidate list from the same neighbour helper as war declaration
/// (confirmed in the disassembly — both reject with a "Nachbarn" message when
/// empty). Adjacency is plain orthogonal tile-touch on the ownership grid;
/// an owned Hafen sits on a water tile the realm owns, so it participates in
/// adjacency like any owned tile — but a harbour does NOT bridge an open-water
/// gap (the original has no sea/ship adjacency for merge or war).
///
/// "Same control" is the player, not the single ruler: a human may merge any
/// realm their dynasty holds, even one ruled by a different heir/branch
/// (inheritance, §15.4) — control already follows the dynasty
/// (`alignSlotControl`), so a slot whose `humanPlayer` matches is "yours".
/// AI/free seats keep plain ruler aliasing (§19/§20.7: one ruler, many slots).
List<int> mergeableSlots(GameState state, int slot) {
  final rulerId = state.realm(slot).rulerId;
  if (rulerId == null) return const [];
  final dynasty = state.dynasty(slot);
  final neighbors = state.map.realmNeighbors(slot);

  bool sameController(Realm other) {
    // Classic: one RULER must hold both realms (§6.2).
    if (!state.isClassic && dynasty.status == DynastyStatus.human) {
      final otherDynasty = state.dynasty(other.slot);
      return otherDynasty.status == DynastyStatus.human &&
          otherDynasty.humanPlayer == dynasty.humanPlayer;
    }
    return other.rulerId == rulerId;
  }

  return [
    for (final realm in state.realms)
      if (realm.slot != slot &&
          sameController(realm) &&
          realm.tileCount.fold(0, (a, b) => a + b) > 0 &&
          neighbors.contains(realm.slot))
        realm.slot,
  ];
}

/// "Felder übertragen" [DESIGNED, deviation]: voluntarily hand a single tile
/// to a FOREIGN realm. Only the tile's ownership changes and — if the tile
/// bears a town — the town moves to the target. NO treasury, NO harvest
/// shares, NO troops or ships move. Garrison on the tile is cut at source.
void transferTileVoluntary(GameState state, int targetSlot, int x, int y,
    List<GameEvent> events) {
  final map = state.map;
  final sourceSlot = map.ownerAt(x, y);
  final source = state.realm(sourceSlot);
  final target = state.realm(targetSlot);
  final building = map.buildingAt(x, y);

  // Change ownership.
  map.owner[map.index(x, y)] = targetSlot;
  source.tileCount[building]--;
  target.tileCount[building]++;

  // Town transfer: if the tile has a town, move it to the target.
  final i = source.towns.indexWhere((t) => t.x == x && t.y == y);
  if (i >= 0) {
    final town = source.towns.removeAt(i);
    source.population -= town.population;
    source.troopCapacity -= town.troopCapacity;
    cutGarrisonTroops(source, town.garrison);
    town.garrison = 0;
    target.towns.add(town);
    target.population += town.population;
    target.troopCapacity += town.troopCapacity;
  }

  events.add(GameEvent(
    year: state.year,
    slot: targetSlot,
    type: 'tileTransferred',
    visibility: EventVisibility.public,
    payload: {'x': x, 'y': y, 'building': building, 'from': sourceSlot},
  ));
}

/// "Felder übertragen" limit `[DESIGNED 2026-12-05, user request]`: per
/// turn a realm may hand away at most this share of the tiles it held when
/// the turn began (at least 1 tile). Unlimited gifting let one player
/// pour a whole realm into another's within a single turn.
const int tileGivePercent = 25;

/// How many tiles [realm] may hand away in total this turn.
int tileGiveAllowance(Realm realm) {
  final base = realm.tileGiveBase ??
      realm.tileCount.fold<int>(0, (a, b) => a + b) + realm.tilesGivenThisTurn;
  final share = base * tileGivePercent ~/ 100;
  return share < 1 ? 1 : share;
}

/// Tiles [realm] may still hand away this turn.
int tileGivesLeft(Realm realm) {
  final left = tileGiveAllowance(realm) - realm.tilesGivenThisTurn;
  return left < 0 ? 0 : left;
}

/// Whether the tile at ([x],[y]) touches [targetSlot]'s territory, the
/// border gate of "Felder übertragen". Checked per tile against the CURRENT
/// map, so a chain may run deep into the giver's land: each handed tile
/// lets the next one behind it follow.
bool canGiveTileTo(GameState state, int x, int y, int targetSlot) =>
    state.map.bordersSlot(x, y, targetSlot);

/// Orders a batch of tile [indices] so that every tile borders
/// [targetSlot]'s territory once the tiles before it have been handed
/// over (a wave out from the recipient's border). Returns the ordered
/// tiles and those no chain reaches.
({List<int> ordered, List<int> unreachable}) orderTileGifts(
    GameState state, int targetSlot, Iterable<int> indices) {
  final map = state.map;
  final pending = indices.toSet();
  final ordered = <int>[];
  final queue = <int>[];
  for (final i in pending) {
    if (map.bordersSlot(i % map.width, i ~/ map.width, targetSlot)) {
      queue.add(i);
    }
  }
  pending.removeAll(queue);
  for (var head = 0; head < queue.length; head++) {
    final i = queue[head];
    ordered.add(i);
    for (final (nx, ny) in map.neighborsOf(i % map.width, i ~/ map.width)) {
      final ni = map.index(nx, ny);
      if (pending.remove(ni)) queue.add(ni);
    }
  }
  return (ordered: ordered, unreachable: pending.toList());
}
