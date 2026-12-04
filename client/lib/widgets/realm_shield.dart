import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart' show GameState;

import '../game/realm_arms.dart';

/// A realm's generated coat of arms ([RealmArms]) as a shield, [width]
/// wide (height 1.2 × width). Decorative: the realm name next to it
/// carries the meaning for screen readers.
class RealmShield extends StatelessWidget {
  const RealmShield({super.key, required this.arms, this.width = 20});

  /// The shield of realm [slot] in [state].
  RealmShield.of(int slot, {Key? key, GameState? state, double width = 20})
    : this(key: key, arms: RealmArms.of(slot, state: state), width: width);

  final RealmArms arms;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 1.2),
      painter: _ArmsPainter(arms),
    ),
  );
}

class _ArmsPainter extends CustomPainter {
  _ArmsPainter(this.arms);

  final RealmArms arms;

  @override
  void paint(Canvas canvas, Size size) =>
      paintArms(canvas, Offset.zero & size, arms);

  @override
  bool shouldRepaint(_ArmsPainter old) => old.arms != arms;
}
