import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'war_movement_2026_08_24_test.dart' show paint, setMoves, station, warAtRounds;

/// The war step log the opponent's client replays (2026-12-03).
void main() {
  GameState field() {
    final state = warAtRounds();
    paint(state, ['1111122222', '1111122222']);
    station(state, 1, 0, 1, 0, cx: 0, cy: 1);
    station(state, 2, 0, 9, 1, cx: 9, cy: 0);
    setMoves(state, 1, 0, 3);
    return state;
  }

  test('a march logs every step in order', () {
    final state = applyAction(
            field(), WarMarch(slot: 1, unitIndex: 0, x: 4, y: 0), Rng(1))
        .state;
    final steps = state.activeWar!.steps;
    expect([for (final s in steps) (s.seq, s.fromX, s.toX)],
        [(1, 1, 2), (2, 2, 3), (3, 3, 4)]);
    expect(steps.every((s) => s.arrived && !s.battle && s.slot == 1), isTrue);
    expect(steps.first.unitId, state.realm(1).troops.single.id);
  });

  test('an attack is logged as a battle, held or not', () {
    final state = field();
    station(state, 2, 0, 2, 0);
    // Too strong to be beaten: the attacker stays where it is.
    state.realm(2).troops.single.men = 5000;
    final after = applyAction(
            state, WarMarch(slot: 1, unitIndex: 0, x: 2, y: 0), Rng(1))
        .state;
    final step = after.activeWar!.steps.single;
    expect(step.battle, isTrue);
    expect(step.arrived, isFalse);
    expect((step.toX, step.toY), (2, 0));
  });

  test('a voyage is one step', () {
    final state = warAtRounds();
    paint(state, ['1H....22', '1.....22']);
    station(state, 1, 0, 0, 0, cx: 0, cy: 1);
    station(state, 2, 0, 7, 1, cx: 7, cy: 0);
    setMoves(state, 1, 0, 3);
    final after = applyAction(state,
            WarNavalTransport(slot: 1, unitIndex: 0, x: 6, y: 0), Rng(1))
        .state;
    final step = after.activeWar!.steps.single;
    expect((step.fromX, step.toX, step.arrived), (0, 6, true));
  });

  test('the computer moves are logged, old rounds are dropped', () {
    var state = field();
    final events = <GameEvent>[];
    for (var i = 0; i < 4 && state.activeWar != null; i++) {
      state.activeWar!.logStep(
          slot: 1,
          unitId: 1,
          fromX: 0,
          fromY: 0,
          toX: 1,
          toY: 0,
          battle: false,
          arrived: true);
      endWarRoundFor(state, 1, Rng(i), events);
    }
    final war = state.activeWar!;
    expect(war.steps.every((s) => s.round >= war.round - 1), isTrue);
    expect(war.stepSeq, greaterThanOrEqualTo(4));
    final seqs = [for (final s in war.steps) s.seq];
    expect(seqs, [...seqs]..sort());
  });

  test('the log survives json and copy; older saves have none', () {
    final state = applyAction(
            field(), WarMarch(slot: 1, unitIndex: 0, x: 4, y: 0), Rng(1))
        .state;
    final war = state.activeWar!;
    for (final w in [ActiveWar.fromJson(war.toJson()), war.copy()]) {
      expect(w.stepSeq, 3);
      expect([for (final s in w.steps) s.toJson()],
          [for (final s in war.steps) s.toJson()]);
    }
    final old = ActiveWar.fromJson(war.toJson()
      ..remove('steps')
      ..remove('stepSeq'));
    expect(old.steps, isEmpty);
  });

  test('only the two combatants see the log', () {
    final state = applyAction(
            field(), WarMarch(slot: 1, unitIndex: 0, x: 4, y: 0), Rng(1))
        .state;
    expect(visibleStateFor(state, 2).activeWar!.steps, hasLength(3));
    final other = visibleStateFor(state, 3).activeWar!;
    expect(other.steps, isEmpty);
    expect(other.stepSeq, 0);
  });
}
