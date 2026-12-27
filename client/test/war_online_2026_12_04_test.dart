import 'dart:async';
import 'dart:io';

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/game_session.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/turn_report.dart';
import 'package:pckaiser/widgets/war_panel.dart';
import 'package:pckaiser/widgets/war_report.dart';
import 'package:pckaiser/widgets/war_status.dart';

/// Online test 2026-12-04, war part (O1, O2, O7, O8, O10, U3, U7).
///
/// Berta (slot 2) defends against Anna (slot 1) in an online duel; the
/// test plays the server.
class _FakeLive implements LiveGameSession {
  _FakeLive(this.master);

  gc.GameState master;
  Completer<void> _change = Completer();

  void push([void Function(gc.GameState)? change]) {
    if (change != null) {
      master = master.copy();
      change(master);
    }
    final waiting = _change;
    _change = Completer();
    waiting.complete();
  }

  late gc.GameState _seen = gc.visibleStateFor(master, 2);

  @override
  gc.GameState get state => _seen;

  @override
  bool get isOnline => true;

  @override
  bool get canUndo => false;

  @override
  int? get turnTimeoutHours => 24;

  @override
  DateTime? turnDeadline;

  @override
  int get yourSlot => 2;

  @override
  String? get awaitedName => 'Anna';

  late bool yourTurn = _berta(master);

  /// The war's acting side; without a war the year's player.
  static bool _berta(gc.GameState s) =>
      s.activeWar == null ? s.currentPlayer == 2 : gc.warActingSlot(s) == 2;

  @override
  bool get awaitingRemote => !yourTurn;

  @override
  Future<bool> waitForChange({required bool Function() accept}) async {
    await _change.future;
    if (!accept()) return false;
    _seen = gc.visibleStateFor(master, 2);
    yourTurn = _berta(master);
    return true;
  }

  @override
  Future<gc.ActionResult> apply(gc.PlayerAction action) async =>
      gc.ActionResult(state, const []);

  @override
  void restore(gc.GameState snapshot) {}

  @override
  Future<List<gc.GameEvent>> endWarRound(int slot) async => const [];

  @override
  Future<List<gc.GameEvent>> endTurnAndAdvance() async => const [];

  @override
  Future<void> resumeAfterWar() async {}

  @override
  Future<void> save() async {}
}

gc.GameState _duel() {
  final state = gc
      .startGame(
        gc.newGame(
          gc.GameSetup(
            humans: [
              for (final (i, name) in ['Anna', 'Berta'].indexed)
                gc.HumanPlayerSetup(
                  founderName: name,
                  gender: 1,
                  countrySlot: i + 1,
                  dorfName: name,
                ),
            ],
            reformationYear: 1020,
            ottomanYear: 1040,
            seed: 7,
          ),
        ),
        gc.Rng(7),
      )
      .state;
  state.currentPlayer = 1;
  state.pendingDecisions.clear();
  final map = state.map;
  final y = state.realm(2).capitalY.clamp(1, map.height - 2);
  for (var x = 2; x < 14; x++) {
    final i = map.index(x, y);
    map.terrain[i] = gc.Terrain.ebene;
    map.owner[i] = x < 8 ? 1 : 2;
    map.building[i] = gc.Building.none;
  }
  for (final (slot, x) in [(1, 3), (2, 12)]) {
    state.realm(slot).troops
      ..clear()
      ..add(
        gc.Troop(
          name: 'Heer$slot',
          men: 100,
          troopClass: gc.TroopClass.infanterie,
          quality: gc.TroopQuality.regular,
          garrisonCounted: false,
          x: x,
          y: y,
          id: slot,
        ),
      );
  }
  state.activeWar = gc.ActiveWar(
    attackerSlot: 1,
    defenderSlot: 2,
    actingSlot: 1,
    movesLeft: {
      1: [4],
      2: [4],
    },
  )..actedSlots.add(2);
  // Berta has seen everything up to the war.
  state.recapBaselines[2] = state.prunedEventCount + state.events.length;
  state.rebuildTroopMarkers();
  return state;
}

void _annaMarches(gc.GameState s) {
  final t = s.realm(1).troops.single;
  gc.applyActionInPlace(
    s,
    gc.WarMarch(slot: 1, unitIndex: 0, x: t.x + 3, y: t.y),
    gc.Rng(1),
  );
}

/// Anna raids one of Berta's fields.
void _annaPlunders(gc.GameState s) {
  final t = s.realm(1).troops.single;
  s.events.add(
    gc.GameEvent(
      year: s.year,
      slot: 1,
      type: 'plunder',
      visibility: gc.EventVisibility.public,
      payload: {
        'x': t.x,
        'y': t.y,
        'building': gc.Building.none,
        'victim': 2,
        'loot': 30,
        'killed': 36,
      },
    ),
  );
}

void main() {
  tearDown(() => appLocale.value = 'de');

  Future<(_FakeLive, MapGame)> open(
    WidgetTester tester,
    gc.GameState master,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final session = _FakeLive(master);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GameScreen.online(session: session),
                ),
              ),
              child: const Text('Spielen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Spielen'));
    await tester.pump();
    late MapGame game;
    for (var i = 0; i < 600; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      final widgets = find.byType(GameWidget<MapGame>).evaluate();
      if (widgets.isEmpty) continue;
      game = (widgets.first.widget as GameWidget<MapGame>).game!;
      if (game.isLoaded) break;
    }
    expect(game.isLoaded, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    return (session, game);
  }

  Finder inDialog(Finder matching) =>
      find.descendant(of: find.byType(AlertDialog), matching: matching);

  testWidgets('O1: after watching, a round report lists marches and raids', (
    tester,
  ) async {
    final (session, _) = await open(tester, _duel());
    session.push((s) {
      _annaMarches(s);
      _annaPlunders(s);
    });
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(AlertDialog), findsNothing, reason: 'still watching');

    session.push((s) => gc.handWarRoundOver(s, 1));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(inDialog(find.text(tr('war.roundReportTitle'))), findsOneWidget);
    expect(
      inDialog(find.textContaining(tr('war.enemyMovedTitle'))),
      findsOneWidget,
    );
    expect(
      inDialog(find.textContaining(tr('war.plunderKilled', {'count': 36}))),
      findsOneWidget,
      reason: 'raids on own fields were missing entirely',
    );
    await tester.tap(inDialog(find.byType(FilledButton)));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('O2: a war ending in the opponent\'s half shows its tally '
      'before the turn comes back', (tester) async {
    final (session, _) = await open(tester, _duel());
    session.push((s) {
      s.events.add(
        gc.GameEvent(
          year: s.year,
          slot: 0,
          type: 'peaceAgreed',
          visibility: gc.EventVisibility.public,
          participants: [1, 2],
          payload: {'summary': s.activeWar!.summary()},
        ),
      );
      s.activeWar = null;
      s.currentPlayer = 2;
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(inDialog(find.text(tr('war.summaryTitle'))), findsOneWidget);
    expect(
      find.text(tr('yourTurn')),
      findsNothing,
      reason: 'the tally comes first',
    );
    await tester.tap(inDialog(find.byType(FilledButton)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text(tr('yourTurn')), findsOneWidget);
  });

  group('O2: the turn report shows once per year', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_turn_report_');
    });
    tearDown(() => tmp.delete(recursive: true));

    testWidgets('a turn resuming after a war skips the year\'s report', (
      tester,
    ) async {
      final controller = await tester.runAsync(() async {
        final session = await LocalGameSession.create(
          slotName: 'Test',
          setup: gc.GameSetup(
            humans: [
              gc.HumanPlayerSetup(
                founderName: 'Anna',
                gender: 1,
                countrySlot: 1,
                dorfName: 'A',
              ),
            ],
            reformationYear: 1020,
            ottomanYear: 1040,
            seed: 42,
          ),
          saves: SaveService(tmp),
        );
        return GameController(session);
      });
      controller!.state.pendingDecisions.clear();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => showRecapAndDecisions(context, controller, 1),
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      );
      final year = controller.state.year;
      // The report's ledger head: the year, the realm beside it.
      final title = tr('game.anno', {'year': year});
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      // The report is a parchment page since 2026-12-04, no AlertDialog.
      Finder inReport(Finder matching) =>
          find.descendant(of: find.byType(TurnReportView), matching: matching);
      expect(inReport(find.textContaining(title)), findsOneWidget);
      await tester.tap(inReport(find.byType(FilledButton)).last);
      await tester.pumpAndSettle();
      expect(controller.turnReports.shown(1, year), isTrue);

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.textContaining(title), findsNothing);
      controller.dispose();
    });
  });

  group('O7: "still deciding" only with a missing plan answer', () {
    final war = {
      'attackerSlot': 1,
      'defenderSlot': 2,
      'phase': 'preparation',
      'planAnsweredSlots': [2],
      'scheduledStartMs': null,
    };

    test('a side that handed over has decided', () {
      final line = warStatusLine(war, awaitedName: 'Bernd', awaitedSlot: 2);
      expect(line, isNot(contains('Bernd')));
      expect(
        line,
        tr('online.warStartsAtDeadline', {
          'a': realmName(1),
          'b': realmName(2),
        }),
      );
    });

    test('a side without an answer still decides', () {
      expect(
        warStatusLine(war, awaitedName: 'Anna', awaitedSlot: 1),
        contains('Anna'),
      );
    });

    test(
      'without answers in the data (outsiders, list) the old line stays',
      () {
        final public = Map.of(war)..remove('planAnsweredSlots');
        expect(
          warStatusLine(public, awaitedName: 'Bernd', awaitedSlot: 2),
          contains('Bernd'),
        );
      },
    );
  });

  group('war panel', () {
    Future<GameController> panel(
      WidgetTester tester,
      void Function(gc.GameState) change, {
      DateTime? deadline,
    }) async {
      final master = _duel();
      change(master);
      final session = _FakeLive(master)..turnDeadline = deadline;
      final controller = GameController(session);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WarPanel(controller: controller)),
        ),
      );
      addTearDown(controller.dispose);
      return controller;
    }

    testWidgets('O8: a deliberate hand-over reads neutral', (tester) async {
      await panel(tester, (s) => s.activeWar!.autoSlots.add(2));
      expect(
        find.text(tr('war.autopilotBannerChosen', {'enemy': realmName(1)})),
        findsOneWidget,
      );
    });

    testWidgets('O8: a missed start says so', (tester) async {
      await panel(tester, (s) {
        s.activeWar!.autoSlots.add(2);
        s.activeWar!.noShowSlots.add(2);
      });
      expect(
        find.text(tr('war.autopilotBanner', {'enemy': realmName(1)})),
        findsOneWidget,
      );
    });

    testWidgets('O10: the opponent\'s wish from last round is shown', (
      tester,
    ) async {
      await panel(tester, (s) {
        s.activeWar!
          ..actingSlot = 2
          ..peaceWishedLastRound.add(1);
      });
      // A compact hint chip (design 2026-12-04); the full text behind it.
      await tester.tap(
        find.text(tr('uxw.hintEnemyWishedPeace', {'realm': realmName(1)})),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(tr('war.enemyWishedPeaceLastRound', {'realm': realmName(1)})),
        findsOneWidget,
      );
    });

    testWidgets('an opponent handed to the autopilot negotiates like the '
        'computer: its readiness for peace is shown', (tester) async {
      await panel(tester, (s) {
        final anna = s.realm(1).troops.single;
        s.activeWar!
          ..actingSlot = 2
          ..autoSlots.add(1)
          // Anna's army stands on its pre-war spot: the engine's §11.2
          // rule makes a delegated attacker accept peace at round end.
          ..snapshots[1] = [
            gc.UnitSnapshot(
              name: anna.name,
              x: anna.x,
              y: anna.y,
              unitId: anna.id,
            ),
          ];
      });
      expect(find.text(tr('uxw.hintEnemyWantsPeace')), findsOneWidget);
    });

    // Design 2026-12-04: opponent, round and clock moved from the panel
    // header into the war bar at the top.
    testWidgets('U3: the war clock runs in the war bar', (tester) async {
      final master = _duel()..activeWar!.actingSlot = 2;
      final session = _FakeLive(master)
        ..turnDeadline = DateTime.now().add(
          const Duration(minutes: 10, seconds: 2),
        );
      final controller = GameController(session);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WarBar(controller: controller, leading: const SizedBox()),
          ),
        ),
      );
      // The clock names its unit (design 2026-12-04, review 15/14).
      expect(find.text('10:01 min'), findsOneWidget);
      // Seen from the own side: "gegen X" or "X greift an".
      final war = master.activeWar!;
      final me = controller.liveWarSlot!;
      expect(
        find.text(
          war.attackerSlot == me
              ? tr('war.barAgainst', {'realm': realmName(war.defenderSlot)})
              : tr('war.barAttackedBy', {'realm': realmName(war.attackerSlot)}),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          tr('war.roundCounter', {'round': master.activeWar!.round + 1}),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('U6: the troops sheet explains the symbols and letters', (
      tester,
    ) async {
      await panel(tester, (s) => s.activeWar!.actingSlot = 2);
      await tester.tap(find.text(tr('war.troopsAction')));
      await tester.pumpAndSettle();
      expect(find.byType(WarLegend), findsOneWidget);
      // The strength symbol is an icon, never a glyph the font may lack.
      expect(find.byIcon(warStrengthIcon), findsWidgets);
      expect(find.textContaining('IK'), findsOneWidget);
    });
  });

  group('U7: joining an own army by tap', () {
    gc.GameState twoArmies() {
      final s = _duel();
      s.activeWar!
        ..actingSlot = 2
        ..movesLeft[2] = [4, 4];
      s
          .realm(2)
          .troops
          .add(
            gc.Troop(
              name: 'Reiter',
              men: 50,
              troopClass: gc.TroopClass.kavallerie,
              quality: gc.TroopQuality.regular,
              garrisonCounted: false,
              x: 10,
              y: s.realm(2).troops.first.y,
              id: 3,
            ),
          );
      return s;
    }

    test('offered while the selected army can still move', () {
      final s = twoArmies();
      final target = s.realm(2).troops[1];
      expect(canJoinWarUnit(s, 2, 0, target.x, target.y), isTrue);
    });

    test('not without moves left, nor onto its own tile', () {
      final s = twoArmies();
      final own = s.realm(2).troops[0];
      final target = s.realm(2).troops[1];
      expect(canJoinWarUnit(s, 2, 0, own.x, own.y), isFalse);
      s.activeWar!.movesLeft[2] = [0, 4];
      expect(canJoinWarUnit(s, 2, 0, target.x, target.y), isFalse);
    });
  });

  group('O1: opponent moves from the step log', () {
    test('one line per moved unit of the latest opposing half-round', () {
      final s = _duel();
      _annaMarches(s);
      final events = opponentMoveEvents(s, 2);
      expect(events.map((e) => e.type), ['enemyMoved']);
      expect(events.single.payload['x'], s.realm(1).troops.single.x);
    });

    test('a half-round without a step is reported as holding', () {
      final s = _duel();
      expect(opponentMoveEvents(s, 2).map((e) => e.type), ['enemyHolds']);
    });
  });
}
