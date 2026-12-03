import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Online duel scheduling (2026-07-08, user-designed): live sides of a
/// human-vs-human war may propose start times in their `warPlan` answer
/// ('slots': epoch ms UTC; 0 = "as soon as both answered"). The earliest
/// common proposal becomes `war.scheduledStartMs`; no overlap keeps the
/// online fallback (half the turn timer — the server arms the deadline).
void main() {
  PendingDecision planOf(GameState state, int slot) => state.pendingDecisions
      .singleWhere((d) => d.type == 'warPlan' && d.decidingSlot == slot);

  void answer(GameState state, int slot, Map<String, dynamic> choice) =>
      applyActionInPlace(
          state,
          ResolveDecision(
              slot: slot, decisionId: planOf(state, slot).id, choice: choice),
          Rng(1));

  /// Revises an already-given plan (2026-08-09) — the same payload, but as
  /// an action instead of a decision answer.
  void plan(GameState state, int slot,
          {required bool auto, List<int>? slots}) =>
      applyActionInPlace(
          state, WarPrepPlan(slot: slot, auto: auto, slots: slots), Rng(1));

  test('the earliest common slot becomes the agreed start', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    answer(state, 1, {
      'auto': false,
      'slots': [3000, 1000, 2000],
    });
    expect(war.scheduledStartMs, isNull,
        reason: 'no agreement before both sides answered');

    answer(state, 2, {
      'auto': false,
      'slots': [2000, 4000],
    });
    expect(war.scheduledStartMs, 2000, reason: 'earliest common proposal wins');

    // A scheduled (non-zero) agreement still WAITS online — the server
    // arms the deadline at the agreed instant and the sweep starts it.
    resolveWarPreparation(state, Rng(1), <GameEvent>[],
        waitWhenAllManual: true);
    expect(war.phase, WarPhase.preparation);
    resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
    expect(war.phase, WarPhase.rounds);
    expect(war.autoSlots, isEmpty);
  });

  test('a "sofort" agreement (a current-hour instant) still waits online', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    // "sofort" is the top of the answering side's current hour — a concrete
    // instant, not a sentinel. Both propose it; it becomes the agreed start.
    const sofort = 1000;
    answer(state, 1, {
      'auto': false,
      'slots': [sofort, 5000],
    });
    answer(state, 2, {
      'auto': false,
      'slots': [sofort],
    });
    expect(war.scheduledStartMs, sofort,
        reason: 'the earliest common instant wins — no special 0 sentinel');

    // Online (both live): the duel no longer starts in this request. The
    // server arms the deadline at the (already-past "sofort") instant and
    // the sweep fires it — there is no immediate-start sentinel anymore.
    resolveWarPreparation(state, Rng(1), <GameEvent>[],
        waitWhenAllManual: true);
    expect(war.phase, WarPhase.preparation);
    resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
    expect(war.phase, WarPhase.rounds);
    expect(war.autoSlots, isEmpty);
  });

  test('no overlap (or one-sided proposals) leaves the fallback in charge', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    answer(state, 1, {
      'auto': false,
      'slots': [1000, 2000],
    });
    answer(state, 2, {'auto': false}); // proposes nothing
    expect(war.scheduledStartMs, isNull);

    resolveWarPreparation(state, Rng(1), <GameEvent>[],
        waitWhenAllManual: true);
    expect(war.phase, WarPhase.preparation,
        reason: 'no agreement → wait for the fallback deadline');
    resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
    expect(war.phase, WarPhase.rounds);
  });

  // `[DESIGNED 2026-10-04, user request]` A delegated side has no say in
  // the start: the live side's own times set it, and online the war never
  // starts "right now" just because the opponent delegated.
  test('one live side: its own earliest time is the start, online waits', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    answer(state, 1, {
      'auto': false,
      'slots': [3000, 1000],
    });
    // The defender delegates; their (nonsensical) slots are ignored.
    answer(state, 2, {
      'auto': true,
      'slots': [2000],
    });
    expect(war.planSlots.containsKey(2), isFalse);
    expect(war.scheduledStartMs, 1000,
        reason: 'the live side\'s earliest offer becomes the start');

    resolveWarPreparation(state, Rng(1), <GameEvent>[],
        waitWhenAllManual: true);
    expect(war.phase, WarPhase.preparation,
        reason: 'the live player planned for 1000 — no start "now"');
    resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
    expect(war.phase, WarPhase.rounds);
  });

  test('one live side without times waits for the fallback deadline', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    answer(state, 1, {'auto': true});
    answer(state, 2, {'auto': false});
    expect(war.scheduledStartMs, isNull);
    resolveWarPreparation(state, Rng(1), <GameEvent>[],
        waitWhenAllManual: true);
    expect(war.phase, WarPhase.preparation);

    // Without a turn timer (and without a time) it still starts at once.
    resolveWarPreparation(state, Rng(1), <GameEvent>[]);
    expect(war.phase, WarPhase.rounds);
  });

  group('StartWarNow (2026-10-04)', () {
    test('the sole live side may start at once', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));

      answer(state, 1, {
        'auto': false,
        'slots': [5000],
      });
      expect(canStartWarNow(state, 1), isFalse,
          reason: 'the defender may still choose to command live');
      answer(state, 2, {'auto': true});
      expect(canStartWarNow(state, 1), isTrue);
      expect(canStartWarNow(state, 2), isFalse,
          reason: 'the delegated side has no say in the start');
      expect(() => applyActionInPlace(state, StartWarNow(slot: 2), Rng(1)),
          throwsA(isA<ActionException>()));

      applyActionInPlace(state, StartWarNow(slot: 1), Rng(1));
      expect(war.phase, WarPhase.rounds);
      expect(war.actingSlot, 1);
    });

    test('rejected while both command live', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      startWar(state, 1, 2, Rng(1));
      answer(state, 1, {'auto': false});
      answer(state, 2, {'auto': false});
      expect(canStartWarNow(state, 1), isFalse);
      expect(() => applyActionInPlace(state, StartWarNow(slot: 1), Rng(1)),
          throwsA(isA<ActionException>()));
    });

    test('JSON roundtrip', () {
      final a = PlayerAction.fromJson(StartWarNow(slot: 3).toJson());
      expect(a, isA<StartWarNow>());
      expect(a.slot, 3);
    });
  });

  test('toggling Live/Auto never starts the war before its deadline', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));

    answer(state, 1, {
      'auto': false,
      'slots': [1000],
    });
    answer(state, 2, {
      'auto': false,
      'slots': [2000],
    });
    expect(war.scheduledStartMs, isNull, reason: 'no common time');

    for (final auto in [true, false, true]) {
      plan(state, 2, auto: auto);
      resolveWarPreparation(state, Rng(1), <GameEvent>[],
          waitWhenAllManual: true);
      expect(war.phase, WarPhase.preparation,
          reason: 'auto=$auto must not start the war early');
    }
    expect(war.scheduledStartMs, 1000,
        reason: 'defender delegated → the attacker\'s own time counts');
    plan(state, 2, auto: false);
    expect(war.scheduledStartMs, isNull,
        reason: 'both live again → only a common time counts');
  });

  test('scheduling fields survive the JSON roundtrip; old saves default', () {
    final state = _game(humanSlots: const [1, 2]);
    _prepareWar(state, 1, 2);
    final war = startWar(state, 1, 2, Rng(1));
    war.planSlots[1] = [1000, 2000];
    war.scheduledStartMs = 2000;
    war.actedSlots.add(1);

    final revived = ActiveWar.fromJson(war.toJson());
    expect(revived.planSlots, {
      1: [1000, 2000],
    });
    expect(revived.scheduledStartMs, 2000);
    expect(revived.actedSlots, {1});

    // A pre-scheduling save (no such keys) loads with empty defaults.
    final legacyJson = war.toJson()
      ..remove('planSlots')
      ..remove('scheduledStartMs')
      ..remove('actedSlots')
      ..remove('planAnsweredSlots');
    final legacy = ActiveWar.fromJson(legacyJson);
    expect(legacy.planSlots, isEmpty);
    expect(legacy.scheduledStartMs, isNull);
    expect(legacy.actedSlots, isEmpty);
    expect(legacy.planAnsweredSlots, isEmpty);

    // planAnsweredSlots (2026-08-09) is DERIVED for a save from a build
    // that predates it: a side that had proposed times (or delegated)
    // obviously answered its warPlan.
    final midLegacy =
        ActiveWar.fromJson(war.toJson()..remove('planAnsweredSlots'));
    expect(midLegacy.planAnsweredSlots, {1});
  });

  // `[DESIGNED 2026-08-09, user request]` The plan stays REVISABLE for the
  // whole preparation window (`WarPrepPlan`): switch between live command
  // and autopilot, and widen/narrow the offered times until they overlap.
  group('revising the plan during the preparation window', () {
    test('both sides widen their offers until a time matches', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));

      answer(state, 1, {
        'auto': false,
        'slots': [1000],
      });
      answer(state, 2, {
        'auto': false,
        'slots': [2000],
      });
      expect(war.scheduledStartMs, isNull, reason: 'no common time yet');
      // Both answered, both live: online the duel waits for the fallback.
      resolveWarPreparation(state, Rng(1), <GameEvent>[],
          waitWhenAllManual: true);
      expect(war.phase, WarPhase.preparation);

      // The defender adds the attacker's time — now they agree.
      plan(state, 2, auto: false, slots: [2000, 1000]);
      expect(war.scheduledStartMs, 1000);

      // ...and the attacker withdraws it again: back to the fallback.
      plan(state, 1, auto: false, slots: const []);
      expect(war.scheduledStartMs, isNull);
    });

    test('a delegated side may take the field again before the war starts', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));

      answer(state, 1, {'auto': true}); // attacker delegates
      expect(war.autoSlots, {1});
      // Second thoughts: command live after all, with a time proposal.
      plan(state, 1, auto: false, slots: [1000]);
      expect(war.autoSlots, isEmpty);
      expect(war.planSlots[1], [1000]);

      answer(state, 2, {
        'auto': false,
        'slots': [1000],
      });
      expect(war.scheduledStartMs, 1000,
          reason: 'the revised side counts as live and schedules');
      resolveWarPreparation(state, Rng(1), <GameEvent>[],
          waitWhenAllManual: true);
      expect(war.phase, WarPhase.preparation,
          reason: 'a both-live duel waits for its appointment');
    });

    test('delegating after an appointment was fixed keeps the start time', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));

      answer(state, 1, {
        'auto': false,
        'slots': [1000],
      });
      answer(state, 2, {
        'auto': false,
        'slots': [1000],
      });
      expect(war.scheduledStartMs, 1000);

      // The defender hands the war to the autopilot after the fact. The
      // appointment must SURVIVE: the live attacker planned for it and
      // would otherwise miss a duel started "right now".
      plan(state, 2, auto: true);
      expect(war.autoSlots, {2});
      expect(war.scheduledStartMs, 1000);
      // The offer itself is KEPT: a delegated side does not schedule (the
      // recompute skips it), but discarding the times made a plain
      // Auto→Live toggle destroy the appointment the two had agreed on —
      // the panel sends no `slots` when it only flips the command mode.
      expect(war.planSlots[2], [1000]);
      resolveWarPreparation(state, Rng(1), <GameEvent>[],
          waitWhenAllManual: true);
      expect(war.phase, WarPhase.preparation,
          reason: 'the agreed start outranks the one-live-side early start');

      // Toggling back to live command restores the appointment unchanged.
      plan(state, 2, auto: false);
      expect(war.autoSlots, isEmpty);
      expect(war.scheduledStartMs, 1000);

      resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
      expect(war.phase, WarPhase.rounds);
    });

    test('both sides see who has already chosen', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));

      expect(war.planAnsweredSlots, isEmpty);
      answer(state, 1, {'auto': false});
      expect(war.planAnsweredSlots, {1});
      // The flag lives in the shared war state, so it survives the
      // hidden-information filter for the OPPONENT's view too (their
      // pending decision itself is filtered out).
      final asDefender = visibleStateFor(state, 2);
      expect(asDefender.activeWar!.planAnsweredSlots, {1});
      expect(asDefender.pendingDecisions.map((d) => d.decidingSlot), [2]);
    });

    test('a revision is rejected once the war rounds run', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));
      answer(state, 1, {'auto': false});
      answer(state, 2, {'auto': false});
      resolveWarPreparation(state, Rng(1), <GameEvent>[]);
      expect(war.phase, WarPhase.rounds);

      expect(
          () => applyActionInPlace(
              state, WarPrepPlan(slot: 1, auto: true), Rng(1)),
          throwsA(isA<ActionException>()));
    });

    test('the opponent\'s proposed times are visible to both sides', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      startWar(state, 1, 2, Rng(1));
      answer(state, 1, {
        'auto': false,
        'slots': [1000, 2000],
      });

      // The defender's filtered view carries the attacker's offer, so the
      // time picker can highlight the times the enemy already accepted.
      final asDefender = visibleStateFor(state, 2);
      expect(asDefender.activeWar!.planSlots[1], [1000, 2000]);
    });

    test('bystanders see the agreed start but not the proposals', () {
      final state = _game(humanSlots: const [1, 2, 3]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));
      for (final slot in [1, 2]) {
        answer(state, slot, {
          'auto': false,
          'slots': [1000],
        });
      }
      expect(war.scheduledStartMs, 1000);

      final seen = visibleStateFor(state, 3).activeWar!;
      expect(seen.scheduledStartMs, 1000);
      expect(seen.planSlots, isEmpty);
    });
  });

  // `[DESIGNED 2026-08-24, user request]` The preparation panel names the
  // opening mover next to the agreed start, so the answer must be
  // available BEFORE the rounds begin — and must equal what
  // `beginWarRounds` then actually picks.
  group('warFirstActingSlot', () {
    test('the attacker opens, and beginWarRounds agrees', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));
      expect(war.phase, WarPhase.preparation);
      expect(warFirstActingSlot(state), 1);

      answer(state, 1, {'auto': false});
      answer(state, 2, {'auto': false});
      beginWarRounds(state, Rng(1));
      expect(war.actingSlot, 1);
      expect(warFirstActingSlot(state), 1);
    });

    test('a delegated attacker hands the opening to the defender', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      final war = startWar(state, 1, 2, Rng(1));
      answer(state, 1, {'auto': true});
      expect(warFirstActingSlot(state), 2,
          reason: 'the autopilot side is never awaited');

      // ...and switching back takes it over again — the panel line follows
      // every revision.
      plan(state, 1, auto: false);
      expect(warFirstActingSlot(state), 1);
      expect(war.autoSlots, isEmpty);
    });

    test('a fully delegated war has no live opener', () {
      final state = _game(humanSlots: const [1, 2]);
      _prepareWar(state, 1, 2);
      startWar(state, 1, 2, Rng(1));
      answer(state, 1, {'auto': true});
      answer(state, 2, {'auto': true});
      expect(warFirstActingSlot(state), isNull);
    });

    test('no war, no opener', () {
      expect(warFirstActingSlot(_game()), isNull);
    });
  });
}

GameState _game({List<int> humanSlots = const [1]}) => startGame(
      newGame(GameSetup(
        humans: [
          for (var i = 0; i < humanSlots.length; i++)
            HumanPlayerSetup(
                founderName: 'Mensch$i',
                gender: 0,
                countrySlot: humanSlots[i],
                dorfName: 'Stadt$i'),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
      )),
      Rng(7),
    ).state;

/// Gives both slots a standing army and a shared border — war
/// declarations require troops + neighborship (same fixture as
/// bugfix_v28_test.dart).
void _prepareWar(GameState state, int a, int b) {
  state.year = 1010;
  for (final slot in [a, b]) {
    final realm = state.realm(slot);
    if (realm.troops.isEmpty) {
      realm.troops.add(Troop(
          name: 'Heer$slot',
          men: 100,
          troopClass: TroopClass.infanterie,
          quality: TroopQuality.regular,
          garrisonCounted: false,
          x: realm.capitalX,
          y: realm.capitalY));
    }
  }
  if (state.map.realmNeighbors(a).contains(b)) return;
  final map = state.map;
  outer:
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) {
        continue;
      }
      for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
        if (map.inBounds(x + dx, y + dy) && map.ownerAt(x + dx, y + dy) == a) {
          map.owner[map.index(x, y)] = b;
          state.realm(b).tileCount[Building.none]++;
          break outer;
        }
      }
    }
  }
  expect(state.map.realmNeighbors(a), contains(b));
}
