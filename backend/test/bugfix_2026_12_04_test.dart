import 'dart:convert';

import 'package:backend/backend.dart';
import 'package:game_core/game_core.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Fixes from the 2026-12-04 code audit.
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

  Future<(String, String, String)> startedMatch() async {
    final a = await service.registerPlayer(displayName: 'Anna');
    final b = await service.registerPlayer(displayName: 'Berta');
    final m = await service.createMatch(
        playerId: a.id,
        settings: MatchSettings(seed: 42),
        setup: setupFor('Anna', 1));
    await service.joinMatch(
        matchId: m.id, playerId: b.id, setup: setupFor('Berta', 2));
    await service.startMatch(matchId: m.id, playerId: a.id);
    return (m.id, a.id, b.id);
  }

  Future<void> edit(String matchId, void Function(GameState) change) async {
    final rec = (await store.match(matchId))!;
    final state = GameState.fromJson(rec.stateJson!);
    change(state);
    rec.stateJson = state.toJson();
    await store.saveMatch(rec);
  }

  int treasuryIn(Map<String, dynamic> view, int slot) =>
      ((view['state'] as Map)['realms'] as List)
          .cast<Map>()
          .firstWhere((r) => r['slot'] == slot)['treasury'] as int;

  group('malformed input', () {
    Future<int> post(String path, Map<String, dynamic> body) async {
      final handler = Api(service,
              MessageService(store, LogPushService(), LogReportNotifier()))
          .handler;
      final response = await handler(Request(
        'POST',
        Uri.parse('http://localhost$path'),
        body: jsonEncode(body),
        headers: {'content-type': 'application/json'},
      ));
      return response.statusCode;
    }

    test('a field of the wrong type is a 400, not a 500', () async {
      expect(await post('/api/v1/players', {'id': 5, 'display_name': 'A'}),
          400);
    });

    test('a player id that is no plain token is refused', () async {
      for (final id in ['*', '', 'a b', 'x' * 65]) {
        expect(await post('/api/v1/players', {'id': id, 'display_name': 'A'}),
            400,
            reason: 'id "$id"');
      }
      expect(
          await post('/api/v1/players', {
            'id': 'd3b07384-d9a0-4c9b-8f6e-1a2b3c4d5e6f',
            'display_name': 'A',
          }),
          200);
    });

    test('timers are capped at the longest the app offers', () {
      final settings = MatchSettings.fromJson({
        'turn_timeout_hours': 10000000000,
        'war_round_timeout': 1 << 40,
      });
      expect(settings.turnTimeoutHours, MatchSettings.maxTurnTimeoutHours);
      expect(settings.warRoundTimeoutSeconds,
          MatchSettings.maxWarRoundTimeoutSeconds);
    });
  });

  group('a repeated end_turn', () {
    Future<(String, String)> soloMatch() async {
      final a = await service.registerPlayer(displayName: 'Solo');
      final m = await service.createMatch(
          playerId: a.id,
          settings: MatchSettings(seed: 42),
          setup: setupFor('Solo', 5));
      await service.startMatch(matchId: m.id, playerId: a.id);
      return (m.id, a.id);
    }

    Future<GameState> stateOf(String matchId) async =>
        GameState.fromJson((await store.match(matchId))!.stateJson!);

    test('with the turn key ends only the turn it was meant for', () async {
      final (matchId, solo) = await soloMatch();
      final before = await stateOf(matchId);
      Future<Object> end() => service
          .submit(
              matchId: matchId,
              playerId: solo,
              clientAppVersion: appVersion,
              endTurn: true,
              turnYear: before.year,
              turnSlot: before.currentPlayer)
          .then<Object>((_) => 'ok', onError: (Object e) => e);
      final results = await Future.wait([end(), end()]);
      expect(results.first, 'ok');
      expect(results.last,
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 409));
      expect((await stateOf(matchId)).year, before.year + 1);
    });

    test('without the turn key (older clients) still ends the turn', () async {
      final (matchId, solo) = await soloMatch();
      final before = await stateOf(matchId);
      await service.submit(
          matchId: matchId,
          playerId: solo,
          clientAppVersion: appVersion,
          endTurn: true);
      expect((await stateOf(matchId)).year, before.year + 1);
    });
  });

  group('a seat that lost its home realm', () {
    test('does not see the new human owner\'s hidden state', () async {
      final (matchId, anna, _) = await startedMatch();
      // Anna's realm 1 passed to Berta's ruler (inheritance).
      await edit(matchId, (s) {
        s.dynasty(1).humanPlayer = s.dynasty(2).humanPlayer;
        s.realm(1).treasury = 111111;
        s.realm(2).treasury = 987654;
        s.currentPlayer = 2;
      });
      final view = await service.view(matchId, anna);
      expect(treasuryIn(view, 1), 0);
      expect(treasuryIn(view, 2), 0);
    });

    test('does not see an AI home realm, but sees the realm it now rules',
        () async {
      final (matchId, anna, _) = await startedMatch();
      await edit(matchId, (s) {
        final annaOrder = s.dynasty(1).humanPlayer;
        s.dynasty(1)
          ..status = DynastyStatus.ai
          ..humanPlayer = null;
        s.dynasty(3)
          ..status = DynastyStatus.human
          ..humanPlayer = annaOrder;
        s.realm(1).treasury = 111111;
        s.realm(3).treasury = 333333;
        s.currentPlayer = 2;
      });
      final view = await service.view(matchId, anna);
      expect(view['your_slot'], 3);
      expect(treasuryIn(view, 1), 0);
      expect(treasuryIn(view, 3), 333333);
    });
  });
}
