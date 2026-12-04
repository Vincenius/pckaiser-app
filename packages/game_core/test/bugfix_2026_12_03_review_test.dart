import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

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

PendingDecision _gift(GameState state) => PendingDecision(
        id: 'gift',
        type: 'troopTransfer',
        decidingSlot: 2,
        payload: {
          'sourceSlot': 1,
          'sourceTroop': Troop(
            id: state.nextUnitId++,
            name: 'G',
            men: 10,
            troopClass: TroopClass.infanterie,
            quality: TroopQuality.soeldner,
            garrisonCounted: false,
            x: 0,
            y: 0,
          ).toJson(),
        });

void main() {
  test('an open troop gift arrives before the war, not during it', () {
    final state = _game();
    state.pendingDecisions.add(_gift(state));
    startWar(state, 1, 2, Rng(1), events: []);
    expect(state.pendingDecisions.map((d) => d.type),
        isNot(contains('troopTransfer')));
    expect(state.realm(2).troops.where((t) => t.name == 'G'), hasLength(1));
    beginWarRounds(state, Rng(1));
    expect(state.activeWar!.movesLeft[2], hasLength(state.realm(2).troops.length));
  });

  test('a gift placed mid-war (old save) keeps the war lists aligned', () {
    final state = _game();
    startWar(state, 1, 2, Rng(1), events: []);
    beginWarRounds(state, Rng(1));
    state.pendingDecisions.add(_gift(state));
    applyActionInPlace(state,
        ResolveDecision(slot: 2, decisionId: 'gift', choice: const {}), Rng(1));
    expect(state.activeWar!.movesLeft[2], hasLength(state.realm(2).troops.length));
    runAiWarMovement(state, 2, Rng(1), []);
  });

  test('a realmless Kaiser or Sultan loses the office (both rulesets)', () {
    for (final ruleset in Ruleset.values) {
      final state = _game(ruleset: ruleset);
      final ruler = state.realm(5).rulerId!;
      state
        ..kaiserId = ruler
        ..sultanId = ruler
        ..year = 1005; // too early for a new election
      state.realm(5).rulerId = null;
      runOfficePhase(state, Rng(1), []);
      expect(state.kaiserId, isNull);
      expect(state.sultanId, isNull);
    }
  });

  test('a house whose home fell moves to the realm it still rules', () {
    final state = _game();
    final ruler = state.realm(1).rulerId!;
    state.realm(5).rulerId = ruler;
    alignSlotControl(state, 5, ruler);
    final home = state.realm(1);
    home.tileCount.fillRange(0, home.tileCount.length, 0);
    checkLandLoss(state, home, []);
    expect(state.persons[ruler]!.dynasty, 5);
    expect(state.dynasty(5).memberIds, contains(ruler));
    expect(state.dynasty(1).memberIds, isEmpty);
    expect(state.dynasty(5).status, DynastyStatus.human);
  });

  test('huge amounts cannot overflow a price check', () {
    final state = _game();
    final realm = state.realm(1)..treasury = 100;
    realm.guardLevel = 1;
    final before = state.toJson();
    for (final action in <PlayerAction>[
      HireSoeldner(slot: 1, name: 'S', men: 368934881474191033),
      RecruitTroops(
          slot: 1, name: 'R', men: 9223372036854775807, troopClass: 1),
      AdjustGuards(slot: 1, delta: 9223372036854775807),
    ]) {
      expect(() => applyActionInPlace(state, action, Rng(1)),
          throwsA(isA<ActionException>()));
    }
    expect(state.toJson(), before);
  });

  test('bribes cannot overflow the budget check', () {
    final state = _game();
    final a = state.realm(1).rulerId!;
    state.activeElection = ActiveElection(
        office: Office.kaiser,
        finalistIds: [a, state.realm(3).rulerId!],
        electorIds: [state.realm(4).rulerId!, state.realm(5).rulerId!]);
    advanceElection(state, Rng(1), []);
    final decision =
        state.pendingDecisions.firstWhere((d) => d.type == 'electionBribe');
    expect(
        () => applyActionInPlace(
            state,
            ResolveDecision(slot: 1, decisionId: decision.id, choice: {
              'gifts': [
                for (final id in state.activeElection!.electorIds)
                  <String, dynamic>{'electorId': id, 'amount': 1 << 62},
              ],
            }),
            Rng(1)),
        throwsA(isA<ActionException>()));
  });

  test('a late forced marriage does not overwrite an existing one', () {
    final state = _game();
    final victor = state.person(state.realm(1).rulerId)!;
    final captive = state.person(state.realm(3).rulerId)!;
    final wife = createCommonerSpouse(state, victor, Rng(1));
    marry(state, victor, wife, []);
    applyCoercion(state, 'forcedMarriage', victor, captive, Rng(1), []);
    expect(victor.spouseId, wife.id);
    expect(captive.spouseId, isNull);
  });

  test('remarrying a couple does not list a child twice', () {
    final state = _game();
    final a = state.person(state.realm(1).rulerId)!;
    final wife = createCommonerSpouse(state, a, Rng(1));
    a.childrenIds.add(99);
    wife.childrenIds.add(99);
    marry(state, a, wife, []);
    expect(a.childrenIds, [99]);
  });

  test('a war opponent does not see the orders of enemy units', () {
    final state = _game();
    state.realm(1).troops.add(Troop(
        id: state.nextUnitId++,
        name: 'T',
        men: 10,
        troopClass: 1,
        quality: 1,
        garrisonCounted: false,
        x: state.realm(1).capitalX,
        y: state.realm(1).capitalY));
    startWar(state, 1, 2, Rng(1), events: []);
    expect(state.realm(1).troops.first.stance, TroopStance.attack);
    expect(visibleStateFor(state, 2).realm(1).troops.first.stance,
        TroopStance.holdPosition);
  });
}
