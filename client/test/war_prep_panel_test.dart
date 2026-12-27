import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:flame/game.dart';
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/tile_labels.dart' show tileLocation;
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/screens/map_viewer_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart' show promptDecisionsFor;
import 'package:pckaiser/widgets/war_panel.dart';

/// The war-preparation panel must stay a SLIM bottom dock: it sits over
/// the map while the player lines up their army, and used to stack three
/// explanatory paragraphs above its controls (user report 2026-08-13 —
/// "viel zu viel Text"). It now shows a header line, ONE status line and
/// the two controls; the explanation lives behind the header's ⓘ.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalGameSession> prepSession(WidgetTester tester) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_warprep_');
      session = await LocalGameSession.create(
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
          seed: 7,
        ),
        saves: SaveService(tmp),
      );
    });
    addTearDown(() => tmp.delete(recursive: true));
    final state = session.state;
    // A preparation window this seat has already answered (live command),
    // with one army to line up.
    state
        .realm(1)
        .troops
        .add(
          gc.Troop(
            name: 'Heerhaufen',
            men: 500,
            troopClass: gc.TroopClass.infanterie,
            quality: gc.TroopQuality.regular,
            garrisonCounted: false,
            x: 3,
            y: 3,
          ),
        );
    state.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      phase: gc.WarPhase.preparation,
      planAnsweredSlots: {1},
      planSlots: {
        1: const [0],
      },
    );
    return session;
  }

  Future<GameController> prepController(WidgetTester tester) async =>
      GameController(await prepSession(tester));

  testWidgets('the preparation panel is a header, one status line and the '
      'controls — the explanation sits behind the ⓘ', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);

    final controller = await prepController(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // The panel's hosts (game screen, map viewer) rebuild it on every
          // controller notification — a unit pick only shows up that way.
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Align(
              alignment: Alignment.bottomCenter,
              child: WarPanel(controller: controller),
            ),
          ),
        ),
      ),
    );

    // Header names both sides, the status line the (local) start rule.
    expect(find.textContaining('gegen'), findsOneWidget);
    expect(
      find.text('Der Krieg beginnt, sobald beide Seiten bereit sind.'),
      findsOneWidget,
    );
    // Command mode + stance section, no prose paragraphs.
    expect(find.text('Selbst führen'), findsOneWidget);
    expect(find.text('Computer führt'), findsOneWidget);
    expect(find.text('Truppenhaltung'), findsOneWidget);
    expect(find.textContaining('Die Haltung gilt'), findsNothing);
    // The panel must leave the map the bulk of the screen. (The test font
    // renders every glyph as a square, so text-heavy rows measure taller
    // here than on a device — the budget is generous on purpose.)
    expect(tester.getSize(find.byType(WarPanel)).height, lessThan(260));

    // The full explanation is one tap away.
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Führung:'), findsOneWidget);
  });

  // `[DESIGNED 2026-08-24, user request]` With an agreed appointment the
  // status line also names WHO opens the war, so a player who booked a
  // slot knows whether the first move is theirs.
  testWidgets('an agreed start names the side that moves first', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);

    final controller = await prepController(tester);
    final state = controller.state;
    // A duel between two live humans with a fixed start.
    state.dynasty(2).status = gc.DynastyStatus.human;
    state.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      phase: gc.WarPhase.preparation,
      planAnsweredSlots: {1, 2},
      planSlots: {
        1: const [0],
        2: const [0],
      },
      scheduledStartMs: DateTime.utc(2026, 6, 1, 20).millisecondsSinceEpoch,
    );
    Future<void> pumpPanel() => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Align(
              alignment: Alignment.bottomCenter,
              child: WarPanel(controller: controller),
            ),
          ),
        ),
      ),
    );
    await pumpPanel();

    // Round 0 opens with the attacker — this seat.
    expect(find.textContaining('du ziehst zuerst'), findsOneWidget);

    // Handing the seat's own side to the autopilot moves the opening to
    // the opponent, and the line follows.
    controller.state.activeWar!.autoSlots.add(1);
    await pumpPanel();
    expect(find.textContaining('du ziehst zuerst'), findsNothing);
    expect(find.textContaining('zieht zuerst'), findsOneWidget);
  });

  testWidgets('picking a troop offers its stance under its name', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);

    final controller = await prepController(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // The panel's hosts (game screen, map viewer) rebuild it on every
          // controller notification — a unit pick only shows up that way.
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Align(
              alignment: Alignment.bottomCenter,
              child: WarPanel(controller: controller),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Wähle eine Truppe, auch auf der Karte.'), findsOneWidget);
    await tester.tap(find.textContaining('Heerhaufen'));
    await tester.pumpAndSettle();
    expect(find.text('Heerhaufen: '), findsOneWidget);
    expect(find.text('Halten'), findsOneWidget);
    expect(find.text('Angreifen'), findsOneWidget);
  });

  testWidgets('both-human wars offer mobilizing for the own side', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 900);
    addTearDown(tester.view.reset);

    final controller = await prepController(tester);
    controller.state.realm(1).treasury = 10000;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Align(
              alignment: Alignment.bottomCenter,
              child: WarPanel(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mobilmachen'));
    await tester.pumpAndSettle();
    final hire = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Söldner anwerben'),
        matching: find.byType(ListTile),
      ),
    );
    expect(hire.enabled, isTrue);

    await controller.applyIrreversible(
      gc.HireSoeldner(slot: 1, men: 10, name: 'S'),
    );
    expect(controller.state.realm(1).troops, hasLength(2));
    expect(controller.canUndo, isFalse);
  });

  testWidgets('mobilizing on the own turn stays undoable', (tester) async {
    final controller = await prepController(tester);
    final realm = controller.state.realm(1);
    realm.treasury = 100000;
    // Room in the quarters: the test army would fill them.
    realm.troops.removeLast();
    final before = realm.troops.length;
    await tester.runAsync(
      () => controller.applyUndoable(
        gc.RecruitTroops(
          slot: 1,
          men: 10,
          troopClass: gc.TroopClass.infanterie,
          name: 'R',
          x: realm.capitalX,
          y: realm.capitalY,
        ),
      ),
    );
    expect(controller.state.realm(1).troops, hasLength(before + 1));
    expect(controller.canUndo, isTrue);
    controller.undo();
    expect(controller.state.realm(1).troops, hasLength(before));
  });

  testWidgets('"mobilize first" leaves the war plan open', (tester) async {
    final controller = await prepController(tester);
    controller.state.pendingDecisions.add(
      gc.PendingDecision(
        id: 'warplan-1',
        type: 'warPlan',
        decidingSlot: 1,
        payload: {'attackerSlot': 1, 'defenderSlot': 2, 'role': 'attacker'},
      ),
    );
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    final done = promptDecisionsFor(context, controller, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erst mobilmachen'));
    await tester.pumpAndSettle();
    await done;
    expect(controller.state.pendingDecisions, hasLength(1));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the picked march target is stored and shown as a place', (
    tester,
  ) async {
    final controller = await prepController(tester);
    final troops = controller.state.realm(1).troops;
    troops.last.stance = gc.TroopStance.attack;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => WarPanel(controller: controller),
          ),
        ),
      ),
    );
    controller.selectWarUnit(troops.length - 1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auf Karte wählen'));

    final map = controller.state.map;
    final index = List.generate(
      map.owner.length,
      (i) => i,
    ).firstWhere((i) => map.isLandAt(i % map.width, i ~/ map.width));
    final x = index % map.width;
    final y = index ~/ map.width;
    await tester.runAsync(() => controller.resolveTilePick(x, y));
    await tester.pumpAndSettle();

    final troop = controller.state.realm(1).troops.last;
    expect((troop.stanceTargetX, troop.stanceTargetY), (x, y));
    expect(
      find.text('Marschziel: ${tileLocation(controller.visibleState, x, y)}'),
      findsOneWidget,
    );
  });

  gc.Troop troopAt(String name, int x, int y) => gc.Troop(
    name: name,
    men: 500,
    troopClass: gc.TroopClass.infanterie,
    quality: gc.TroopQuality.regular,
    garrisonCounted: false,
    x: x,
    y: y,
  );

  Future<void> settle(WidgetTester tester) async {
    // The Flame map never settles.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  MapGame mapOf(WidgetTester tester) => tester
      .widget<GameWidget<MapGame>>(find.byType(GameWidget<MapGame>))
      .game!;

  testWidgets('map taps walk through a stack, then clear the selection', (
    tester,
  ) async {
    final controller = await prepController(tester);
    final troops = controller.state.realm(1).troops
      ..clear()
      ..addAll([troopAt('A', 3, 3), troopAt('B', 4, 3), troopAt('C', 3, 3)]);
    expect(controller.selectPrepTroopAt(3, 3), isTrue);
    expect(controller.selectedWarUnit, 0);
    expect(controller.selectPrepTroopAt(3, 3), isTrue);
    expect(controller.selectedWarUnit, 2);
    expect(controller.selectPrepTroopAt(3, 3), isFalse);
    expect(controller.selectedWarUnit, isNull);

    // A selection elsewhere starts the stack from its first troop, and an
    // empty tile leaves the selection alone.
    controller.selectPrepTroopAt(4, 3);
    expect(controller.selectPrepTroopAt(3, 3), isTrue);
    expect(controller.selectedWarUnit, 0);
    expect(controller.selectPrepTroopAt(9, 9), isFalse);
    expect(controller.selectedWarUnit, 0);

    controller.state.activeWar = null;
    expect(controller.selectPrepTroopAt(3, 3), isFalse);
    expect(troops, hasLength(3));
  });

  testWidgets('the selection follows the unit, not its list position', (
    tester,
  ) async {
    final controller = await prepController(tester);
    final troops = controller.state.realm(1).troops
      ..clear()
      ..addAll([
        troopAt('A', 3, 3)..id = 11,
        troopAt('B', 4, 3)..id = 12,
        troopAt('C', 5, 3)..id = 13,
      ]);
    controller.selectWarUnit(2);
    // A unit before it leaves the list (destroyed in battle).
    troops.removeAt(0);
    expect(controller.selectedWarUnit, 1);
    // The selected unit itself is gone: nothing is selected, the ring must
    // not jump to another unit.
    troops.removeAt(1);
    expect(controller.selectedWarUnit, isNull);
  });

  testWidgets('the collapsed panel still orders the selected troop', (
    tester,
  ) async {
    final controller = await prepController(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => WarPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    expect(find.text('Angreifen'), findsNothing);

    controller.selectPrepTroopAt(3, 3);
    await tester.pumpAndSettle();
    expect(find.text('Truppenhaltung'), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.text('Angreifen'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(
      controller.state.realm(1).troops[controller.selectedWarUnit!].stance,
      gc.TroopStance.attack,
    );
  });

  testWidgets('the list scrolls to a troop selected on the map', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final controller = await prepController(tester);
    controller.state.realm(1).troops
      ..clear()
      ..addAll([for (var i = 0; i < 12; i++) troopAt('Trupp$i', 3 + i, 3)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => WarPanel(controller: controller),
          ),
        ),
      ),
    );
    final chip = find.ancestor(
      of: find.textContaining('Trupp11'),
      matching: find.byType(ChoiceChip),
    );
    expect(chip.hitTestable(), findsNothing);
    controller.selectPrepTroopAt(14, 3);
    await tester.pumpAndSettle();
    expect(chip.hitTestable(), findsOneWidget);
  });

  /// Own land with a single own troop, for taps that need a real tile.
  (int, int) loneTroop(gc.GameState state) {
    final index = state.map.owner.indexOf(1);
    final (x, y) = (index % state.map.width, index ~/ state.map.width);
    state.realm(1).troops
      ..clear()
      ..add(troopAt('Heerhaufen', x, y));
    return (x, y);
  }

  testWidgets('the off-turn viewer selects troops by tapping the map', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final session = await prepSession(tester);
    final (x, y) = loneTroop(session.state);
    session.state.realm(1).troops.single.stance = gc.TroopStance.attack;
    await tester.pumpWidget(
      MaterialApp(home: MapViewerScreen(session: session, viewerSlot: 1)),
    );
    await settle(tester);
    final game = mapOf(tester);
    game.onTileTap!(x, y);
    await settle(tester);
    expect(game.selectedTile, (x, y));
    expect(find.text('Heerhaufen: '), findsOneWidget);

    // Picking a march target takes the tap, even on an own troop's tile.
    await tester.tap(find.text('Auf Karte wählen'));
    await settle(tester);
    await tester.runAsync(() async {
      game.onTileTap!(x, y);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(session.state.realm(1).troops.single.stanceTargetX, x);
    expect(game.selectedTile, (x, y));

    // The next tap is free again: no further troop here, so it deselects.
    game.onTileTap!(x, y);
    await settle(tester);
    expect(game.selectedTile, isNull);
  });

  testWidgets('in the own turn the tap after the last troop opens the tile', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final session = await prepSession(tester);
    final (x, y) = loneTroop(session.state);
    await tester.pumpWidget(
      MaterialApp(home: GameScreen.online(session: session)),
    );
    await settle(tester);
    // Pass the handoff screen (hot-seat only; a single human skips it)
    // and close the year report after it.
    if (find.text('Zug beginnen').evaluate().isNotEmpty) {
      await tester.tap(find.text('Zug beginnen'));
    }
    await settle(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await settle(tester);
    final game = mapOf(tester);
    game.onTileTap!(x, y);
    await settle(tester);
    expect(game.selectedTile, (x, y));
    expect(find.byType(BottomSheet), findsNothing);
    game.onTileTap!(x, y);
    await settle(tester);
    expect(game.selectedTile, isNull);
    expect(find.byType(BottomSheet), findsOneWidget);
  });
}
