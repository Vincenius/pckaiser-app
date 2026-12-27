import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/map_viewer_screen.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_game_session.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/widgets/event_feed.dart';

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  Map<String, dynamic> view;
  ApiError? error;
  Future<void> Function()? beforeAnswer;

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async {
    if (error case final e?) throw e;
    final answer = view;
    await beforeAnswer?.call();
    return answer;
  }

  @override
  Future<Map<String, dynamic>> submitAction({
    required String matchId,
    required String playerId,
    required Map<String, dynamic> action,
  }) async => view;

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

void main() {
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

  Map<String, dynamic> viewOf(
    gc.GameState state,
    List<int> slots, {
    int awaited = 1,
    bool yourTurn = false,
  }) => {
    'id': 'ABCDE',
    'status': 'active',
    'your_turn': yourTurn,
    'your_slot': 5,
    'awaited_player_id': 'p$awaited',
    'awaited_slot': awaited,
    'turn_deadline': DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, minutes: 30, seconds: 30))
        .toIso8601String(),
    'players': [
      for (final s in slots)
        {
          'player_id': 'p$s',
          'display_name': 'Spieler $s',
          'dynasty_index': s,
          'controlled_slots': [s],
        },
    ],
    'state': state.toJson(),
  };

  Future<_FakeApi> show(WidgetTester tester, Map<String, dynamic> view) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final api = _FakeApi(view);
    await tester.pumpWidget(
      MaterialApp(
        home: OnlineMatchScreen(service: _FakeService(api), matchId: 'ABCDE'),
      ),
    );
    await tester.pump();
    await tester.pump();
    return api;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('the turn order shows who plays and how long it takes', (
    tester,
  ) async {
    final state = game([1, 3, 5])..currentPlayer = 1;
    state.realm(5).popularity = 25;
    await show(tester, viewOf(state, [1, 3, 5]));
    // The awaited row says so on its right; the status card on top.
    expect(find.text(tr('uxl.rowPlaying')), findsOneWidget);
    expect(
      find.text(tr('uxl.isPlaying', {'name': 'Spieler 1'})),
      findsOneWidget,
    );
    expect(
      find.textContaining(tr('online.turnsAhead', {'n': 2})),
      findsOneWidget,
    );
    // Non-breaking spaces: the duration never wraps inside.
    expect(find.textContaining('5\u00A0h\u00A030\u00A0min'), findsOneWidget);
    expect(
      find.text(tr('game.uprisingRisk', {'limit': gc.uprisingPopularity})),
      findsOneWidget,
    );
    expect(find.text(tr('online.sinceLastTurn')), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a turn after the own one counts into the next year', (
    tester,
  ) async {
    final state = game([1, 5, 7])..currentPlayer = 7;
    await show(tester, viewOf(state, [1, 5, 7], awaited: 7));
    expect(
      find.textContaining(tr('online.turnsAhead', {'n': 2})),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a long list starts short and expands', (tester) async {
    final slots = [1, 2, 3, 4, 5, 6, 7, 8];
    await show(tester, viewOf(game(slots)..currentPlayer = 1, slots));
    expect(find.textContaining('Spieler 1 — '), findsOneWidget);
    expect(find.textContaining('Spieler 5 — '), findsOneWidget);
    expect(find.textContaining('Spieler 3 — '), findsNothing);
    await tester.tap(find.text(tr('online.allPlayers', {'n': 8})));
    await tester.pump();
    expect(find.textContaining('Spieler 3 — '), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a player row opens the map, which follows the match', (
    tester,
  ) async {
    final state = game([1, 3, 5])..currentPlayer = 1;
    final api = await show(tester, viewOf(state, [1, 3, 5]));
    await tester.tap(find.textContaining(realmName(3)));
    await settle(tester);
    final viewer = tester.widget<MapViewerScreen>(find.byType(MapViewerScreen));
    expect(viewer.focusSlot, 3);
    expect(find.textContaining('Spieler 1 (${realmName(1)})'), findsOneWidget);

    api.view = viewOf(state, [1, 3, 5], awaited: 3);
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
    expect(find.textContaining('Spieler 3 (${realmName(3)})'), findsOneWidget);

    api.error = ApiError(0, 'offline');
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
    expect(find.text('offline'), findsOneWidget);

    api.error = null;
    api.view = viewOf(state, [1, 3, 5], awaited: 5, yourTurn: true);
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
    expect(find.text('offline'), findsNothing);
    expect(find.text(tr('online.playTurn')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('a poll answered after an own action is dropped', () async {
    final state = game([1, 5]);
    final api = _FakeApi(viewOf(state, [1, 5]));
    final session = OnlineGameSession(
      api: api,
      matchId: 'ABCDE',
      playerId: 'p5',
      view: api.view,
    );
    api.beforeAnswer = () async {
      api.view = viewOf(state.copy()..year = 1009, [1, 5]);
      await session.apply(
        gc.SetTroopStance(slot: 5, unitIndex: 0, stance: gc.TroopStance.attack),
      );
    };
    expect(await session.refresh(), isNull);
    expect(session.state.year, 1009);
  });

  test('own news first, nothing from before the last turn', () {
    final state = game([1, 5]);
    state.events.clear();
    gc.GameEvent war(int from, int to) => gc.GameEvent(
      year: 1010,
      slot: from,
      type: 'warDeclared',
      visibility: gc.EventVisibility.public,
      payload: {'targetSlot': to},
    );
    final old = war(8, 5), own = war(9, 5);
    state.events.addAll([old, own, for (var i = 10; i < 16; i++) war(i, 20)]);
    state.recapBaselines[5] = state.prunedEventCount + 1;
    final top = importantEvents(state, {5}, limit: 5);
    expect(top, hasLength(5));
    expect(top.first, same(own));
    expect(top, isNot(contains(old)));
  });
}
