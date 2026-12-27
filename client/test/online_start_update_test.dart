import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/widgets/update_banner.dart';

/// The poll sends this build's version, the start answer does not.
class _Api implements ApiClient {
  _Api(this.waiting, this.started);

  final Map<String, dynamic> waiting;
  final Map<String, dynamic> started;

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async =>
      waiting;

  @override
  Future<Map<String, dynamic>> startMatch({
    required String matchId,
    required String playerId,
  }) async => started;

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async => {
    'unread': 0,
    'contacts': const [],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Service implements OnlineService {
  _Service(this.api);

  @override
  final ApiClient api;

  @override
  String? get playerId => 'p1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => appLocale.value = 'de');

  testWidgets('an outdated host still sees the update banner after start', (
    tester,
  ) async {
    final state = gc.newGame(
      gc.GameSetup(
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
        seed: 1,
      ),
    );
    final players = [
      {
        'player_id': 'p1',
        'display_name': 'Anna',
        'dynasty_index': 1,
        'controlled_slots': [1],
      },
    ];
    final waiting = {
      'id': 'ABCDE',
      'status': 'waiting',
      'creator_id': 'p1',
      'your_turn': false,
      'your_slot': 1,
      'players': players,
      'server_app_version': '9.9.9',
      'update_required': true,
      'state': null,
    };
    final started = {
      ...waiting,
      'status': 'active',
      'your_turn': true,
      'awaited_player_id': 'p1',
      'awaited_slot': 1,
      // Built without the client's version.
      'update_required': false,
      'state': state.toJson(),
    };
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: OnlineMatchScreen(
          service: _Service(_Api(waiting, started)),
          matchId: 'ABCDE',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text(tr('online.startGame')));
    await tester.pump();
    await tester.pump();

    expect(find.byType(UpdateRequiredBanner), findsOneWidget);
    expect(find.text(tr('online.playTurn')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
