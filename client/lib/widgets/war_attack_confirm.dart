import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../l10n/tile_labels.dart' show tileLocation;
import '../state/game_controller.dart';

/// The enemy army a selected unit would attack — marked on the map and
/// previewed in the war panel's troop card (design 2026-12-04, M04). The
/// first tap on an enemy army sets it; a second tap on the same tile (or
/// the card's "Angreifen" button) runs [attack]. Replaces the old
/// "Angreifen?" dialog, which showed little more than "Stärke: ?".
@immutable
class WarAttackTarget {
  const WarAttackTarget({
    required this.slot,
    required this.unitIndex,
    required this.unitId,
    required this.x,
    required this.y,
    required this.attack,
  });

  final int slot;
  final int unitIndex;
  final int unitId;
  final int x;
  final int y;

  /// Marches the unit onto the target (the screen's march + report flow).
  final Future<void> Function() attack;
}

/// One attack preview per [GameController]. It clears itself whenever it
/// no longer fits the game: another unit selected, the unit gone, the
/// enemy moved away, the round handed over or the war over.
class WarAttackPreview extends ValueNotifier<WarAttackTarget?> {
  WarAttackPreview._(this._controller) : super(null) {
    _controller.addListener(_validate);
  }

  static final Expando<WarAttackPreview> _previews = Expando();

  static WarAttackPreview of(GameController controller) =>
      _previews[controller] ??= WarAttackPreview._(controller);

  final GameController _controller;

  /// The target tile, for the map marker.
  (int, int)? get tile => switch (value) {
    final t? => (t.x, t.y),
    null => null,
  };

  void show(WarAttackTarget target) => value = target;

  void clear() => value = null;

  /// Attacks the previewed target (and drops the preview first, so a
  /// second tap during the march cannot start it twice).
  Future<void> attack() async {
    final target = value;
    if (target == null) return;
    value = null;
    await target.attack();
  }

  void _validate() {
    final target = value;
    if (target != null && !stillValid(_controller, target)) value = null;
  }

  /// Whether [target] still describes what the player sees.
  static bool stillValid(GameController controller, WarAttackTarget target) {
    final visible = controller.visibleState;
    final war = visible.activeWar;
    if (war == null ||
        war.phase != gc.WarPhase.rounds ||
        controller.watchingWar ||
        controller.warHumanSlot != target.slot ||
        controller.selectedWarUnit != target.unitIndex) {
      return false;
    }
    final troops = visible.realm(target.slot).troops;
    if (target.unitIndex >= troops.length ||
        troops[target.unitIndex].id != target.unitId) {
      return false;
    }
    return enemyArmyAt(visible, target.slot, target.x, target.y);
  }
}

/// Whether [slot]'s war enemy has a visible army on ([x],[y]).
bool enemyArmyAt(gc.GameState visible, int slot, int x, int y) {
  final war = visible.activeWar;
  if (war == null || !war.isParticipant(slot)) return false;
  return visible
      .realm(war.opponentOf(slot))
      .troops
      .any((t) => t.x == x && t.y == y);
}

/// The attack preview's lines, built only from what the seat may know: the
/// enemy classes and fortification it can see on the map, and the newest
/// spy report on the enemy army. The live enemy strength is hidden
/// information and never read here. The first line names the target.
List<String> attackPreviewLines(gc.GameState visible, int slot, int x, int y) {
  final war = visible.activeWar;
  if (war == null) return const [];
  final enemySlot = war.opponentOf(slot);
  final classCounts = <int, int>{};
  for (final t in visible.realm(enemySlot).troops) {
    if (t.x == x && t.y == y) {
      classCounts[t.troopClass] = (classCounts[t.troopClass] ?? 0) + 1;
    }
  }
  final classes = [
    for (final c in classCounts.keys.toList()..sort())
      tr('war.classCount', {
        'count': classCounts[c],
        'class': troopClassName(c),
      }),
  ].join(', ');
  gc.IntelReport? intel;
  for (final report in visible.realm(slot).intelReports) {
    if (report.targetSlot == enemySlot &&
        report.values.containsKey('armySize')) {
      intel = report;
    }
  }
  final building = visible.map.buildingAt(x, y);
  return [
    tr('uxw.attackOn', {
      'classes': classes,
      'place': tileLocation(visible, x, y),
    }),
    if (building == gc.Building.burg || building == gc.Building.palast)
      tr('war.attackFortified', {'building': buildingName(building)}),
    intel == null
        ? tr('uxw.attackStrengthUnknown')
        : tr('war.attackStrengthIntel', {
            'men': intel.values['armySize'],
            'year': intel.year,
          }),
  ];
}
