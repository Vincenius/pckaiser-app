import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameState _game() => newGame(GameSetup(
      humans: [
        for (final slot in const [1, 2])
          HumanPlayerSetup(
              founderName: 'P$slot',
              gender: 1,
              countrySlot: slot,
              dorfName: 'Dorf$slot'),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 2026,
    ));

/// Bookkeeping the turn report reads (UX tests 2026-12-04): the upkeep
/// event snapshots treasury and population for year-on-year deltas, and a
/// refused proposal names both partners.
void main() {
  test('the upkeep event carries the treasury and population after upkeep',
      () {
    final result = startGame(_game(), Rng(1));
    final realm = result.state.realm(1);
    final upkeep = result.events.singleWhere((e) => e.type == 'turnUpkeep');
    expect(upkeep.payload['treasury'], realm.treasury);
    expect(upkeep.payload['population'], realm.population);
  });

  test('a declined proposal names proposer and target with their houses', () {
    final state = _game();
    final proposer = state.person(state.realm(1).rulerId)!;
    final target = state.person(state.realm(2).rulerId)!;
    state.pendingDecisions.add(PendingDecision(
      id: 'marriage-no',
      type: 'marriageConsent',
      decidingSlot: 2,
      payload: {'proposerId': proposer.id, 'targetId': target.id},
    ));
    final result = applyAction(
        state,
        ResolveDecision(
            slot: 2, decisionId: 'marriage-no', choice: {'accept': false}),
        Rng(1));
    final rejected =
        result.events.singleWhere((e) => e.type == 'marriageRejected');
    expect(rejected.payload, containsPair('proposer', proposer.name));
    expect(rejected.payload, containsPair('proposerSlot', 1));
    expect(rejected.payload, containsPair('target', target.name));
    expect(rejected.payload, containsPair('targetSlot', 2));
  });
}
