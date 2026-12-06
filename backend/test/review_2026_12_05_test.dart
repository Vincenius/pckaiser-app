import 'dart:io';

import 'package:backend/backend.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Fixes from the 2026-12-05 backend review.
void main() {
  late InMemoryStore store;
  late MatchService service;

  setUp(() {
    store = InMemoryStore();
    service = MatchService(store, LogPushService());
  });

  Map<String, dynamic> setupFor(String name, int slot) => {
        'founder_name': name,
        'gender': 1,
        'country_slot': slot,
        'dorf_name': '${name}dorf',
      };

  /// A started match with one seat per name, on slots 1, 2, 3, …
  /// Returns the match id and the player ids in seat order.
  Future<(String, List<String>)> startedMatch(
      List<String> names, MatchSettings settings) async {
    final ids = <String>[
      for (final n in names) (await service.registerPlayer(displayName: n)).id,
    ];
    final m = await service.createMatch(
        playerId: ids.first, settings: settings, setup: setupFor(names[0], 1));
    for (var i = 1; i < names.length; i++) {
      await service.joinMatch(
          matchId: m.id, playerId: ids[i], setup: setupFor(names[i], i + 1));
    }
    await service.startMatch(matchId: m.id, playerId: ids.first);
    return (m.id, ids);
  }

  GameState stateOf(MatchRecord record) =>
      GameState.fromJson(record.stateJson!);

  final status400 =
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400));

  group('a commit after the deadline, before the minute sweep', () {
    final start = DateTime.utc(2026, 1, 1);
    final armed = start.add(const Duration(hours: 24));
    late DateTime now;

    setUp(() {
      now = start;
      service = MatchService(store, LogPushService(), clock: () => now);
    });

    test('an action of the awaited player buys no fresh turn timer',
        () async {
      final (matchId, ids) = await startedMatch(
          ['Anna', 'Berta'], MatchSettings(seed: 42, turnTimeoutHours: 24));
      final before = stateOf((await store.match(matchId))!);
      final slot = before.currentPlayer;
      expect((await store.match(matchId))!.turnDeadline, armed);

      // The deadline has passed; the sweep has not run yet.
      now = armed.add(const Duration(seconds: 30));
      await service.submit(
        matchId: matchId,
        playerId: ids[slot - 1],
        actionJson: AdjustGuards(slot: slot, delta: 1).toJson(),
      );
      expect((await store.match(matchId))!.turnDeadline, armed,
          reason: 'a late action must not re-arm a full turn timer');

      // The next sweep ends the turn as if it had run a moment earlier.
      now = armed.add(const Duration(minutes: 1));
      expect(await service.sweepExpired(), 1);
      final after = stateOf((await store.match(matchId))!);
      expect((after.year, after.currentPlayer),
          isNot(equals((before.year, before.currentPlayer))));
    });

    test('another seat leaving does not re-arm the awaited player\'s timer',
        () async {
      final (matchId, ids) = await startedMatch(['Anna', 'Berta', 'Clara'],
          MatchSettings(seed: 42, turnTimeoutHours: 24));
      final before = stateOf((await store.match(matchId))!);
      final awaitedSlot = before.currentPlayer;
      final leaverSlot = awaitedSlot == 3 ? 2 : 3;

      now = armed.add(const Duration(seconds: 30));
      await service.leaveMatch(matchId: matchId, playerId: ids[leaverSlot - 1]);
      final record = (await store.match(matchId))!;
      expect(stateOf(record).currentPlayer, awaitedSlot);
      expect(record.turnDeadline, armed,
          reason: 'out-of-turn commits never buy the awaited player time');

      now = armed.add(const Duration(minutes: 1));
      expect(await service.sweepExpired(), 1);
    });
  });

  test('oversized push tokens and build strings are refused', () async {
    await expectLater(
        () => service.registerPlayer(
            displayName: 'Anna', fcmToken: 'x' * 5000),
        status400);
    final a =
        await service.registerPlayer(displayName: 'Anna', fcmToken: 't' * 200);
    await expectLater(
        () => service.updatePlayer(a.id, appVersion: '1' * 33), status400);
    await expectLater(
        () => service.updatePlayer(a.id, fcmToken: 'x' * 5000), status400);
    final updated = await service.updatePlayer(a.id, appVersion: '1.0.0');
    expect(updated.appVersion, '1.0.0');
    expect((await store.player(a.id))!.fcmToken, 't' * 200);
  });

  test('FileStore keeps the stats of every id registerPlayer accepts',
      () async {
    // Player ids may contain `_` (registerPlayer's pattern); the stats file
    // guard used to refuse them, so those players' stats were never saved.
    final dir = Directory.systemTemp.createTempSync('pck_stats');
    addTearDown(() => dir.deleteSync(recursive: true));
    final files = FileStore(dir.path);
    final fileService = MatchService(files, LogPushService());
    final a = await fileService.registerPlayer(
        id: 'device_1', displayName: 'Anna');
    await files.savePlayerStats(a.id, {
      'counters': {'gamesPlayed': 1},
    });
    expect((await files.playerStats(a.id))?['counters'], {'gamesPlayed': 1});
    // Path characters stay refused.
    await files.savePlayerStats('../x', {'counters': {}});
    expect(await files.playerStats('../x'), isNull);
  });
}
