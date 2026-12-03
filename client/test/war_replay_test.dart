import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/game/war_replay.dart';

WarStep step(int seq, int unit, int x, {bool arrived = true, int slot = 2}) =>
    WarStep(
      seq: seq,
      round: 0,
      slot: slot,
      unitId: unit,
      fromX: x,
      fromY: 0,
      toX: x + 1,
      toY: 0,
      battle: !arrived,
      arrived: arrived,
    );

void main() {
  test('consecutive steps of one unit form one march', () {
    final marches = groupWarSteps([
      step(1, 7, 0),
      step(2, 7, 1),
      step(3, 8, 5),
      step(4, 7, 2),
    ]);
    expect([for (final m in marches) m.unitId], [7, 8, 7]);
    expect(marches.first.path, [(0, 0), (1, 0), (2, 0)]);
  });

  test('a repelled attack ends on the tile it started from', () {
    final march = groupWarSteps([
      step(1, 7, 0),
      step(2, 7, 1, arrived: false),
    ]).single;
    expect(march.end, (1, 0));
  });

  test('marches play in order, one tile after the other', () {
    final replay = WarReplay()
      ..add(groupWarSteps([step(1, 7, 0), step(2, 8, 5)]), fast: false);
    final done = <int>[];
    void run(double dt) => replay.update(
      dt,
      onStep: (_) {},
      onMarch: (m) => done.add(m.unitId),
    );
    run(WarReplay.humanStep / 2);
    expect(replay.position!.$1, closeTo(0.5, 0.001));
    run(WarReplay.humanStep);
    expect(done, [7]);
    expect(replay.position!.$1, closeTo(5.5, 0.001));
    run(WarReplay.humanStep);
    expect(done, [7, 8]);
    expect(replay.playing, isFalse);
  });

  test('a whole computer army is over within the cap', () {
    final replay = WarReplay()
      ..add(
        groupWarSteps([for (var i = 0; i < 300; i++) step(i, i % 9, i)]),
        fast: true,
      );
    replay.update(
      WarReplay.fastCap + 0.01,
      onStep: (_) {},
      onMarch: (_) {},
    );
    expect(replay.playing, isFalse);
  });
}
