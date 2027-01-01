import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// User report 2026-12-29: after conquering the last rival the player sat on
/// the fallen realm, the year stood still and nothing could be done. The
/// victory was in the log, but events that followed it hid it from every
/// "is the game over" check (they read only the last event).
void main() {
  const me = 6, rival = 3;

  /// Slot [me] (human) wins the war against the last rival [rival].
  GameState wonWar({required bool rivalsTurn, required bool otherFaith}) {
    final state = startGame(
            newGame(GameSetup(
              humans: [
                HumanPlayerSetup(
                    founderName: 'Anna',
                    gender: 0,
                    countrySlot: me,
                    dorfName: 'A'),
              ],
              reformationYear: 1020,
              ottomanYear: 1040,
              seed: 5,
            )),
            Rng(7))
        .state;
    state.year = 1100;
    for (final realm in state.realms) {
      if (realm.slot != me && realm.slot != rival) realm.rulerId = null;
      realm.troops.clear();
    }
    if (otherFaith) {
      state.dynasty(rival).religion = Religion.moslemisch;
      state.dynasty(me).religion = Religion.katholisch;
    }
    state.currentPlayer = rivalsTurn ? rival : me;
    state.aiTurnActed = rivalsTurn;
    final map = state.map;
    for (var i = 0; i < map.owner.length; i++) {
      if (map.owner[i] != rival) continue;
      if (map.building[i] == Building.none) continue;
      state.realm(me).troops.add(Troop(
            id: 900 + i,
            name: 'H$i',
            men: 50,
            troopClass: TroopClass.infanterie,
            quality: 1,
            garrisonCounted: false,
            x: i % map.width,
            y: i ~/ map.width,
          ));
    }
    final rng = Rng(3);
    startWar(state, rivalsTurn ? rival : me, rivalsTurn ? me : rival, rng);
    state.activeWar!
      ..phase = WarPhase.rounds
      ..heldCapitalSlot = me;
    final events = <GameEvent>[];
    endWarRound(state, rng, events);
    state.events.addAll(events);
    expect(state.realm(rival).isVacant, isTrue);
    expect(gameEndOf(state)?.type, 'gameWon');
    return state;
  }

  for (final otherFaith in [false, true]) {
    test('a win in the rival\'s turn ends the game (otherFaith: $otherFaith)',
        () {
      final state = wonWar(rivalsTurn: true, otherFaith: otherFaith);
      final ended = completeTurn(state, Rng(1));
      final advanced = advanceUntilHuman(ended.state, Rng(2));
      expect([...ended.events, ...advanced.events], isEmpty,
          reason: 'nothing happens after the end');
      expect(gameEndOf(advanced.state)!.slot, me);
    });
  }

  test('a decision answered after the win does not hide it', () {
    var state = wonWar(rivalsTurn: false, otherFaith: true);
    final decision =
        state.pendingDecisions.firstWhere((d) => d.type == 'coercion');
    state = applyAction(
            state,
            ResolveDecision(
                slot: me, decisionId: decision.id, choice: {'apply': true}),
            Rng(1))
        .state;
    expect(state.events.last.type, isNot('gameWon'));
    expect(gameEndOf(state)!.type, 'gameWon');
  });

  test('a save already stuck on the fallen realm shows the victory', () {
    final state = wonWar(rivalsTurn: true, otherFaith: true);
    state.events.add(GameEvent(
      year: state.year,
      slot: rival,
      type: 'personDied',
      visibility: EventVisibility.public,
    ));
    final loaded = GameState.fromJson(state.toJson());
    expect(gameEndOf(loaded)!.slot, me);
  });

  test('reinforcedQuality is what reinforcing really does', () {
    for (final ruleset in Ruleset.values) {
      final state = startGame(
              newGame(GameSetup(
                humans: [
                  HumanPlayerSetup(
                      founderName: 'A',
                      gender: 1,
                      countrySlot: 1,
                      dorfName: 'A'),
                ],
                reformationYear: 1020,
                ottomanYear: 1040,
                seed: 1,
                ruleset: ruleset,
              )),
              Rng(7))
          .state;
      final realm = state.realm(1);
      realm.treasury = 10000;
      realm.population = 10000;
      realm.towns.single
        ..population = 10000
        ..troopCapacity = 1000;
      realm.troopCapacity = 1000;
      var next = applyAction(
              state,
              RecruitTroops(
                  slot: 1, men: 20, troopClass: 1, name: 'Heer'),
              Rng(1))
          .state;
      next.realm(1).troops.single.quality = 9;
      final expected =
          reinforcedQuality(next.realm(1).troops.single, 20, ruleset: ruleset);
      expect(expected, ruleset == Ruleset.classic ? 9 : 5);
      next = applyAction(
              next, ReinforceTroop(slot: 1, unitIndex: 0, men: 20), Rng(1))
          .state;
      expect(next.realm(1).troops.single.quality, expected);
    }
  });
}
