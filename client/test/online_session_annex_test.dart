import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_game_session.dart';

/// Answers nothing while [offline], then takes every submission.
class _FlakyApi implements ApiClient {
  _FlakyApi(this.view);

  final Map<String, dynamic> view;
  bool offline = true;
  final List<Map<String, dynamic>> sent = [];

  ApiError get _offline =>
      ApiError(0, 'offline', failure: ApiFailure.offline);

  @override
  Future<Map<String, dynamic>> submitAction({
    required String matchId,
    required String playerId,
    required Map<String, dynamic> action,
  }) async {
    if (offline) throw _offline;
    sent.add(action);
    return view;
  }

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async {
    if (offline) throw _offline;
    return view;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Slot 1 won a war against slot 2, which is down to one Hafen bordering
/// slot 1 (as in game_core's bugfix_v23_test): the settlement is open.
(GameState, int, int) _settlement() {
  var state = startGame(
    newGame(
      GameSetup(
        humans: [
          HumanPlayerSetup(
            founderName: 'Anna',
            gender: 1,
            countrySlot: 1,
            dorfName: 'A',
          ),
          HumanPlayerSetup(
            founderName: 'Berta',
            gender: 1,
            countrySlot: 2,
            dorfName: 'B',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
      ),
    ),
    Rng(7),
  ).state;
  state.year = 1010;
  for (final slot in [1, 2]) {
    final realm = state.realm(slot);
    realm.treasury = 10000;
    realm.towns.single.troopCapacity = 200;
    realm.troopCapacity = 200;
    state = applyAction(
      state,
      RecruitTroops(
        slot: slot,
        men: 50,
        troopClass: TroopClass.infanterie,
        name: 'Heer$slot',
      ),
      Rng(state.rngSeed),
    ).state;
  }
  final map = state.map;
  // A free land tile next to slot 1 goes to slot 2 (a shared border) and
  // later becomes its lone Hafen.
  var hx = -1, hy = -1;
  outer:
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) continue;
      for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
        if (map.inBounds(x + dx, y + dy) && map.ownerAt(x + dx, y + dy) == 1) {
          hx = x;
          hy = y;
          break outer;
        }
      }
    }
  }
  map.owner[map.index(hx, hy)] = 2;
  state.realm(2).tileCount[Building.none]++;
  state = applyAction(
    state,
    DeclareWar(slot: 1, targetSlot: 2),
    Rng(state.rngSeed),
  ).state;
  for (var i = 0; i < state.map.owner.length; i++) {
    if (state.map.owner[i] == 2) {
      state.map.owner[i] = World.niemand;
      state.map.building[i] = Building.none;
    }
  }
  final loser = state.realm(2);
  state.map.owner[state.map.index(hx, hy)] = 2;
  state.map.building[state.map.index(hx, hy)] = Building.hafen;
  for (var b = 0; b < loser.tileCount.length; b++) {
    loser.tileCount[b] = 0;
  }
  loser.tileCount[Building.hafen] = 1;
  loser.towns.clear();
  loser.troops.clear();
  state.realm(1).troops.first
    ..x = hx
    ..y = hy;
  state.rebuildTroopMarkers();
  resolveWarEnd(state, Rng(state.rngSeed), <GameEvent>[]);
  return (state, hx, hy);
}

void main() {
  test('settlement picks survive a finish sent while offline', () async {
    final (state, hx, hy) = _settlement();
    expect(state.activeWar?.phase, WarPhase.settlement);
    expect(state.activeWar?.winnerSlot, 1);
    final view = {
      'revision': 1,
      'your_slot': 1,
      'your_turn': true,
      'state': state.toJson(),
    };
    final api = _FlakyApi(view);
    final session = OnlineGameSession(
      api: api,
      matchId: 'ABCDE',
      playerId: 'me',
      view: view,
    );

    // The pick is applied locally and buffered.
    await session.apply(SettlementAnnex(slot: 1, x: hx, y: hy));
    expect(session.state.map.ownerAt(hx, hy), 1);

    // "Finish" without a connection: rejected, the pick stays on the board.
    await expectLater(
      session.apply(SettlementFinish(slot: 1)),
      throwsA(isA<ActionException>()),
    );
    expect(session.state.map.ownerAt(hx, hy), 1);

    // Retried online: the buffered pick goes up before the finish.
    api.offline = false;
    await session.apply(SettlementFinish(slot: 1));
    expect(api.sent, hasLength(2));
    final batch = SettlementAnnexMany.fromJson(api.sent.first);
    expect(batch.tiles, [(x: hx, y: hy)]);
  });
}
