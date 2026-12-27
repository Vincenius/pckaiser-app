import 'dart:io';

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/screens/map_viewer_screen.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/game_session.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/online_game_session.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart' show formatWarStartTime;

/// Online UX fixes from the 2026-12-04 test match: war start line, waiting
/// room settings, no start screen after "Zug spielen", war jump in the
/// viewer, explanation for an eliminated seat.

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  Map<String, dynamic> view;

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async =>
      view;

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async => {
    'unread': 0,
    'contacts': const [],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeService implements OnlineService {
  _FakeService(this.api);
  @override
  final ApiClient api;
  @override
  String? get playerId => 'p5';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An online seat whose turn it is; the "server" is a local session.
class _OnlineTurn implements GameSession {
  _OnlineTurn(this._inner);

  final LocalGameSession _inner;

  @override
  gc.GameState get state => _inner.state;
  @override
  bool get isOnline => true;
  @override
  bool get canUndo => false;
  @override
  int? get turnTimeoutHours => 24;
  @override
  DateTime? get turnDeadline => null;
  @override
  bool get awaitingRemote => false;
  @override
  Future<gc.ActionResult> apply(gc.PlayerAction action) => _inner.apply(action);
  @override
  void restore(gc.GameState snapshot) => _inner.restore(snapshot);
  @override
  Future<List<gc.GameEvent>> endWarRound(int slot) => _inner.endWarRound(slot);
  @override
  Future<List<gc.GameEvent>> endTurnAndAdvance() => _inner.endTurnAndAdvance();
  @override
  Future<void> resumeAfterWar() => _inner.resumeAfterWar();
  @override
  Future<void> save() async {}
}

void main() {
  setUp(() => appLocale.value = 'de');

  gc.GameState game(List<int> slots) => gc.newGame(
    gc.GameSetup(
      humans: [
        for (final slot in slots)
          gc.HumanPlayerSetup(
            founderName: 'P$slot',
            gender: 1,
            countrySlot: slot,
            dorfName: 'D$slot',
          ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 42,
    ),
  );

  Map<String, dynamic> activeView(
    gc.GameState state, {
    required String deadline,
    List<int> mine = const [5],
  }) => {
    'id': 'ABCDE',
    'status': 'active',
    'your_turn': false,
    'your_slot': 5,
    'awaited_player_id': 'p1',
    'awaited_slot': 1,
    'turn_deadline': deadline,
    'players': [
      {
        'player_id': 'p1',
        'display_name': 'Bernd',
        'dynasty_index': 1,
        'controlled_slots': [1],
      },
      {
        'player_id': 'p5',
        'display_name': 'Anna',
        'dynasty_index': 5,
        'controlled_slots': mine,
      },
    ],
    'state': state.toJson(),
  };

  Future<void> show(WidgetTester tester, Map<String, dynamic> view) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: OnlineMatchScreen(
          service: _FakeService(_FakeApi(view)),
          matchId: 'ABCDE',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Alternates real-async turns with fake-clock pumps until the Flame map
  /// has loaded.
  Future<MapGame> loadMap(WidgetTester tester) async {
    MapGame? map;
    for (var i = 0; i < 600 && (map == null || !map.isLoaded); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      final widgets = find.byType(GameWidget<MapGame>).evaluate();
      if (widgets.isNotEmpty) {
        map = (widgets.first.widget as GameWidget<MapGame>).game;
      }
    }
    expect(map?.isLoaded, isTrue);
    return map!;
  }

  group('war start line', () {
    gc.GameState preparing() => game([1, 3, 5])
      ..activeWar = gc.ActiveWar(
        attackerSlot: 1,
        defenderSlot: 3,
        phase: gc.WarPhase.preparation,
      );

    testWidgets('a start time that has passed is not shown', (tester) async {
      final past = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      await show(
        tester,
        activeView(preparing(), deadline: past.toIso8601String()),
      );
      expect(
        find.textContaining('${tr('online.warStartLabel')}:'),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a future start time is shown like everywhere else', (
      tester,
    ) async {
      final future = DateTime.now().toUtc().add(const Duration(hours: 3));
      await show(
        tester,
        activeView(preparing(), deadline: future.toIso8601String()),
      );
      expect(
        find.text(
          '${tr('online.warStartLabel')}: '
          '${formatWarStartTime(future.millisecondsSinceEpoch)}',
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('the waiting room lists the match settings and the host', (
    tester,
  ) async {
    await show(tester, {
      'id': 'ABCDE',
      'status': 'waiting',
      'your_turn': false,
      'creator_id': 'p1',
      'players': [
        {'player_id': 'p1', 'display_name': 'Bernd', 'dynasty_index': 1},
        {'player_id': 'p5', 'display_name': 'Anna', 'dynasty_index': 5},
      ],
      'settings': {
        'turn_timeout_hours': 24,
        'war_round_timeout': 600,
        'reformation_year': 1025,
        'ottoman_year': 1045,
        'war_start_year': 1012,
        'ai_difficulty': 'schwer',
        'map_size': 'mittel',
      },
      'state': null,
    });
    expect(find.text(tr('online.settingsTitle')), findsOneWidget);
    // A two-column value list (label · value), not running text.
    String? valueOf(String label) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(Row),
      );
      for (final t in tester.widgetList<Text>(
        find.descendant(of: row.first, matching: find.byType(Text)),
      )) {
        if (t.data != label) return t.data;
      }
      return null;
    }

    expect(valueOf(tr('uxl.host')), 'Bernd');
    expect(valueOf(tr('setup.mapSizeLabel')), tr('setup.mapSizeMedium'));
    // No realm count sent: the map size's default.
    expect(valueOf(tr('uxl.realms')), '20');
    expect(valueOf(tr('online.turnTimeLimit')), '24\u00A0h');
    expect(valueOf(tr('online.warTurnTime')), '10\u00A0min');
    expect(valueOf(tr('setup.warStartYearLabel')), '1012');
    expect(valueOf(tr('setup.reformationYearLabel')), '1025');
    expect(valueOf(tr('setup.ottomanInvasionLabel')), '1045');
    expect(valueOf(tr('setup.aiStrengthLabel')), tr('setup.aiHard'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an eliminated seat learns it can watch or leave', (
    tester,
  ) async {
    final state = game([1, 5]);
    await show(
      tester,
      activeView(
        state,
        deadline: DateTime.now().toUtc().toIso8601String(),
        mine: const [],
      ),
    );
    expect(find.text(tr('online.eliminatedTitle')), findsOneWidget);
    expect(find.text(tr('online.eliminatedBody')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(Card),
        matching: find.text(tr('online.leaveGame')),
      ),
    );
    await tester.pumpAndSettle();
    // Nothing is handed to the computer any more.
    expect(find.text(tr('online.leaveEliminatedBody')), findsOneWidget);
    expect(find.text(tr('online.leaveActiveBody')), findsNothing);
    await tester.tap(find.text(tr('cancel')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the viewer jumps to the fighting from the war line', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final state = game([1, 5])
      ..activeWar = gc.ActiveWar(attackerSlot: 1, defenderSlot: 3);
    final session = OnlineGameSession(
      api: _FakeApi(const {}),
      matchId: 'WARJMP',
      playerId: 'p5',
      view: {'your_slot': 5, 'your_turn': false, 'state': state.toJson()},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapViewerScreen(
          session: session,
          viewerSlot: 5,
          warStatus: 'Krieg: A gegen B',
        ),
      ),
    );
    final map = await loadMap(tester);
    final seat = state.realm(3);
    final target = Offset(
      (seat.capitalX + 0.5) * tileSize,
      (seat.capitalY + 0.5) * tileSize,
    );
    double distance() {
      final p = map.camera.viewfinder.position;
      return (Offset(p.x, p.y) - target).distance;
    }

    final before = distance();
    expect(before, greaterThan(tileSize));
    await tester.tap(find.text('Krieg: A gegen B'));
    await tester.pump();
    // As close as the map edge lets the camera go.
    expect(distance(), lessThan(before / 2));
    await tester.pumpWidget(const SizedBox());
  });

  group('online turn start', () {
    late Directory tmp;
    late _OnlineTurn session;

    Future<void> create(WidgetTester tester) async {
      await tester.runAsync(() async {
        tmp = await Directory.systemTemp.createTemp('pckaiser_turnstart_');
        session = _OnlineTurn(
          await LocalGameSession.create(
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
          ),
        );
      });
      addTearDown(() => tmp.delete(recursive: true));
    }

    testWidgets('"Zug spielen" opens the turn without the start screen', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      await create(tester);
      await tester.pumpWidget(
        MaterialApp(home: GameScreen.online(session: session)),
      );
      final map = await loadMap(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(tr('yourTurn')), findsNothing);
      expect(find.text(tr('onlineYourTurn')), findsNothing);
      // The turn report opened by itself, on the own royal seat.
      expect(find.byType(Dialog), findsWidgets);
      expect(map.focusedSlot, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a turn that comes back on the open map keeps the blocker', (
      tester,
    ) async {
      await create(tester);
      final controller = GameController(session);
      // The screen skips the first one; the returning turn raises it again.
      expect(controller.handoffPending, isTrue);
      controller.confirmHandoff();
      controller.beginOnlineTurn();
      expect(controller.handoffPending, isTrue);
      controller.dispose();
    });
  });
}
