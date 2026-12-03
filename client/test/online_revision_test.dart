import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_game_session.dart';

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  final Map<String, dynamic> view;

  @override
  Future<Map<String, dynamic>> matchChange(
    String matchId,
    String playerId, {
    required int since,
  }) async => view;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a server restored to a lower revision is taken over', () async {
    final state = gc.newGame(
      gc.GameSetup(
        humans: [
          gc.HumanPlayerSetup(
            founderName: 'Anna',
            gender: 1,
            countrySlot: 1,
            dorfName: 'Annadorf',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 1,
      ),
    );
    Map<String, dynamic> view(int revision) => {
      'revision': revision,
      'your_slot': 1,
      'your_turn': false,
      'state': state.toJson(),
    };
    final session = OnlineGameSession(
      api: _FakeApi(view(3)),
      matchId: 'ABCDE',
      playerId: 'me',
      view: view(5),
    );
    expect(await session.waitForChange(accept: () => true), isTrue);
  });
}
