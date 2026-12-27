/// REST API (`/api/v1`, ARCHITECTURE.md): thin shelf layer over
/// [MatchService]. Responses are `{data, error}`; 400 validation,
/// 403 wrong turn/seat, 404 missing.
library;

import 'dart:convert';

import 'package:game_core/game_core.dart' as gc;
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'api_messages.dart';
import 'match_service.dart';
import 'message_service.dart';
import 'models.dart';

class Api {
  Api(this._service, this._messages);

  final MatchService _service;
  final MessageService _messages;

  Handler get handler {
    final router = Router()
      ..get('/version', _version)
      ..get('/api/v1/version', _version)
      ..post('/api/v1/players', _registerPlayer)
      ..patch('/api/v1/players/<id>', _updatePlayer)
      ..get('/api/v1/players/<id>/matches', _playerMatches)
      ..get('/api/v1/players/<id>/stats', _playerStats)
      ..get('/api/v1/championship', _currentChampionship)
      ..get('/api/v1/championship/results', _championshipResults)
      ..post('/api/v1/matches', _createMatch)
      // Must precede `/matches/<id>` so "public" isn't taken as a match id.
      ..get('/api/v1/matches/public', _publicMatches)
      ..post('/api/v1/matches/<id>/join', _joinMatch)
      ..post('/api/v1/matches/<id>/start', _startMatch)
      ..post('/api/v1/matches/<id>/leave', _leaveMatch)
      ..post('/api/v1/matches/<id>/kick', _kickPlayer)
      ..get('/api/v1/matches/<id>/openslots', _openSlots)
      ..get('/api/v1/matches/<id>/messages', _inbox)
      ..get('/api/v1/matches/<id>/messages/<ref>', _thread)
      ..post('/api/v1/matches/<id>/messages/<ref>', _sendMessage)
      ..post('/api/v1/matches/<id>/messages/<ref>/react', _react)
      ..post('/api/v1/matches/<id>/messages/<ref>/block', _block)
      ..post('/api/v1/matches/<id>/messages/<ref>/report', _report)
      ..get('/api/v1/matches/<id>', _getMatch)
      ..post('/api/v1/matches/<id>/turn', _submitTurn);
    return router.call;
  }

  /// Reports the app build this server is running so a client can confirm
  /// the deployment is current — an online turn from a client on a
  /// different [gc.appVersion] is rejected (426) until the app is updated.
  Future<Response> _version(Request request) => _guard(request, ()async => {
        'app_version': gc.appVersion,
        'schema_version': gc.currentSchemaVersion,
      });

  /// The player's language for push texts; null (keep the stored one) when
  /// the build sends no header.
  String? _reportedLocale(Request request) {
    final header = request.headers['accept-language'];
    return header == null ? null : resolveApiLocale(header);
  }

  Future<Response> _registerPlayer(Request request) => _guard(request, ()async {
        final body = await _json(request);
        final player = await _service.registerPlayer(
          id: body['id'] as String?,
          displayName: body['display_name'] as String? ?? '',
          fcmToken: body['fcm_token'] as String?,
          locale: _reportedLocale(request),
        );
        return player.toJson();
      });

  Future<Response> _updatePlayer(Request request, String id) =>
      _guard(request, ()async {
        final body = await _json(request);
        final optOut = body['push_opt_out'];
        final player = await _service.updatePlayer(
          id,
          displayName: body['display_name'] as String?,
          fcmToken: body['fcm_token'] as String?,
          locale: _reportedLocale(request),
          // Reported on launch since 0.3.0 (championship one-off targeting).
          appVersion: body['app_version'] as String?,
          // The client sends the FULL set of muted notification kinds
          // (Options ▸ Notifications); absent = leave the stored one alone.
          pushOptOut: optOut is List
              ? {
                  for (final k in optOut)
                    if (k is String) k,
                }
              : null,
        );
        return player.toJson();
      });

  Future<Response> _playerMatches(Request request, String id) =>
      _guard(request, () async => [
            for (final m in await _service.matchesForPlayer(id))
              {
                ...m,
                'unread_messages':
                    await _messages.unreadCount(m['id'] as String, id),
              },
          ]);

  /// The player's statistics and achievements (online matches only; the
  /// app keeps local games' statistics on the device).
  Future<Response> _playerStats(Request request, String id) =>
      _guard(request, () => _service.playerStats(id));

  /// `{championship}`: the Weltmeisterschaft open for sign-up, null
  /// outside the window (wrapped — the client's envelope parser expects an
  /// object). `player_id` is optional — the banner shows to players without
  /// an online profile too; with it the answer says whether they joined.
  Future<Response> _currentChampionship(Request request) =>
      _guard(request, () async => {
            'championship': await _service.currentChampionship(
                playerId: request.url.queryParameters['player_id']),
          });

  /// Hall of fame: every finished championship with its full ranking.
  /// `player_id` optional — marks the requester's own lines (`you`).
  Future<Response> _championshipResults(Request request) => _guard(
      request,
      () => _service.championshipResults(
          playerId: request.url.queryParameters['player_id']));

  Future<Response> _publicMatches(Request request) =>
      _guard(request, ()=> _service.publicMatches());

  Future<Response> _createMatch(Request request) => _guard(request, ()async {
        final body = await _json(request);
        // The seed is server-chosen: a creating client must not be able to
        // pick (and thus predict) the match's random stream.
        final settingsJson =
            (body['settings'] as Map?)?.cast<String, dynamic>() ?? {};
        settingsJson.remove('seed');
        // Matchmaking rooms are server-hosted (no creator, automatic start,
        // never deleted by leaving) — a client must not be able to open one
        // by claiming a template key.
        settingsJson.remove('template');
        // Likewise the yearly championship (championship.dart).
        settingsJson.remove('championship');
        // A wrong field TYPE inside a well-formed body is a client error —
        // report 400, not the catch-all 500.
        final MatchSettings settings;
        try {
          settings = MatchSettings.fromJson(settingsJson);
        } on TypeError {
          throw ApiException(400, 'api.badRequest');
        }
        final match = await _service.createMatch(
          playerId: _requireString(body, 'player_id'),
          settings: settings,
          setup: (body['setup'] as Map?)?.cast<String, dynamic>() ?? {},
        );
        return _service.view(match.id, _requireString(body, 'player_id'));
      });

  Future<Response> _joinMatch(Request request, String id) => _guard(request, ()async {
        final body = await _json(request);
        final match = await _service.joinMatch(
          matchId: id,
          playerId: _requireString(body, 'player_id'),
          setup: (body['setup'] as Map?)?.cast<String, dynamic>() ?? {},
        );
        return _service.view(match.id, _requireString(body, 'player_id'));
      });

  Future<Response> _startMatch(Request request, String id) => _guard(request, ()async {
        final body = await _json(request);
        final match = await _service.startMatch(
          matchId: id,
          playerId: _requireString(body, 'player_id'),
        );
        return _service.view(match.id, _requireString(body, 'player_id'));
      });

  Future<Response> _leaveMatch(Request request, String id) => _guard(request, ()async {
        final body = await _json(request);
        final deleted = await _service.leaveMatch(
          matchId: id,
          playerId: _requireString(body, 'player_id'),
        );
        return {'left': true, 'deleted': deleted};
      });

  Future<Response> _kickPlayer(Request request, String id) => _guard(request, ()async {
        final body = await _json(request);
        final requesterId = _requireString(body, 'player_id');
        await _service.kickPlayer(
          matchId: id,
          requesterId: requesterId,
          targetPlayerId: _requireString(body, 'target_player_id'),
        );
        return _service.view(id, requesterId);
      });

  Future<Response> _openSlots(Request request, String id) =>
      _guard(request, ()=> _service.openSlots(id));

  Future<Response> _getMatch(Request request, String id) => _guard(request, (){
        final playerId = request.url.queryParameters['player_id'];
        if (playerId == null || playerId.isEmpty) {
          throw ApiException(400, 'api.badRequest');
        }
        final since = request.url.queryParameters['since'];
        if (since != null) {
          final revision = int.tryParse(since);
          if (revision == null) throw ApiException(400, 'api.badRequest');
          return _service.viewWhenChanged(
            id,
            playerId,
            since: revision,
            clientAppVersion: request.url.queryParameters['app_version'],
          );
        }
        return _service.view(
          id,
          playerId,
          clientAppVersion: request.url.queryParameters['app_version'],
        );
      });

  String _queryPlayer(Request request) {
    final playerId = request.url.queryParameters['player_id'];
    if (playerId == null || playerId.isEmpty) {
      throw ApiException(400, 'api.badRequest');
    }
    return playerId;
  }

  Future<Response> _inbox(Request request, String id) => _guard(request,
      () async => _messages.inbox(id, _queryPlayer(request)));

  Future<Response> _thread(Request request, String id, String ref) => _guard(
      request,
      () async => _messages.thread(id, _queryPlayer(request), ref));

  Future<Response> _sendMessage(Request request, String id, String ref) =>
      _guard(request, () async {
        final body = await _json(request);
        return _messages.send(id, _requireString(body, 'player_id'), ref,
            _requireString(body, 'text'));
      });

  Future<Response> _react(Request request, String id, String ref) =>
      _guard(request, () async {
        final body = await _json(request);
        final messageId = body['message_id'];
        final emoji = body['emoji'];
        if (messageId is! int || (emoji != null && emoji is! String)) {
          throw ApiException(400, 'api.badRequest');
        }
        return _messages.react(id, _requireString(body, 'player_id'), ref,
            messageId, emoji as String?);
      });

  Future<Response> _block(Request request, String id, String ref) =>
      _guard(request, () async {
        final body = await _json(request);
        return _messages.setBlocked(id, _requireString(body, 'player_id'), ref,
            body['blocked'] == true);
      });

  Future<Response> _report(Request request, String id, String ref) =>
      _guard(request, () async {
        final body = await _json(request);
        final comment = body['comment'];
        final messageId = body['message_id'];
        await _messages.report(
          id,
          _requireString(body, 'player_id'),
          ref,
          reason: _requireString(body, 'reason'),
          comment: comment is String ? comment : '',
          messageId: messageId is int ? messageId : null,
        );
        return {'reported': true};
      });

  Future<Response> _submitTurn(Request request, String id) => _guard(request, ()async {
        final body = await _json(request);
        return _service.submit(
          matchId: id,
          playerId: _requireString(body, 'player_id'),
          // The client always sends its build; a stale one is rejected (426).
          clientAppVersion: _requireString(body, 'app_version'),
          // Optional UI language so a rejection reads in the player's tongue.
          clientLocale: body['locale'] as String?,
          actionJson: (body['action'] as Map?)?.cast<String, dynamic>(),
          endTurn: body['end_turn'] == true,
          // The turn an end_turn is meant for (optional, additive): a
          // repeated request for a turn already ended is rejected instead of
          // ending the player's next turn too.
          turnYear: body['turn_year'] is int ? body['turn_year'] as int : null,
          turnSlot: body['turn_slot'] is int ? body['turn_slot'] as int : null,
        );
      });

  String _requireString(Map<String, dynamic> body, String key) {
    final value = body[key];
    if (value is! String || value.isEmpty) {
      throw ApiException(400, 'api.badRequest');
    }
    return value;
  }

  Future<Map<String, dynamic>> _json(Request request) async {
    try {
      final text = await request.readAsString();
      if (text.isEmpty) return {};
      return (jsonDecode(text) as Map).cast<String, dynamic>();
    } on Object {
      throw ApiException(400, 'api.badRequest');
    }
  }

  /// Runs [body] and wraps its result — or its failure — in the `{data,
  /// error}` envelope. Rejections leave here in the language of the
  /// REQUEST (`Accept-Language`, sent by the app since 0.2.5): the
  /// [ApiException]s below carry catalog keys, formatted only now so the
  /// locale never lives in mutable global state (concurrent requests in
  /// different languages cannot race each other); the engine's rule
  /// rejections arrive as final text and pass through the catalog
  /// unchanged.
  Future<Response> _guard(
      Request request, Future<Object?> Function() body) async {
    final locale = resolveApiLocale(request.headers['accept-language']);
    try {
      final data = await body();
      return Response.ok(
        jsonEncode({'data': data, 'error': null}),
        headers: {'content-type': 'application/json'},
      );
    } on ApiException catch (e) {
      return Response(
        e.statusCode,
        body: jsonEncode(
            {'data': null, 'error': apiMessage(e.message, locale, e.params)}),
        headers: {'content-type': 'application/json'},
      );
    } on TypeError catch (e, stack) {
      // A field of the wrong type (`"id": 5`, a decision choice with a
      // string where a number belongs) fails a cast somewhere below: the
      // request is malformed, not the server broken. Logged in case a real
      // bug hides behind it.
      print('[api] bad request (type error): $e\n$stack');
      return Response(
        400,
        body: jsonEncode(
            {'data': null, 'error': apiMessage('api.badRequest', locale)}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e, stack) {
      // Any non-ApiException (a corrupt match document, an engine
      // StateError, …) must still return the documented {data,error}
      // envelope the client parses — never a bare shelf 500 — and must not
      // be allowed to take down an unrelated request (e.g. the lobby list).
      print('[api] unhandled error: $e\n$stack');
      return Response(
        500,
        body: jsonEncode(
            {'data': null, 'error': apiMessage('api.internalError', locale)}),
        headers: {'content-type': 'application/json'},
      );
    }
  }
}
