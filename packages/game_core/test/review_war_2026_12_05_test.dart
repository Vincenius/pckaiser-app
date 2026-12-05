import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// War review 2026-12-05: bookkeeping fixes in the war rules.
GameState _game({Ruleset ruleset = Ruleset.modern}) => newGame(GameSetup(
      humans: [
        for (final slot in [1, 2])
          HumanPlayerSetup(
              founderName: 'H$slot',
              gender: 0,
              countrySlot: slot,
              dorfName: 'D$slot'),
      ],
      reformationYear: 1500,
      ottomanYear: 1500,
      seed: 7,
      ruleset: ruleset,
    ))
      ..year = 1020;

void main() {
  test('two victors who capture the same ruler get separate prompts', () {
    final state = _game();
    final captured = state.person(state.realm(3).rulerId)!;
    // Guarantees at least one coercion option (the abdication).
    state.kaiserId = captured.id;
    runCoercion(state, 1, captured, Rng(1), []);
    runCoercion(state, 2, captured, Rng(1), []);
    final prompts = [
      for (final d in state.pendingDecisions)
        if (d.type == 'coercion') d,
    ];
    expect(prompts.map((d) => d.decidingSlot).toSet(), {1, 2});
    expect(prompts.map((d) => d.id).toSet(), hasLength(prompts.length));

    // The second victor answers while the first prompt is still open.
    final second = prompts.firstWhere((d) => d.decidingSlot == 2);
    applyActionInPlace(
        state,
        ResolveDecision(
            slot: 2, decisionId: second.id, choice: const {'apply': false}),
        Rng(1));
    expect(state.pendingDecisions, isNot(contains(second)));
    expect(
        state.pendingDecisions
            .where((d) => d.type == 'coercion' && d.decidingSlot == 1),
        isNotEmpty);
  });
}
