import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Landfrieden and outlawry (2027-01-01).
void main() {
  /// Year 1020, slot 5 is Kaiser. Slots 1, 2, 3, 5 all border each other.
  GameState world({
    List<int> humans = const [1],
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
            Rng(1))
        .state;
    state
      ..year = 1020
      ..currentPlayer = 5;
    // A strip of land in which each realm owns one tile in every pair.
    final map = state.map;
    final land = [
      for (var i = 0; i < map.owner.length; i++)
        if (!map.isWaterAt(i % map.width, i ~/ map.width) &&
            map.owner[i] == World.niemand)
          i,
    ];
    final pairs = [
      for (final a in [1, 2, 3, 5])
        for (final b in [1, 2, 3, 5])
          if (a < b) (a, b),
    ];
    for (final i in land) {
      if (pairs.isEmpty) break;
      if (i % map.width + 1 < map.width &&
          land.contains(i + 1) &&
          map.owner[i] == World.niemand &&
          map.owner[i + 1] == World.niemand) {
        final (a, b) = pairs.removeLast();
        map.owner[i] = a;
        map.owner[i + 1] = b;
      }
    }
    for (final s in [1, 2, 3, 5]) {
      state.realm(s)
        ..popularity = 90
        ..treasury = 50000;
      state.persons[state.realm(s).rulerId]!.age = 30;
    }
    state.kaiserId = state.realm(5).rulerId;
    state.kaiserChronicle.add(ChronicleRecord(
        name: 'K', accessionYear: 1019, personId: state.kaiserId, slot: 5));
    return state;
  }

  /// In force 1021–1023, now 1021.
  GameState inForce({List<int> humans = const [1]}) {
    final s =
        applyAction(world(humans: humans), ProclaimLandfrieden(slot: 5), Rng(1))
            .state;
    s.year++;
    advanceLandfrieden(s, []);
    return s;
  }

  ActionResult attack(GameState s, int from, int to) {
    s.currentPlayer = from;
    if (s.realm(from).troops.isEmpty) {
      s.realm(from).troops.add(Troop(
          name: 'T',
          men: 50,
          troopClass: 1,
          quality: 1,
          garrisonCounted: false,
          x: s.realm(from).capitalX,
          y: s.realm(from).capitalY));
    }
    return applyAction(s, DeclareWar(slot: from, targetSlot: to), Rng(3));
  }

  GameState peace(GameState s) => s
    ..activeWar = null
    ..pendingDecisions.removeWhere((d) => d.type.startsWith('war'));

  test('runs a fixed time from the next year, then pauses', () {
    final r = applyAction(world(), ProclaimLandfrieden(slot: 5), Rng(1));
    final s = r.state;
    expect(r.events.single.type, 'landfriedenProclaimed');
    expect(landfriedenInForce(s), isFalse);
    final active = <int>[], allowed = <int>[], events = <GameEvent>[];
    for (s.year = 1021; s.year < 1029; s.year++) {
      advanceLandfrieden(s, events);
      if (landfriedenInForce(s)) active.add(s.year);
      if (landfriedenBlocker(s, s.realm(5)) == null) allowed.add(s.year);
    }
    expect(active, [1021, 1022, 1023]);
    expect(allowed, [1027, 1028]);
    expect(events.map((e) => (e.type, e.year)), [('landfriedenEnded', 1024)]);
    expect(s.realm(5).popularity, 90 - 3 * landfriedenPopularityCost);
  });

  test('not by others, not after an own war, pause outlives the Kaiser', () {
    final s = world();
    expect(landfriedenBlocker(s, s.realm(1)), isNotNull);
    for (final (year, free) in [(1020, false), (1019, false), (1018, true)]) {
      s.realm(5).lastAttackYear = year;
      expect(landfriedenBlocker(s, s.realm(5)) == null, free, reason: '$year');
    }
    final next = applyAction(s, ProclaimLandfrieden(slot: 5), Rng(1)).state;
    next.kaiserId = next.realm(1).rulerId;
    next.year = 1022;
    advanceLandfrieden(next, []);
    expect(next.landfrieden, isNull);
    expect(landfriedenBlocker(next, next.realm(1)), contains('1027'));
    final c = world(ruleset: Ruleset.classic);
    expect(() => applyAction(c, ProclaimLandfrieden(slot: 5), Rng(1)),
        throwsA(isA<ActionException>()));
  });

  test('a war costs what two would', () {
    final calm = world();
    expect(warPrice(calm, calm.realm(1), 2), (popularity: 5, weariness: 1));
    final s = inForce();
    expect(warPrice(s, s.realm(1), 2), (popularity: 15, weariness: 2));
    s.realm(1).recentWars = 1;
    expect(warPrice(s, s.realm(1), 2), (popularity: 25, weariness: 3 - 1));
    s.realm(1).recentWars = 0;
    final after = attack(s, 1, 2).state;
    expect(after.realm(1).popularity, 75);
    expect(after.realm(1).recentWars, 2);
    expect(after.realm(1).lastAttackYear, 1021);
  });

  test('Muslims stand outside, but the Kaiser is always bound', () {
    final s = inForce();
    s.dynasty(2).religion = Religion.moslemisch;
    expect(breaksLandfrieden(s, 1, 2), isFalse);
    expect(breaksLandfrieden(s, 2, 1), isFalse);
    expect(breaksLandfrieden(s, 1, 5), isTrue);
    s.dynasty(5).religion = Religion.moslemisch;
    expect(breaksLandfrieden(s, 5, 1), isTrue);
  });

  test('a computer Kaiser outlaws, others attack for free, he pays', () {
    final r = attack(inForce(), 1, 2);
    expect(r.events.map((e) => e.type),
        containsAllInOrder(['landfriedenBroken', 'outlawed']));
    final s = r.state;
    expect(outlawedUntil(s, 1), 1021 + outlawYears);
    expect(warPrice(s, s.realm(3), 1), (popularity: 0, weariness: 0));
    expect(breaksLandfrieden(s, 3, 1), isFalse);
    expect(warPrice(s, s.realm(5), 1), (popularity: 5, weariness: 1));
    expect(canBeFavourite(s, 1), isFalse);
    // The ban outlives the peace, then ends.
    s.year = 1024;
    advanceLandfrieden(s, []);
    expect(landfriedenInForce(s), isFalse);
    expect(outlawedUntil(s, 1), 1024);
    s.year = 1025;
    advanceLandfrieden(s, []);
    expect(s.landfrieden, isNull);
  });

  test('striking back is allowed and costs the normal price', () {
    final s = peace(attack(inForce(), 1, 2).state);
    s.landfrieden!.outlaws.clear();
    expect(breaksLandfrieden(s, 2, 1), isFalse);
    expect(warPrice(s, s.realm(2), 1), (popularity: 5, weariness: 1));
    expect(breaksLandfrieden(s, 2, 3), isTrue);
  });

  test('a computer Kaiser spares his favourite', () {
    final s = inForce();
    s.favourites = Favourites(kaiserId: s.kaiserId!, shares: {1: 20});
    final r = attack(s, 1, 2);
    expect(r.events.map((e) => e.type), contains('breachPardoned'));
    expect(outlawedUntil(r.state, 1), isNull);
  });

  test('a human Kaiser decides; silence means the ban', () {
    for (final (choice, banned) in [
      ({'outlaw': true}, true),
      ({'outlaw': false}, false),
      (<String, dynamic>{}, true),
    ]) {
      final s = attack(inForce(humans: [1, 5]), 1, 2).state;
      final d = s.pendingDecisions.singleWhere((d) => d.type == 'outlaw');
      expect(d.decidingSlot, 5);
      expect(outlawedUntil(s, 1), isNull);
      final after = applyAction(
              GameState.fromJson(s.toJson()),
              ResolveDecision(slot: 5, decisionId: d.id, choice: choice),
              Rng(1))
          .state;
      expect(outlawedUntil(after, 1) != null, banned, reason: '$choice');
      expect(after.pendingDecisions.where((d) => d.type == 'outlaw'), isEmpty);
    }
  });

  test('a stale decision of a fallen Kaiser does nothing', () {
    final s = attack(inForce(humans: [1, 5]), 1, 2).state;
    final d = s.pendingDecisions.singleWhere((d) => d.type == 'outlaw');
    s.kaiserId = s.realm(3).rulerId;
    final after = applyAction(
        s, ResolveDecision(slot: 5, decisionId: d.id, choice: {}), Rng(1));
    expect(after.events, isEmpty);
  });

  test('a Kaiser who breaks it pays, ends it and can be deposed at once', () {
    final s = inForce(humans: [1, 5]);
    s.kurfuerstenIds
      ..clear()
      ..addAll([
        for (final i in [1, 2, 3, 5]) s.realm(i).rulerId!
      ]);
    expect(depositionBlocker(s, 1), isNotNull, reason: 'crowned 1019');
    final r = attack(s, 5, 2);
    final after = r.state;
    expect(r.events.singleWhere((e) => e.type == 'landfriedenBroken').payload,
        containsPair('byKaiser', true));
    expect(after.realm(5).popularity, 90 - 2 - 15);
    expect(after.landfrieden, isNull);
    expect(after.landfriedenAllowedFrom, 1027);
    expect(depositionBlocker(after, 1), isNull);
    after.currentPlayer = 1;
    final voted = applyAction(peace(after), DemandDeposition(slot: 1), Rng(1));
    expect(voted.state.depositionUnlocked, isFalse);
  });

  test('computers hire against an outlaw and send the men home', () {
    final s = inForce();
    s.landfrieden!.outlaws[1] = 1024;
    s.currentPlayer = 3;
    var attacked = false;
    for (var seed = 0; seed < 30 && !attacked; seed++) {
      final r = runAiTurn(s, 3, Rng(seed));
      attacked = r.events.any((e) =>
          e.type == 'warDeclared' &&
          e.slot == 3 &&
          e.payload['targetSlot'] == 1);
      if (!attacked) continue;
      expect(r.events.map((e) => e.type), contains('soeldnerHired'));
      final after = peace(r.state);
      expect(after.realm(3).troops.where((t) => t.name == 'Reichsheer'),
          isNotEmpty);
      after.landfrieden!.outlaws.clear();
      after.realm(3).warThisYear = false;
      final home = runAiTurn(after, 3, Rng(1)).state;
      expect(
          home.realm(3).troops.where((t) => t.name == 'Reichsheer'), isEmpty);
    }
    expect(attacked, isTrue);
  });

  test('survives a save; older saves load', () {
    final s = attack(inForce(), 1, 2).state..depositionUnlocked = true;
    final back = GameState.fromJson(s.toJson());
    expect(back.landfrieden!.toJson(), s.landfrieden!.toJson());
    expect(s.copy().landfrieden!.toJson(), s.landfrieden!.toJson());
    expect(back.depositionUnlocked, isTrue);
    expect(back.realm(1).lastAttackYear, 1021);
    expect(PlayerAction.fromJson(ProclaimLandfrieden(slot: 5).toJson()),
        isA<ProclaimLandfrieden>());
    final old = s.toJson()
      ..remove('landfrieden')
      ..remove('landfriedenAllowedFrom')
      ..remove('depositionUnlocked');
    expect(GameState.fromJson(old).landfrieden, isNull);
  });
}
