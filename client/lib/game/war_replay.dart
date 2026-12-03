import 'dart:math' as math;

import 'package:game_core/game_core.dart' as gc;

/// Consecutive steps of one unit, shown as one march.
class WarMarchReplay {
  WarMarchReplay(this.steps);

  final List<gc.WarStep> steps;

  int get slot => steps.first.slot;
  int get unitId => steps.first.unitId;

  /// Every tile the unit stood on, start included.
  List<(int, int)> get path => [
    (steps.first.fromX, steps.first.fromY),
    for (final s in steps)
      if (s.arrived) (s.toX, s.toY),
  ];

  (int, int) get end => path.last;
}

/// Groups [steps] into marches, in order.
List<WarMarchReplay> groupWarSteps(Iterable<gc.WarStep> steps) {
  final marches = <WarMarchReplay>[];
  for (final s in steps) {
    final last = marches.isEmpty ? null : marches.last;
    if (last != null && last.slot == s.slot && last.unitId == s.unitId) {
      last.steps.add(s);
    } else {
      marches.add(WarMarchReplay([s]));
    }
  }
  return marches;
}

/// Plays queued marches step by step. Pure timing, no drawing: the map
/// reads [current], [position] and [pending] every frame.
class WarReplay {
  /// Seconds per tile for a human opponent; the computer plays [fastStep].
  static const double humanStep = 0.25;
  static const double fastStep = 0.08;

  /// Longest replay of one batch. The computer moves its whole army at once
  /// while the player waits, so its batches are cut shorter.
  static const double humanCap = 8;
  static const double fastCap = 2.5;

  final List<WarMarchReplay> _queue = [];
  int _step = 0;
  double _elapsed = 0;
  double _stepTime = humanStep;

  bool get playing => _queue.isNotEmpty;
  WarMarchReplay? get current => playing ? _queue.first : null;

  /// Marches not played to the end yet, the running one first.
  Iterable<WarMarchReplay> get pending => _queue;

  gc.WarStep? get currentStep => playing ? _queue.first.steps[_step] : null;

  void add(List<WarMarchReplay> marches, {required bool fast}) {
    if (marches.isEmpty) return;
    _queue.addAll(marches);
    var left = -_step;
    for (final m in _queue) {
      left += m.steps.length;
    }
    _stepTime = math.min(
      fast ? fastStep : humanStep,
      (fast ? fastCap : humanCap) / left,
    );
  }

  /// Position of the running unit in tiles.
  (double, double)? get position {
    final s = currentStep;
    if (s == null) return null;
    var t = (_elapsed / _stepTime).clamp(0.0, 1.0);
    // A repelled attack only lunges at the tile.
    if (!s.arrived) t = 0.5 * math.sin(t * math.pi);
    return (s.fromX + (s.toX - s.fromX) * t, s.fromY + (s.toY - s.fromY) * t);
  }

  /// Advances the clock. Calls [onStep] for every finished step and
  /// [onMarch] for every finished march.
  void update(
    double dt, {
    required void Function(gc.WarStep) onStep,
    required void Function(WarMarchReplay) onMarch,
  }) {
    if (!playing) return;
    _elapsed += dt;
    while (playing && _elapsed >= _stepTime) {
      _elapsed -= _stepTime;
      final march = _queue.first;
      onStep(march.steps[_step]);
      if (++_step >= march.steps.length) {
        _step = 0;
        _queue.removeAt(0);
        onMarch(march);
      }
    }
    if (!playing) _elapsed = 0;
  }

  void clear() {
    _queue.clear();
    _step = 0;
    _elapsed = 0;
  }
}
