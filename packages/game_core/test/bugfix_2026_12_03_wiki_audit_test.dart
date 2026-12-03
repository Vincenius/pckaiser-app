import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Three engine bugs found while checking the rules wiki against the code.
void main() {
  GameState world({List<HumanPlayerSetup> humans = const []}) => startGame(
        newGame(GameSetup(
          humans: humans,
          reformationYear: 1020,
          ottomanYear: 1040,
          mapSize: MapSize.klein,
          seed: 2026,
        )),
        Rng(7),
      ).state
        ..year = 1015;

  group('an elector vote without an answer (timeout, kick, leave)', () {
    late GameState state;
    late int elector, rivalA, rivalB;

    setUp(() {
      state = world(humans: [
        HumanPlayerSetup(
            founderName: 'Otto', gender: 0, countrySlot: 1, dorfName: 'A'),
      ]);
      elector = state.realm(1).rulerId!;
      rivalA = state.realm(2).rulerId!;
      rivalB = state.realm(3).rulerId!;
      state.kurfuerstenIds
        ..clear()
        ..add(elector);
      state.activeElection = ActiveElection(
        office: Office.kaiser,
        finalistIds: [rivalA, rivalB],
        electorIds: [elector],
      )..bribesDone.addAll([rivalA, rivalB]);
    });

    GameState answer(Map<String, dynamic> choice) {
      advanceElection(state, Rng(3), []);
      final decision =
          state.pendingDecisions.singleWhere((d) => d.type == 'electorVote');
      return applyAction(
        state,
        ResolveDecision(slot: 1, decisionId: decision.id, choice: choice),
        Rng(3),
      ).state;
    }

    test('votes for whoever bribed more instead of throwing', () {
      state.activeElection!.addBribe(elector, rivalB, 100);
      final after = answer(const {});
      expect(after.activeElection, isNull);
      expect(after.kaiserId, rivalB);
      expect(after.pendingDecisions.where((d) => d.type == 'electorVote'),
          isEmpty);
    });

    test('an invalid candidate is still rejected', () {
      expect(() => answer({'finalistId': elector}),
          throwsA(isA<ActionException>()));
    });
  });

  test('a rich AI builds castles and palaces', () {
    var castles = 0;
    var palaces = 0;
    for (var seed = 1; seed <= 40; seed++) {
      final state = world();
      final realm = state.realm(2)
        ..treasury = 200000
        ..movementPoints = 60;
      final before = (
        realm.tileCount[Building.burg],
        realm.tileCount[Building.palast],
      );
      final after = runAiTurn(state, 2, Rng(seed)).state.realm(2);
      castles += after.tileCount[Building.burg] - before.$1;
      palaces += after.tileCount[Building.palast] - before.$2;
    }
    expect(castles, greaterThan(0));
    expect(palaces, greaterThan(0));
  });

  test('the merge bonus raises the next movement roll, once', () {
    final state = world();
    mergeRealms(state, 2, 1, Rng(5), []);
    final bonus = state.realm(2).bonusMovementPoints;
    expect(bonus, inInclusiveRange(1, 6));
    // Survives saving.
    expect(GameState.fromJson(state.toJson()).realm(2).bonusMovementPoints,
        bonus);

    state.realm(2).popularity = 0;
    state.currentPlayer = state.realmCount;
    final next = completeTurn(state, Rng(9)).state;
    expect(next.currentPlayer, 2);
    expect(next.realm(2).bonusMovementPoints, 0);

    final plain = world();
    mergeRealms(plain, 2, 1, Rng(5), []);
    plain.realm(2)
      ..popularity = 0
      ..bonusMovementPoints = 0;
    plain.currentPlayer = plain.realmCount;
    final without = completeTurn(plain, Rng(9)).state;
    expect(next.realm(2).movementPoints,
        without.realm(2).movementPoints + bonus);
  });
}
