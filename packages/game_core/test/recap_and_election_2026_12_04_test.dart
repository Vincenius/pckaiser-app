import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameState freshGame({List<int> humanSlots = const [1]}) => newGame(GameSetup(
      humans: [
        for (var i = 0; i < humanSlots.length; i++)
          HumanPlayerSetup(
            founderName: 'Mensch$i',
            gender: 0,
            countrySlot: humanSlots[i],
            dorfName: 'Stadt$i',
          ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 2026,
    ));

GameEvent ev(String type, int slot, [Map<String, dynamic>? payload]) =>
    GameEvent(
      year: 1000,
      slot: slot,
      type: type,
      visibility: EventVisibility.public,
      payload: payload ?? const {},
    );

void main() {
  group('recap bookkeeping (online test 2026-12-04)', () {
    test('O3: what others did during the own turn is owed afterwards', () {
      final state = freshGame(humanSlots: [1, 2]);
      state.events.add(ev('birth', 3)); // before the turn: seen at its start
      state.turnStartEvent = state.events.length;
      state.events
        ..add(ev('buildingBuilt', 1, {'x': 1, 'y': 1, 'building': 1}))
        ..add(ev('wedding', 1, {'a': 'A', 'b': 'B', 'aId': 1, 'bId': 2}));
      markRecapAfterTurn(state, 1);
      state.events.add(ev('birth', 4));

      final recap = recapEventsFor(state, 1);
      expect(recap.map((e) => e.type), ['wedding', 'birth'],
          reason: 'own building left out, the answer kept, nothing older');
    });

    test('O3: an unknown turn start holds nothing back', () {
      final state = freshGame();
      state.events.add(ev('wedding', 2));
      markRecapAfterTurn(state, 1);
      expect(recapEventsFor(state, 1), isEmpty);
    });

    test('O4: a war round report keeps the other news owed', () {
      final state = freshGame(humanSlots: [1, 2]);
      state.events
        ..add(ev('birth', 5))
        ..add(ev('battle', 2, {'defenderSlot': 1}))
        ..add(ev('wedding', 6));
      markRecapAfterWarRound(state, 1);
      state.events.add(ev('battle', 1, {'defenderSlot': 2}));

      expect(
          recapEventsFor(state, 1, owed: false).map((e) => e.type), ['battle'],
          reason: 'the next round report: only the new round');
      expect(recapEventsFor(state, 1).map((e) => e.type),
          ['birth', 'wedding', 'battle'],
          reason: 'the year recap gets the skipped news, not old battles');

      markRecapAfterWarRound(state, 1); // a second round keeps the start
      expect(state.recapHeld[1], 0);
      markRecapCaughtUp(state, 1);
      expect(recapEventsFor(state, 1), isEmpty);
      expect(state.recapHeld, isEmpty);
    });

    test('the new fields survive JSON', () {
      final state = freshGame();
      state.recapHeld[1] = 7;
      state.turnStartEvent = 9;
      final back = GameState.fromJson(state.toJson());
      expect(back.recapHeld, {1: 7});
      expect(back.turnStartEvent, 9);
      expect(visibleStateFor(back, 2).recapHeld, isEmpty);
    });
  });

  group('election display data (online test 2026-12-04)', () {
    test('O9: a human bribe tells the bribed human elector', () {
      final state = startGame(freshGame(humanSlots: [1, 2]), Rng(1)).state;
      state.year = 1010;
      state.realm(1).titleClass = 8; // human finalist
      state.realm(3).titleClass = 8; // AI finalist
      state.realm(1).treasury = 5000;
      state.kurfuerstenIds
        ..clear()
        ..addAll([
          state.realm(1).rulerId!,
          state.realm(2).rulerId!,
          state.realm(3).rulerId!,
        ]);
      final rngBefore = state.rngSeed;
      maybeStartElection(state, Office.kaiser, Rng(3), []);
      advanceElection(state, Rng(3), []);
      final bribe =
          state.pendingDecisions.singleWhere((d) => d.type == 'electionBribe');
      final result = applyAction(
          state,
          ResolveDecision(slot: 1, decisionId: bribe.id, choice: {
            'gifts': [
              {'electorId': state.realm(2).rulerId, 'amount': 300},
            ],
          }),
          Rng(rngBefore));
      final received = result.events
          .where((e) => e.type == 'bribeReceived' && e.payload['from'] == 1)
          .single;
      expect(received.slot, 2);
      expect(received.visibility, EventVisibility.owner);
      expect(received.payload['amount'], 300);
      expect(
          received.payload['name'], state.person(state.realm(1).rulerId)!.name);
    });

    test('U8: the result carries the votes, a tie its count', () {
      final state = startGame(freshGame(), Rng(1)).state;
      final ids = [
        for (var slot = 2; slot <= 6; slot++) state.realm(slot).rulerId!
      ];
      ActiveElection election(Map<int, int> votes) => ActiveElection(
            office: Office.kaiser,
            finalistIds: [ids[0], ids[1]],
            electorIds: ids,
            bribesDone: {ids[0], ids[1]},
            votes: votes,
          );
      state.activeElection = election({
        ids[0]: ids[0],
        ids[1]: ids[1],
        ids[2]: ids[0],
        ids[3]: ids[0],
        ids[4]: ids[1],
      });
      final events = <GameEvent>[];
      advanceElection(state, Rng(1), events);
      final crowned = events.singleWhere((e) => e.type == 'crowned');
      expect(crowned.payload['votes'], 3);
      expect(crowned.payload['votesAgainst'], 2);

      state.activeElection = election({
        ids[0]: ids[0],
        ids[1]: ids[1],
        ids[2]: -1,
        ids[3]: ids[0],
        ids[4]: ids[1],
      });
      final tie = <GameEvent>[];
      advanceElection(state, Rng(1), tie);
      expect(tie.single.type, 'electionTie');
      expect(tie.single.payload['votes'], 2);
    });

    test('U1: a wedding a player agreed to is marked', () {
      final state = startGame(freshGame(humanSlots: [1, 2]), Rng(1)).state;
      final a = state.person(state.realm(1).rulerId)!;
      final b = state.person(state.realm(2).rulerId)!;
      final events = <GameEvent>[];
      marry(state, a, b, events, consented: true);
      expect(events.single.payload['consented'], isTrue);
      final plain = <GameEvent>[];
      marry(state, a, b, plain);
      expect(plain.single.payload.containsKey('consented'), isFalse);
    });
  });
}
