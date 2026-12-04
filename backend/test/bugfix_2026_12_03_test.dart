import 'package:backend/backend.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

class _Push extends LogPushService {
  final log = <String>[];

  @override
  Future<void> warStarted(PlayerRecord player, MatchRecord match) async =>
      log.add('warStarted ${player.displayName}');

  @override
  Future<void> yourTurn(PlayerRecord player, MatchRecord match) async =>
      log.add('yourTurn ${player.displayName}');
}

Map<String, dynamic> _setup(String name, int slot) =>
    {'founder_name': name, 'gender': 1, 'country_slot': slot, 'dorf_name': 'D'};

void main() {
  late InMemoryStore store;
  late _Push push;
  late MatchService service;
  late PlayerRecord a;

  setUp(() {
    store = InMemoryStore();
    push = _Push();
    service = MatchService(store, push);
  });

  Future<MatchRecord> start({bool two = false}) async {
    a = await service.registerPlayer(displayName: 'A');
    final match = await service.createMatch(
        playerId: a.id,
        settings: MatchSettings(seed: 42, turnTimeoutHours: 24),
        setup: _setup('A', 1));
    if (two) {
      final b = await service.registerPlayer(displayName: 'B');
      await service.joinMatch(
          matchId: match.id, playerId: b.id, setup: _setup('B', 2));
    }
    await service.startMatch(matchId: match.id, playerId: a.id);
    push.log.clear();
    return (await store.match(match.id))!;
  }

  test('a refused conversion that costs the running turn does not freeze',
      () async {
    final match = await start(two: true);
    final state = GameState.fromJson(match.stateJson!);
    final ruler = state.realm(1).rulerId!;
    for (final id in [...state.dynasty(1).memberIds]) {
      if (id == ruler) continue;
      state.persons.remove(id);
      state.dynasty(1).memberIds.remove(id);
    }
    state.persons[ruler]!.spouseId = null;
    state.persons[ruler]!.childrenIds.clear();
    state.pendingDecisions.add(PendingDecision(
        id: 'c',
        type: 'convertOrDie',
        decidingSlot: 1,
        payload: {'capturedRulerId': ruler, 'religion': 1}));
    match.stateJson = state.toJson();
    await store.saveMatch(match);
    await service.submit(
        matchId: match.id,
        playerId: a.id,
        actionJson: ResolveDecision(
            slot: 1,
            decisionId: 'c',
            choice: const {'accept': false}).toJson());

    final after = (await store.match(match.id))!;
    final now = GameState.fromJson(after.stateJson!);
    expect(now.dynasty(1).status, DynastyStatus.ai);
    expect(now.dynasty(now.currentPlayer).status, DynastyStatus.human);
    expect(after.turnDeadline, isNotNull);
  });

  test('a match already frozen on an AI turn is revived', () async {
    final match = await start(two: true);
    final state = GameState.fromJson(match.stateJson!);
    state.dynasty(1)
      ..status = DynastyStatus.ai
      ..humanPlayer = null;
    match
      ..stateJson = state.toJson()
      ..turnDeadline = null;
    await store.saveMatch(match);
    expect(await service.sweepExpired(), 1);
    final now = GameState.fromJson((await store.match(match.id))!.stateJson!);
    expect(now.dynasty(now.currentPlayer).status, DynastyStatus.human);
  });

  test('the last human is told about the next turn after missing one',
      () async {
    final match = await start();
    match.turnDeadline = DateTime.now().toUtc().subtract(Duration(hours: 1));
    await store.saveMatch(match);
    await service.sweepExpired();
    expect(push.log, ['yourTurn A']);
  });

  test('the attacker is not told that their realm is under attack', () async {
    final match = await start();
    final state = GameState.fromJson(match.stateJson!);
    state.year = 1020;
    final realm = state.realm(1);
    realm.troops.add(Troop(
        name: 'T',
        men: 100,
        troopClass: 1,
        quality: 5,
        garrisonCounted: false,
        x: realm.capitalX,
        y: realm.capitalY));
    // An AI realm at the border.
    final map = state.map;
    final tile = [
      for (var i = 0; i < map.owner.length; i++)
        if (map.owner[i] == World.niemand &&
            map.isLandAt(i % map.width, i ~/ map.width) &&
            map.bordersSlot(i % map.width, i ~/ map.width, 1))
          i,
    ].first;
    map.owner[tile] = 5;
    state.realm(5).tileCount[Building.none]++;
    match.stateJson = state.toJson();
    await store.saveMatch(match);
    await service.submit(
        matchId: match.id,
        playerId: a.id,
        actionJson: DeclareWar(slot: 1, targetSlot: 5).toJson());
    expect(push.log, isNot(contains('warStarted A')));
  });

  test('a war side owing its plan cannot play a turn out of order', () async {
    final match = await start(two: true);
    final state = GameState.fromJson(match.stateJson!);
    state.year = 1020;
    state.activeWar = ActiveWar(
        attackerSlot: 1, defenderSlot: 2, phase: WarPhase.preparation);
    state.pendingDecisions.add(PendingDecision(
        id: 'w',
        type: 'warPlan',
        decidingSlot: 2,
        payload: const {'role': 'defender'}));
    match.stateJson = state.toJson();
    await store.saveMatch(match);
    final b = match.players.firstWhere((p) => p.slot == 2);
    await expectLater(
      service.submit(
          matchId: match.id,
          playerId: b.playerId,
          actionJson: SetTaxRate(slot: 2, rate: 100).toJson()),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    await service.submit(
        matchId: match.id,
        playerId: b.playerId,
        actionJson: HireSoeldner(slot: 2, name: 'S', men: 1).toJson());
  });

  test('player names are cut to the game limit', () async {
    final player = await service.registerPlayer(displayName: 'x' * 500);
    expect(player.displayName.length, maxNameLength);
  });
}
