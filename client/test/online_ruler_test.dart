import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_service.dart';

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  final Map<String, dynamic> view;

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
  String? get playerId => 'me';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> show(
    WidgetTester tester, {
    gc.GameState? state,
    String? founder,
    List<int> slots = const [5],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final view = <String, dynamic>{
      'id': 'ABCDE',
      'status': state == null ? 'waiting' : 'active',
      'your_turn': false,
      'your_slot': 5,
      'awaited_player_id': 'you',
      'awaited_slot': 1,
      'players': [
        {
          'player_id': 'me',
          'display_name': 'Berta',
          'founder_name': ?founder,
          'dynasty_index': 5,
          'controlled_slots': slots,
        },
      ],
      'state': state?.toJson(),
    };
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

  gc.GameState game() => gc.newGame(
    gc.GameSetup(
      humans: [
        gc.HumanPlayerSetup(
          founderName: 'Ludwig',
          gender: 1,
          countrySlot: 5,
          dorfName: 'Dorf',
        ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 42,
    ),
  );

  testWidgets('every realm of a player names its own ruler', (tester) async {
    final state = game();
    await show(tester, state: state, slots: [5, 6]);
    for (final slot in [5, 6]) {
      final realm = state.realm(slot);
      final title = titleName(realm.titleClass);
      final name = state.person(realm.rulerId)!.name;
      expect(find.textContaining('$title $name'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a realm without ruler shows none', (tester) async {
    await show(tester, state: game()..realm(5).rulerId = null);
    expect(find.textContaining('Berta'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the waiting room shows the chosen ruler name', (tester) async {
    await show(tester, founder: 'Ludwig');
    expect(
      find.text(tr('online.rulerLine', {'name': 'Ludwig'})),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an older server sends no ruler name', (tester) async {
    await show(tester);
    expect(find.textContaining('Berta'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
