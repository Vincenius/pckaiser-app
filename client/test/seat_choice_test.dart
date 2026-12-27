import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/map_viewer_screen.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart';

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  final Map<String, dynamic> view;
  int polls = 0;

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async {
    polls++;
    return view;
  }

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
  String? get playerId => 'me';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Slot 5 lost its royal seat and may choose between two Städte.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late (int, int) other;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_seat_');
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<LocalGameSession> lostSeatSession({bool twoHumans = true}) async {
    final session = await LocalGameSession.create(
      slotName: 'Test',
      setup: gc.GameSetup(
        humans: [
          for (final slot in twoHumans ? [1, 5] : [5])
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
      saves: SaveService(tmp),
    );
    final state = session.state;
    final map = state.map;
    final realm = state.realm(5);
    final spots = <(int, int)>[];
    for (var i = 0; i < map.owner.length && spots.length < 2; i++) {
      final (x, y) = (i % map.width, i ~/ map.width);
      if (map.owner[i] != gc.World.niemand || map.isWaterAt(x, y)) continue;
      map.owner[i] = 5;
      map.building[i] = gc.Building.stadt;
      spots.add((x, y));
    }
    map.owner[map.index(realm.capitalX, realm.capitalY)] = gc.World.niemand;
    gc.ensureRealmSeat(state, 5, gc.Rng(1), []);
    other = spots.firstWhere((s) => s != (realm.capitalX, realm.capitalY));
    return session;
  }

  (int, int) seatOf(gc.GameState state) =>
      (state.realm(5).capitalX, state.realm(5).capitalY);

  /// Lets the controller see a war of realms [a] and [b] that then ends.
  void fight(GameController controller, int a, int b) {
    controller.state.activeWar = gc.ActiveWar(attackerSlot: a, defenderSlot: b);
    controller.stateRefreshed();
    controller.state.activeWar = null;
  }

  test(
    'hot-seat: the war loser chooses before the paused turn goes on',
    () async {
      final session = await lostSeatSession();
      final controller = GameController(session);
      controller.confirmHandoff();
      var asked = 0;
      fight(controller, 1, 5);
      controller.askSeatChoice = (slot) async {
        asked++;
        expect(slot, 5);
        expect(controller.currentSlot, 5);
        expect(controller.handoffPending, isTrue);
        expect(controller.handoffToSlot, 5);
        controller.confirmHandoff();
        final done = promptSeatChoice(controller, slot);
        await controller.resolveTilePick(other.$1, other.$2);
        expect(await done, isTrue);
      };
      await controller.resumeAfterWar();

      expect(asked, 1);
      expect(seatOf(controller.state), other);
      expect(gc.hasOpenSeatChoice(controller.state, 5), isFalse);
      expect(controller.currentSlot, 1);
      expect(controller.handoffPending, isTrue, reason: 'device goes back');
      expect(controller.handoffToSlot, 1);
      expect(controller.busy, isFalse);
    },
  );

  test('an AI turn paused by the war resumes after the choice', () async {
    final session = await lostSeatSession(twoHumans: false);
    session.state.currentPlayer = 1;
    final controller = GameController(session);
    controller.confirmHandoff();
    fight(controller, 1, 5);
    controller.askSeatChoice = (slot) async {
      controller.confirmHandoff();
      final done = promptSeatChoice(controller, slot);
      await controller.resolveTilePick(other.$1, other.$2);
      await done;
    };
    await controller.resumeAfterWar();
    expect(seatOf(controller.state), other);
    expect(controller.currentSlot, 5);
    expect(controller.handoffPending, isTrue);
  });

  test('the own turn asks through the normal prompts', () async {
    final session = await lostSeatSession(twoHumans: false);
    final controller = GameController(session);
    fight(controller, 1, 5);
    controller.askSeatChoice = (_) async => fail('asked twice');
    await controller.resumeAfterWar();
  });

  test('a realm outside the war is not asked after it', () async {
    final session = await lostSeatSession();
    final controller = GameController(session);
    fight(controller, 1, 2);
    controller.askSeatChoice = (_) async => fail('not in this war');
    await controller.resumeAfterWar();
    expect(gc.hasOpenSeatChoice(controller.state, 5), isTrue);
  });

  testWidgets('the viewer lets the seat be chosen off-turn, or later', (
    tester,
  ) async {
    final session = (await tester.runAsync(lostSeatSession))!;
    final before = seatOf(session.state);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Text('waiting')),
    );
    void open() => nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MapViewerScreen(session: session, viewerSlot: 5, chooseSeat: true),
      ),
    );
    open();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text(tr('dec.relocateSeatMapHint')), findsOneWidget);
    await tester.tap(find.text(tr('cancel')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('waiting'), findsOneWidget);
    expect(gc.hasOpenSeatChoice(session.state, 5), isTrue);
    expect(seatOf(session.state), before);

    // Choosing works from the read-only controller the viewer uses.
    final controller = GameController.readOnly(session, viewSlot: 5);
    await tester.runAsync(() async {
      final done = promptSeatChoice(controller, 5, cancellable: true);
      await controller.resolveTilePick(other.$1, other.$2);
      expect(await done, isTrue);
    });
    expect(seatOf(session.state), other);
  });

  testWidgets('the waiting view offers the choice and keeps refreshing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final session = (await tester.runAsync(lostSeatSession))!;
    Map<String, dynamic> viewOf(gc.GameState state) => {
      'id': 'ABCDE',
      'status': 'active',
      'your_turn': false,
      'your_slot': 5,
      'awaited_player_id': 'you',
      'awaited_slot': 1,
      'players': [
        {
          'player_id': 'you',
          'display_name': 'Anna',
          'dynasty_index': 1,
          'controlled_slots': [1],
        },
        {
          'player_id': 'me',
          'display_name': 'Berta',
          'dynasty_index': 5,
          'controlled_slots': [5],
        },
      ],
      'state': state.toJson(),
    };
    final view = viewOf(session.state);
    final api = _FakeApi(view);
    await tester.pumpWidget(
      MaterialApp(
        home: OnlineMatchScreen(service: _FakeService(api), matchId: 'ABCDE'),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text(tr('online.chooseSeat')), findsOneWidget);
    expect(find.textContaining('Vorläufiger Sitz'), findsOneWidget);

    await tester.pump(const Duration(seconds: 11));
    expect(api.polls, greaterThan(1), reason: 'must not hang on the pick');

    // At war the choice rests.
    final war = session.state.copy();
    gc.startWar(war, 1, 5, gc.Rng(1));
    view['state'] = war.toJson();
    (view['state'] as Map)['pendingDecisions'] = [
      for (final d in war.pendingDecisions)
        if (d.type == 'relocateCapital') d.toJson(),
    ];
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    expect(find.text(tr('online.chooseSeat')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
