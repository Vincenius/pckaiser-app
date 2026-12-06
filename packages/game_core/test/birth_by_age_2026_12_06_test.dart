import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// 2026-12-06: modern births go by the mother's age, and a birth can bring
/// twins, more often the older the mother.
GameState _game({bool human = true}) => startGame(
      newGame(GameSetup(
        humans: [
          if (human)
            HumanPlayerSetup(
              founderName: 'Otto',
              gender: 0,
              countrySlot: 1,
              dorfName: 'Burg',
            ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
      )),
      Rng(1),
    ).state;

/// Weds slot 1's ruler to a commoner of [wifeAge] (before this year's
/// birthday) and returns the bride.
Person _wed(GameState s, int wifeAge) {
  final ruler = s.persons[s.realm(1).rulerId]!;
  final wife = createCommonerSpouse(s, ruler, Rng(3))..age = wifeAge;
  marry(s, ruler, wife, []);
  return wife;
}

void main() {
  test('the chance follows the mother age bands, none from 50 on', () {
    expect(birthChancePercentFor(14), birthChancePercents.first);
    expect(birthChancePercentFor(22), 50);
    expect(birthChancePercentFor(42), 28);
    expect(birthChancePercentFor(49), birthChancePercents.last);
    expect(birthChancePercentFor(50), 0);
    expect(birthChancePercentFor(70), 0);
    expect(twinChancePercentFor(20), lessThan(twinChancePercentFor(37)));
    expect(twinChancePercentFor(50), 0);
    expect(birthChancePercents.length, birthChanceAgeLimits.length);
    expect(twinChancePercents.length, birthChanceAgeLimits.length);
  });

  test('a young mother has children more often than an older one', () {
    int births(int wifeAge) {
      var n = 0;
      for (var seed = 0; seed < 2000; seed++) {
        final s = _game();
        _wed(s, wifeAge);
        final before = s.persons.length;
        runDynastyPhase(s, 1, Rng(seed * 7919), []);
        if (s.persons.length > before) n++;
      }
      return n;
    }

    // Ages 21/41/60 turn 22/42/61 before the roll: 50 %, 28 %, 0 %.
    expect(births(21), inInclusiveRange(930, 1070));
    expect(births(41), inInclusiveRange(490, 630));
    expect(births(60), 0);
  });

  test('twins come now and then, as two named children of both parents', () {
    var twins = 0;
    for (var seed = 0; seed < 4000; seed++) {
      final s = _game(human: false);
      final wife = _wed(s, 37);
      final father = s.persons[wife.spouseId]!;
      final before = s.nextPersonId;
      final events = <GameEvent>[];
      runDynastyPhase(s, 1, Rng(seed * 7919), events);
      final born = [
        for (var id = before; id < s.nextPersonId; id++)
          if (s.persons[id]?.age == 0) s.persons[id]!,
      ];
      if (born.length < 2) continue;
      twins++;
      expect(born, hasLength(2));
      expect(born.first.name, isNot(born.last.name));
      for (final child in born) {
        expect(father.childrenIds, contains(child.id));
        expect(wife.childrenIds, contains(child.id));
      }
      final birth = events.singleWhere((e) => e.type == 'birth');
      expect(birth.payload['child'], born.first.name);
      expect(birth.payload['twin'], born.last.name);
    }
    // 40 % births × 3 % twins at 38 ≈ 48 in 4000.
    expect(twins, inInclusiveRange(25, 75));
  });

  test('human twins are named one by one and announced together', () {
    for (var seed = 0;; seed++) {
      final s = _game();
      _wed(s, 37);
      runDynastyPhase(s, 1, Rng(seed * 7919), []);
      final asks =
          s.pendingDecisions.where((d) => d.type == 'childName').toList();
      if (asks.length < 2) continue;
      expect(asks.first.payload['twinId'], asks.last.payload['childId']);
      expect(asks.last.payload['twinId'], asks.first.payload['childId']);

      // Naming the second first: nothing announced yet.
      var r = applyAction(
          s,
          ResolveDecision(
              slot: 1, decisionId: asks.last.id, choice: {'name': 'Zweit'}),
          Rng(1));
      expect(r.events.where((e) => e.type == 'birth'), isEmpty);
      r = applyAction(
          r.state,
          ResolveDecision(
              slot: 1, decisionId: asks.first.id, choice: {'name': 'Erst'}),
          Rng(1));
      final birth = r.events.singleWhere((e) => e.type == 'birth');
      expect(birth.payload['child'], 'Erst');
      expect(birth.payload['twin'], 'Zweit');
      return;
    }
  });

  test('a twin who dies unnamed does not swallow the announcement', () {
    for (var seed = 0;; seed++) {
      final s = _game();
      _wed(s, 37);
      runDynastyPhase(s, 1, Rng(seed * 7919), []);
      final asks =
          s.pendingDecisions.where((d) => d.type == 'childName').toList();
      if (asks.length < 2) continue;
      var r = applyAction(
          s,
          ResolveDecision(
              slot: 1, decisionId: asks.first.id, choice: {'name': 'Erst'}),
          Rng(1));
      final state = r.state;
      final dead = state.persons[asks.last.payload['childId'] as int]!;
      handleDeath(state, dead, Rng(1), []);
      r = applyAction(
          state,
          ResolveDecision(
              slot: 1, decisionId: asks.last.id, choice: {'name': 'Zweit'}),
          Rng(1));
      final birth = r.events.singleWhere((e) => e.type == 'birth');
      expect(birth.payload['child'], 'Erst');
      expect(birth.payload.containsKey('twin'), isFalse);
      return;
    }
  });

  test('statistics count twins as two births', () {
    final s = _game();
    for (final twin in ['Zweit', null]) {
      s.events.add(GameEvent(
        year: s.year,
        slot: 1,
        type: 'birth',
        visibility: EventVisibility.public,
        payload: {'child': 'Erst', if (twin != null) 'twin': twin},
      ));
    }
    final stats = recordStats(PlayerStats(), s,
            gameKey: s.gameId,
            seat: StatsSeat.human(0),
            context: const StatsContext(),
            date: '2026-12-06')
        .stats;
    expect(stats.counter(StatKey.births), 3);
  });
}
