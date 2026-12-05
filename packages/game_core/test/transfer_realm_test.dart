import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// "Reich übertragen" was removed 2026-12-05: online it let a losing or
/// befriended player crown another. The action still decodes (an older
/// build may send it) but is always refused; merging two own bordering
/// realms stays.
void main() {
  GameState freshGame() {
    final state = startGame(
      newGame(GameSetup(
        humans: [
          HumanPlayerSetup(
              founderName: 'Otto', gender: 0, countrySlot: 1, dorfName: 'A'),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
      )),
      Rng(7),
    ).state;
    state.year = 1010;
    return state;
  }

  test('transferableSlots lists foreign realms, never own seats', () {
    final state = freshGame();
    final targets = transferableSlots(state, 1);
    expect(targets, isNot(contains(1)), reason: 'never the own seat');
    expect(targets, isNotEmpty, reason: 'foreign AI realms take tiles');
    for (final slot in mergeableSlots(state, 1)) {
      expect(targets, isNot(contains(slot)),
          reason: 'own-controlled seats consolidate via merge');
    }
  });

  test('handing a realm to a foreign ruler is refused', () {
    final state = freshGame();
    final target = transferableSlots(state, 1).first;
    final tilesBefore = List<int>.from(state.realm(1).tileCount);
    expect(
      () => applyAction(state, TransferRealm(slot: 1, targetSlot: target),
          Rng(state.rngSeed)),
      throwsA(isA<ActionException>().having((e) => e.message, 'message',
          coreMessage('cannotTransferRealm'))),
    );
    expect(state.realm(1).tileCount, tilesBefore);
    expect(state.realm(1).rulerId, isNotNull);
  });

  test('an old TransferRealm submission still decodes', () {
    final decoded = PlayerAction.fromJson(
        {'type': 'transferRealm', 'slot': 1, 'targetSlot': 2});
    expect(decoded, isA<TransferRealm>());
  });
}
