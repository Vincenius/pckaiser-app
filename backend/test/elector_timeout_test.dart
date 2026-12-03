import 'package:backend/backend.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// An idle Elector with an open vote must not freeze the match: the timeout
/// answers every open decision with its default (2026-12-03).
void main() {
  test('a turn timeout resolves an open elector vote', () async {
    final store = InMemoryStore();
    final service = MatchService(store, LogPushService());
    final player = await service.registerPlayer(displayName: 'Otto');
    final created = await service.createMatch(
      playerId: player.id,
      settings: MatchSettings(seed: 42, turnTimeoutHours: 24),
      setup: {
        'founder_name': 'Otto',
        'gender': 0,
        'country_slot': 1,
        'dorf_name': 'Dorf',
      },
    );
    await service.startMatch(matchId: created.id, playerId: player.id);

    final match = (await store.match(created.id))!;
    final state = GameState.fromJson(match.stateJson!);
    final elector = state.realm(1).rulerId!;
    final finalists = [state.realm(2).rulerId!, state.realm(3).rulerId!];
    state.activeElection = ActiveElection(
      office: Office.kaiser,
      finalistIds: finalists,
      electorIds: [elector],
    )..bribesDone.addAll(finalists);
    advanceElection(state, Rng(1), []);
    expect(state.pendingDecisions.where((d) => d.type == 'electorVote'),
        hasLength(1));
    match.stateJson = state.toJson();
    match.turnDeadline =
        DateTime.now().toUtc().subtract(const Duration(hours: 1));
    await store.saveMatch(match);

    expect(await service.sweepExpired(), 1);
    final after =
        GameState.fromJson((await store.match(created.id))!.stateJson!);
    expect(after.pendingDecisions.where((d) => d.type == 'electorVote'),
        isEmpty);
    expect(after.activeElection, isNull);
  });
}
