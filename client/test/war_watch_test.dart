import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/game_session.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/war_panel.dart';

/// Berta (slot 2) in an online duel; the test plays the server.
class _FakeLive implements LiveGameSession {
  _FakeLive(this.master);

  gc.GameState master;
  Object? error;
  Completer<void> _change = Completer();

  /// Publishes a server-side change.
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
  DateTime? get turnDeadline => null;

  @override
  int get yourSlot => 2;

  @override
  String? get awaitedName => 'Anna';

  bool yourTurn = false;

  @override
  bool get awaitingRemote => !yourTurn;

  @override
  Future<bool> waitForChange({required bool Function() accept}) async {
    await _change.future;
    final e = error;
    if (e != null) {
      error = null;
      throw e;
    }
    if (!accept()) return false;
    _seen = gc.visibleStateFor(master, 2);
    yourTurn = gc.warActingSlot(master) == 2;
    return true;
  }

  @override
  Future<gc.ActionResult> apply(gc.PlayerAction action) =>
      throw StateError('a watcher must not act');

  @override
  void restore(gc.GameState snapshot) {}

  @override
  Future<List<gc.GameEvent>> endWarRound(int slot) =>
      throw StateError('a watcher must not act');

  @override
  Future<List<gc.GameEvent>> endTurnAndAdvance() =>
      throw StateError('a watcher must not act');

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
  // A strip of land the armies can cross.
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

void main() {
  late MapGame game;

  Future<_FakeLive> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final session = _FakeLive(_duel());
    await tester.pumpWidget(
      RepaintBoundary(
        child: MaterialApp(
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
      ),
    );
    await tester.tap(find.text('Spielen'));
    await tester.pump();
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
    return session;
  }

  testWidgets('watches the opponent on the map, then plays there', (
    tester,
  ) async {
    final session = await open(tester);
    expect(
      find.text('Anna zieht …').evaluate().isEmpty,
      isTrue,
      reason: 'the realm is named too',
    );
    expect(find.textContaining('Anna ('), findsOneWidget);
    // The war panel's own button; the (disabled) main button below shares
    // the label since "Zug beenden" became "Runde beenden".
    Finder warEndRound() => find.descendant(
      of: find.byType(WarPanel),
      matching: find.text('Runde beenden'),
    );
    expect(warEndRound(), findsNothing);

    session.push(_annaMarches);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(game.replaying, isTrue);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(game.replaying, isFalse);
    expect(find.byType(GameWidget<MapGame>), findsOneWidget);

    // Anna ends her round: the same screen unlocks.
    session.push((s) => gc.handWarRoundOver(s, 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(warEndRound(), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a lost connection is shown and recovers', (tester) async {
    final session = await open(tester);
    session.error = ApiError(0, 'offline', failure: ApiFailure.offline);
    session.push();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Verbindung wird'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    session.push(_annaMarches);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Verbindung wird'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('reports the end of the war, then hands back', (tester) async {
    final session = await open(tester);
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
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Spielen'), findsOneWidget);
  });

  testWidgets('the watcher keeps the own view and cannot act', (tester) async {
    final controller = GameController(_FakeLive(_duel()));
    expect(controller.watchingWar, isTrue);
    expect(controller.currentSlot, 2);
    expect(controller.readOnly, isTrue);
    expect(controller.handoffPending, isFalse);
    final t = controller.state.realm(2).troops.single;
    final result = await controller.applyWarAction(
      gc.WarMarch(slot: 2, unitIndex: 0, x: t.x - 1, y: t.y),
    );
    expect(result.events, isEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WarPanel(controller: controller)),
      ),
    );
    expect(find.byType(FilledButton), findsNothing);
    controller.dispose();
  });
}
