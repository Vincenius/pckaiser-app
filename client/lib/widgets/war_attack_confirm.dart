import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';

/// The lines of the attack confirmation, built only from what the seat may
/// know: its own unit, the enemy classes and fortification it can see on
/// the map, and the newest spy report on the enemy army. The live enemy
/// strength is hidden information and never read here.
@visibleForTesting
List<String> attackPreviewLines(
  gc.GameState visible,
  int slot,
  gc.Troop own,
  int x,
  int y,
) {
  final war = visible.activeWar;
  if (war == null) return const [];
  final enemySlot = war.opponentOf(slot);
  final targets = [
    for (final t in visible.realm(enemySlot).troops)
      if (t.x == x && t.y == y) t,
  ];
  final classCounts = <int, int>{};
  for (final t in targets) {
    classCounts[t.troopClass] = (classCounts[t.troopClass] ?? 0) + 1;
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
    tr('war.attackOwn', {
      'unit': tr('war.unitChipLabel', {
        'name': own.name,
        'men': own.men,
        'strength': gc.troopStrength(own).round(),
      }),
    }),
    tr('war.attackTarget', {'classes': classes}),
    if (building == gc.Building.burg || building == gc.Building.palast)
      tr('war.attackFortified', {'building': buildingName(building)}),
    intel == null
        ? tr('war.attackStrengthUnknown')
        : tr('war.attackStrengthIntel', {
            'men': intel.values['armySize'],
            'year': intel.year,
          }),
  ];
}

/// Asks before the selected unit marches onto an enemy army, so a stray tap
/// cannot start a battle. Returns true when the player confirms; true at
/// once when no visible enemy stands on ([x],[y]).
Future<bool> confirmWarAttack(
  BuildContext context,
  GameController controller,
  int slot,
  int unitIndex,
  int x,
  int y,
) async {
  final visible = controller.visibleState;
  final war = visible.activeWar;
  final troops = visible.realm(slot).troops;
  if (war == null || unitIndex >= troops.length) return true;
  final enemyHere = visible
      .realm(war.opponentOf(slot))
      .troops
      .any((t) => t.x == x && t.y == y);
  if (!enemyHere) return true;
  final lines = attackPreviewLines(visible, slot, troops[unitIndex], x, y);
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('war.attackConfirmTitle')),
      content: SingleChildScrollView(child: Text(lines.join('\n\n'))),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr('war.attackConfirm')),
        ),
      ],
    ),
  );
  return sure == true;
}
