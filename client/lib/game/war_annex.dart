import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart' show realmName;
import '../l10n/strings.dart' show tr;

/// What the winner's land claim looks like for a selection (design
/// 2026-12-04, M06): which selected tiles the engine would really annex
/// ([planned], in a valid order), what they cost, and which further loser
/// tiles a tap may still add ([selectable]). One source for the map's
/// three tile states, the panel's progress bar and the tap's reason toast.
class AnnexView {
  AnnexView._({
    required this.planned,
    required this.plan,
    required this.planValue,
    required this.claim,
    required this.selectable,
  });

  /// Empty view outside a settlement.
  static final AnnexView none = AnnexView._(
    planned: const {},
    plan: const [],
    planValue: 0,
    claim: 0,
    selectable: const {},
  );

  /// Tile indices of [plan].
  final Set<int> planned;

  /// The engine's annex plan for the selection (`SettlementAnnexMany`).
  final List<({int x, int y})> plan;

  /// Taler the planned tiles cost against the claim.
  final int planValue;

  /// The claim still open.
  final int claim;

  /// Unselected loser tiles that would join the plan if tapped.
  final Set<int> selectable;

  /// Claim left over after the planned tiles — paid out in Taler.
  int get rest => claim - planValue;

  factory AnnexView.of(gc.GameState state, Iterable<int> selection) {
    final war = state.activeWar;
    final winner = war?.winnerSlot;
    if (war == null || war.phase != gc.WarPhase.settlement || winner == null) {
      return none;
    }
    final map = state.map;
    final loser = war.opponentOf(winner);
    final plan = gc.planSettlementAnnexSelection(state, selection);
    final planned = {for (final t in plan) map.index(t.x, t.y)};
    var planValue = 0;
    for (final t in plan) {
      planValue += gc.settlementTileValue(state, map.buildingAt(t.x, t.y));
    }
    final free = war.remainingClaim - planValue;
    final chosen = selection.toSet();
    final selectable = <int>{};
    for (var i = 0; i < map.terrain.length; i++) {
      if (map.owner[i] != loser || chosen.contains(i)) continue;
      if (gc.settlementTileValue(state, map.building[i]) > free) continue;
      if (_reachable(state, winner, planned, i)) selectable.add(i);
    }
    return AnnexView._(
      planned: planned,
      plan: plan,
      planValue: planValue,
      claim: war.remainingClaim,
      selectable: selectable,
    );
  }

  /// Why a tap on ([x],[y]) cannot add the tile; null when it can.
  static String? tapBlocker(
    gc.GameState state,
    Iterable<int> selection,
    int x,
    int y,
  ) {
    final war = state.activeWar;
    final winner = war?.winnerSlot;
    if (war == null || winner == null || !state.map.inBounds(x, y)) {
      return null;
    }
    final loser = war.opponentOf(winner);
    final map = state.map;
    final i = map.index(x, y);
    if (map.owner[i] != loser) {
      return tr('uxw.annexNotLoser', {'realm': realmName(loser)});
    }
    final view = AnnexView.of(state, selection);
    if (!_reachable(state, winner, view.planned, i)) {
      return tr('uxw.annexNotBordering');
    }
    final cost = gc.settlementTileValue(state, map.building[i]);
    if (cost > view.rest) {
      return tr('uxw.annexTooExpensive', {'cost': cost, 'free': view.rest});
    }
    return null;
  }

  /// The selection "Automatisch wählen" fills in: what the engine's
  /// auto-annex would take — a wave from the own border, as far as the
  /// claim reaches.
  static Set<int> autoSelection(gc.GameState state) {
    final war = state.activeWar;
    final winner = war?.winnerSlot;
    if (war == null || winner == null) return const {};
    final loser = war.opponentOf(winner);
    final map = state.map;
    final all = [
      for (var i = 0; i < map.terrain.length; i++)
        if (map.owner[i] == loser) i,
    ];
    return {
      for (final t in gc.planSettlementAnnexSelection(state, all))
        map.index(t.x, t.y),
    };
  }

  /// A tile borders the winner's land, or a tile the plan already takes.
  static bool _reachable(
    gc.GameState state,
    int winner,
    Set<int> planned,
    int index,
  ) {
    final map = state.map;
    for (final (nx, ny) in map.neighborsOf(
      index % map.width,
      index ~/ map.width,
    )) {
      final n = map.index(nx, ny);
      if (map.owner[n] == winner || planned.contains(n)) return true;
    }
    return false;
  }
}
