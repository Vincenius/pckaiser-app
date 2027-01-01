import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Deposing the Kaiser and the negotiation year before an election
/// (2027-01-01).
void main() {
  /// Year 1020; electors are the rulers of slots 1–5, slot 5 is Kaiser.
  GameState world({
    List<int> humans = const [1],
    int kaiserPopularity = 60,
    Ruleset ruleset = Ruleset.modern,
  }) {
    final state = startGame(
        newGame(GameSetup(
          humans: [
            for (final slot in humans)
              HumanPlayerSetup(
                  founderName: 'Mensch$slot',
                  gender: 0,
                  countrySlot: slot,
                  dorfName: 'Dorf$slot'),
          ],
          reformationYear: 1050,
          ottomanYear: 1060,
          seed: 7,
          ruleset: ruleset,
        )),
        Rng(1)).state;
    state.year = 1020;
    state.kurfuerstenIds
      ..clear()
      ..addAll([for (var s = 1; s <= 5; s++) state.realm(s).rulerId!]);
    for (var s = 1; s <= 5; s++) {
      state.persons[state.realm(s).rulerId]!.age = 30;
      state.realm(s).treasury = 1000;
    }
    state.kaiserId = state.realm(5).rulerId;
    state.kaiserChronicle.add(ChronicleRecord(
        name: 'K', accessionYear: 1011, personId: state.kaiserId, slot: 5));
    state.realm(5)
      ..popularity = kaiserPopularity
      ..treasury = 0;
    return state;
  }

  int ruler(GameState s, int slot) => s.realm(slot).rulerId!;

  ActionResult demand(GameState s, {Map<int, int> gifts = const {}}) =>
      applyAction(
          s,
          DemandDeposition(slot: 1, gifts: [
            for (final e in gifts.entries)
              (electorId: ruler(s, e.key), amount: e.value),
          ]),
          Rng(3));

  GameState answer(GameState s, String type, int slot,
          [Map<String, dynamic> choice = const {}]) =>
      applyAction(
              s,
              ResolveDecision(
                  slot: slot,
                  decisionId: s.pendingDecisions
                      .singleWhere(
                          (d) => d.type == type && d.decidingSlot == slot)
                      .id,
                  choice: choice),
              Rng(4))
          .state;

  group('deposition', () {
    test('bought electors throw the Kaiser out', () {
      final s = world();
      final r = demand(s, gifts: {2: 100, 3: 200});
      expect(r.state.kaiserId, isNull);
      expect(r.state.deposedKaiserId, ruler(s, 5));
      expect(r.state.depositionVote, isNull);
      expect(r.state.realm(1).treasury, 700);
      expect(r.state.realm(3).treasury, 1200);
      expect(r.state.kaiserChronicle.last.endYear, 1020);
      final e = r.events.singleWhere((e) => e.type == 'kaiserDeposed');
      expect((e.slot, e.payload['votes'], e.payload['votesAgainst']), (5, 3, 2));
    });

    test('without gifts the electors stay loyal to a popular Kaiser', () {
      final r = demand(world());
      expect(r.state.kaiserId, isNotNull);
      final e = r.events.singleWhere((e) => e.type == 'depositionFailed');
      expect((e.payload['votes'], e.payload['votesAgainst']), (1, 4));
    });

    test('an unpopular Kaiser falls without a single Taler', () {
      expect(
          demand(world(kaiserPopularity: depositionPopularity - 1))
              .state
              .kaiserId,
          isNull);
      expect(
          demand(world(kaiserPopularity: depositionPopularity)).state.kaiserId,
          isNotNull);
    });

    test('who may demand it, and when', () {
      final s = world();
      expect(depositionBlocker(s, 1), isNull);
      expect(depositionBlocker(s, 5), isNotNull, reason: 'the Kaiser himself');
      expect(depositionBlocker(s, 9), isNotNull, reason: 'no elector');
      final failed = demand(s).state;
      expect(depositionBlocker(failed, 2), isNotNull, reason: 'pause');
      failed.year += depositionPauseYears;
      expect(depositionBlocker(failed, 2), isNull);
      s.kaiserChronicle.last.endYear = 1012;
      s.kaiserChronicle.add(ChronicleRecord(
          name: 'K', accessionYear: 1018, personId: s.kaiserId, slot: 5));
      expect(depositionAllowedFrom(s), 1018 + depositionPauseYears);
      expect(() => demand(s), throwsA(isA<ActionException>()));
      s.kaiserId = null;
      expect(depositionBlocker(s, 1), isNotNull);
    });

    test('gifts over the treasury are refused, unusable ones dropped', () {
      final s = world();
      expect(() => demand(s, gifts: {2: 600, 3: 600}),
          throwsA(isA<ActionException>()));
      final r = demand(s, gifts: {5: 500, 9: 500, 2: -5});
      expect(r.state.realm(1).treasury, 1000);
    });

    test('a human Kaiser defends the throne, a human elector votes', () {
      var s = world(humans: [1, 2, 5]);
      s.realm(5).treasury = 1000;
      s = demand(s, gifts: {2: 50, 3: 100, 4: 100}).state;
      expect(s.kaiserId, isNotNull);
      expect(s.pendingDecisions.where((d) => d.type == 'depositionVote'),
          isEmpty, reason: 'the Kaiser answers first');
      s = GameState.fromJson(s.toJson()); // survives a save
      s = answer(s, 'depositionDefense', 5, {
        'gifts': [
          {'electorId': ruler(s, 3), 'amount': 300},
        ],
      });
      final ask =
          s.pendingDecisions.singleWhere((d) => d.type == 'depositionVote');
      expect((ask.payload['giftChallenger'], ask.payload['giftKaiser']),
          (50, 0));
      // 1 + 4 depose, 5 + 3 keep: slot 2 decides.
      expect(answer(s, 'depositionVote', 2, {'depose': true}).kaiserId, isNull);
      expect(answer(s, 'depositionVote', 2, {'depose': false}).kaiserId,
          isNotNull);
      expect(answer(s, 'depositionVote', 2).kaiserId, isNull,
          reason: 'no answer: the higher gift decides');
    });

    test('a vote whose Kaiser died is dropped with its decisions', () {
      final s = demand(world(humans: [1, 5])).state;
      s.kaiserId = null;
      expect(openDeposition(s), isNull);
      final after = answer(s, 'depositionDefense', 5);
      expect(after.pendingDecisions, isEmpty);
      runOfficePhase(after, Rng(1), []);
      expect(after.depositionVote, isNull);
    });

    test('foreign gifts and votes stay hidden', () {
      final s = demand(world(humans: [1, 5]), gifts: {2: 50}).state;
      final view = visibleStateFor(s, 5);
      expect(view.depositionVote!.gifts, isEmpty);
      expect(view.depositionVote!.votes, isEmpty);
      expect(s.depositionVote!.gifts, isNotEmpty);
    });

    test('the deposed Kaiser sits out the next election', () {
      final s = world(kaiserPopularity: 10);
      s.realm(5).titleClass = 8; // would be the first finalist
      final next = demand(s).state..year = 1021;
      runOfficePhase(next, Rng(2), []);
      expect(next.activeElection!.finalistIds, isNot(contains(ruler(s, 5))));
    });

    test('classic does not know it', () {
      final s = world(ruleset: Ruleset.classic);
      expect(() => demand(s), throwsA(isA<ActionException>()));
    });
  });

  group('negotiation year', () {
    /// Slots 1 (human) and 2 run for Kaiser, slots 3–5 vote.
    (GameState, List<GameEvent>) opened(
        {Ruleset ruleset = Ruleset.modern, List<int> humans = const [1]}) {
      final s = world(ruleset: ruleset, humans: humans)..kaiserId = null;
      s.realm(1).titleClass = 7;
      s.realm(2).titleClass = 7;
      // Exactly these five can be electors.
      for (var slot = 6; slot <= s.realmCount; slot++) {
        s.persons[s.realm(slot).rulerId]?.age = 5;
      }
      final events = <GameEvent>[];
      runOfficePhase(s, Rng(2), events);
      return (s, events);
    }

    test('the finalists are announced a year before the vote', () {
      final (s, events) = opened();
      expect(s.activeElection!.votingYear, 1021);
      expect(s.pendingDecisions, isEmpty);
      final e = events.singleWhere((e) => e.type == 'electionStarted');
      expect(e.payload['votingYear'], 1021);
      expect(e.payload['finalistSlots'], unorderedEquals([1, 2]));
      s.year = 1021;
      runOfficePhase(s, Rng(2), []);
      expect(s.pendingDecisions.map((d) => d.type), ['electionBribe']);
    });

    test('money, tiles and troops count for the elector', () {
      var (s, _) = opened();
      s.realm(1).troops
        ..clear()
        ..add(Troop(
            name: 'T',
            men: 20,
            troopClass: 1,
            quality: 2,
            garrisonCounted: true,
            x: s.realm(1).capitalX,
            y: s.realm(1).capitalY));
      s = applyAction(s, SendMoney(slot: 1, targetSlot: 3, amount: 300), Rng(1))
          .state;
      s = applyAction(
              s, TransferTroop(slot: 1, targetSlot: 3, unitIndex: 0), Rng(1))
          .state;
      expect(s.activeElection!.bribeFor(ruler(s, 3), ruler(s, 1)),
          300 + 20 * 2 * recruitCostPerMan);
      // Not a finalist, and not an elector: no effect.
      s = applyAction(s, SendMoney(slot: 4, targetSlot: 3, amount: 9), Rng(1))
          .state;
      s = applyAction(s, SendMoney(slot: 1, targetSlot: 9, amount: 9), Rng(1))
          .state;
      expect(s.activeElection!.bribes.length, 1);
      s.year = 1021;
      runOfficePhase(s, Rng(2), []);
      expect(s.pendingDecisions.single.payload['given']['${ruler(s, 3)}'], 500);
    });

    test('a tile counts with its settlement value', () {
      var (s, _) = opened();
      final giver = s.realm(1);
      // Slot 3 gets a foothold next to an own, empty field of slot 1.
      (int, int)? spot;
      for (var y = 0; y < s.map.height && spot == null; y++) {
        for (var x = 0; x < s.map.width - 1; x++) {
          if (s.map.ownerAt(x, y) == 1 &&
              (x != giver.capitalX || y != giver.capitalY) &&
              !giver.troops.any((t) => t.x == x && t.y == y) &&
              s.map.ownerAt(x + 1, y) != 1) {
            s.map.owner[s.map.index(x + 1, y)] = 3;
            spot = (x, y);
            break;
          }
        }
      }
      final value = settlementTileValue(s, s.map.buildingAt(spot!.$1, spot.$2));
      s = applyAction(
              s,
              TransferTile(slot: 1, targetSlot: 3, x: spot.$1, y: spot.$2),
              Rng(1))
          .state;
      expect(s.activeElection!.bribeFor(ruler(s, 3), ruler(s, 1)), value);
    });

    test('a lone remaining finalist is crowned without a vote', () {
      final (s, _) = opened();
      s.realm(2).rulerId = ruler(s, 3);
      s.year = 1021;
      final events = <GameEvent>[];
      runOfficePhase(s, Rng(2), events);
      expect(s.kaiserId, ruler(s, 1));
      expect(events.singleWhere((e) => e.type == 'crowned').payload['acclaimed'],
          isTrue);
    });

    test('classic votes at once', () {
      final (s, _) = opened(ruleset: Ruleset.classic);
      expect(s.activeElection?.votingYear ?? 0, 0);
      expect(s.pendingDecisions.map((d) => d.type), ['electionBribe']);
    });

    test('an election saved by an older version goes on', () {
      final json = ActiveElection(
          office: Office.kaiser, finalistIds: [1, 2], electorIds: [3]).toJson()
        ..remove('votingYear');
      expect(ActiveElection.fromJson(json).votingYear, 0);
    });
  });
}
