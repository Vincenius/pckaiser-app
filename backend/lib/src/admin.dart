/// Admin API behind the dashboard (`landing/public/admin/`). Off unless both
/// secrets are set (`bin/admin_setup.dart` creates them). ARCHITECTURE.md
/// "Admin".
library;

import 'dart:convert';
import 'dart:io' show HttpConnectionInfo, InternetAddress, InternetAddressType;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';

import 'match_service.dart';
import 'message_service.dart';

/// 160 random bits: guessing it is hopeless, so a plain SHA-256 is enough
/// for storage and a login attempt stays cheap for the server.
String newAdminSecret() {
  final rng = Random.secure();
  return base32Encode(List.generate(20, (_) => rng.nextInt(256)));
}

String hashAdminPassword(String password) =>
    sha256.convert(utf8.encode(password)).toString();

const String _base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

String base32Encode(List<int> bytes) {
  final bits = bytes.map((b) => b.toRadixString(2).padLeft(8, '0')).join();
  final out = StringBuffer();
  for (var i = 0; i < bits.length; i += 5) {
    final chunk = bits.substring(i, min(i + 5, bits.length)).padRight(5, '0');
    out.write(_base32[int.parse(chunk, radix: 2)]);
  }
  return out.toString();
}

Uint8List base32Decode(String text) {
  final bits = text.toUpperCase().split('').map((c) {
    final i = _base32.indexOf(c);
    if (i < 0) throw const FormatException('not base32');
    return i.toRadixString(2).padLeft(5, '0');
  }).join();
  return Uint8List.fromList([
    for (var i = 0; i + 8 <= bits.length; i += 8)
      int.parse(bits.substring(i, i + 8), radix: 2),
  ]);
}

/// RFC 6238 code (SHA-1, 6 digits, 30 s) for time step [step].
String totpCode(List<int> key, int step) {
  final counter = ByteData(8)..setUint64(0, step);
  final mac = Hmac(sha1, key).convert(counter.buffer.asUint8List()).bytes;
  final offset = mac.last & 0x0f;
  final value =
      ByteData.sublistView(Uint8List.fromList(mac), offset, offset + 4)
              .getUint32(0) &
          0x7fffffff;
  return (value % 1000000).toString().padLeft(6, '0');
}

/// Compares without stopping at the first difference.
bool _sameText(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

class _Session {
  _Session(this.createdAt) : lastUsed = createdAt;
  final DateTime createdAt;
  DateTime lastUsed;
}

class AdminApi {
  AdminApi(
    this._messages,
    this._matches, {
    required String passwordHash,
    required String totpSecret,
    DateTime Function()? clock,
  })  : _passwordHash = passwordHash.toLowerCase(),
        _totpKey = base32Decode(totpSecret),
        _clock = clock ?? (() => DateTime.now().toUtc());

  /// Null when the secrets are missing or unusable — a half-configured
  /// admin area must stay closed.
  static AdminApi? fromEnv(MessageService messages, MatchService matches,
      Map<String, String> env) {
    final hash = env['ADMIN_PASSWORD_HASH'] ?? '';
    final totp = env['ADMIN_TOTP_SECRET'] ?? '';
    if (hash.isEmpty && totp.isEmpty) return null;
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hash) ||
        !RegExp(r'^[A-Za-z2-7]{32,}$').hasMatch(totp)) {
      print('[admin] invalid ADMIN_* settings, admin area stays off');
      return null;
    }
    return AdminApi(messages, matches, passwordHash: hash, totpSecret: totp);
  }

  final MessageService _messages;
  final MatchService _matches;
  final String _passwordHash;
  final Uint8List _totpKey;
  final DateTime Function() _clock;

  static const int maxFailures = 5;
  static const Duration failureWindow = Duration(minutes: 15);
  static const int maxCodeFailures = 10;
  static const Duration codeLock = Duration(hours: 1);
  static const Duration idleLimit = Duration(minutes: 30);
  static const Duration sessionLimit = Duration(hours: 8);
  static const int maxBody = 2048;
  static const String cookieName = '__Secure-pckaiser-admin';

  /// Failed logins per address.
  final Map<String, List<DateTime>> _failures = {};

  /// Right password, wrong code — only somebody who knows the password gets
  /// here, so this lock cannot be used to shut the admin out.
  final List<DateTime> _codeFailures = [];

  /// SHA-256 of the session token → session.
  final Map<String, _Session> _sessions = {};
  int _lastStep = -1;

  bool handles(Request request) => request.url.path.startsWith('admin/api/');

  Future<Response> handler(Request request) async {
    try {
      final path = request.url.path.substring('admin/api/'.length);
      // Another website can neither send this header nor read the answer.
      if (request.headers['x-pckaiser-admin'] != '1') {
        return _reply(403, {'error': 'forbidden'});
      }
      if (request.method == 'POST' && path == 'login') {
        return await _login(request);
      }
      final session = _session(request);
      if (session == null) return _reply(401, {'error': 'login'});
      if (request.method == 'POST' && path == 'logout') {
        _sessions.remove(session);
        return _reply(200, {}, cookie: _cookie('', 0));
      }
      if (request.method == 'GET' && path == 'reports') {
        return _reply(200, {'reports': await _messages.reportsForAdmin()});
      }
      final action = RegExp(r'^reports/([0-9a-f-]{36})/action$')
          .firstMatch(path);
      if (request.method == 'POST' && action != null) {
        final body = await _body(request);
        final name = body?['action'];
        final messageId = body?['message_id'];
        if (name is! String || (messageId != null && messageId is! int)) {
          return _reply(400, {'error': 'bad request'});
        }
        final done = await _messages.moderate(
          action.group(1)!,
          name,
          messageId: messageId as int?,
          resetName: (id) async {
            try {
              await _matches.updatePlayer(id,
                  displayName:
                      'Spieler ${Random.secure().nextInt(9000) + 1000}');
            } on ApiException catch (e) {
              // A deleted player has no name left to reset.
              if (e.statusCode != 404) rethrow;
            }
          },
        );
        if (!done) return _reply(404, {'error': 'not found'});
        return _reply(200, {'reports': await _messages.reportsForAdmin()});
      }
      return _reply(404, {'error': 'not found'});
    } on Object catch (e, stack) {
      print('[admin] unhandled error: $e\n$stack');
      return _reply(500, {'error': 'internal'});
    }
  }

  Future<Response> _login(Request request) async {
    final now = _clock();
    final address = _address(request);
    _failures.removeWhere((_, times) {
      times.removeWhere((t) => now.difference(t) >= failureWindow);
      return times.isEmpty;
    });
    _codeFailures.removeWhere((t) => now.difference(t) >= codeLock);
    if ((_failures[address]?.length ?? 0) >= maxFailures) {
      return _reply(429, {'error': 'locked'});
    }
    // Counted before the body arrives, so parallel requests cannot slip
    // past the limit. Taken back on success.
    (_failures[address] ??= []).add(now);
    final body = await _body(request);
    final password = body?['password'];
    final code = body?['code'];
    final passwordOk = password is String &&
        _sameText(hashAdminPassword(password), _passwordHash);
    if (passwordOk && _codeFailures.length >= maxCodeFailures) {
      return _reply(429, {'error': 'locked'});
    }
    if (!passwordOk || code is! String || !_useCode(code, now)) {
      if (passwordOk) _codeFailures.add(now);
      print('[admin] failed login from $address');
      // Same answer for both parts: it must not tell which one was wrong.
      return _reply(401, {'error': 'wrong'});
    }
    _failures.remove(address);
    _codeFailures.clear();
    _sessions.removeWhere((_, s) => _expired(s, now));
    final rng = Random.secure();
    final token = base64Url.encode(List.generate(32, (_) => rng.nextInt(256)));
    _sessions[hashAdminPassword(token)] = _Session(now);
    print('[admin] login from $address');
    return _reply(200, {}, cookie: _cookie(token, sessionLimit.inSeconds));
  }

  /// Accepts the current code and its neighbours (clock drift), each once.
  bool _useCode(String code, DateTime now) {
    final current = now.millisecondsSinceEpoch ~/ 30000;
    for (var step = current - 1; step <= current + 1; step++) {
      if (step > _lastStep && _sameText(code.trim(), totpCode(_totpKey, step))) {
        _lastStep = step;
        return true;
      }
    }
    return false;
  }

  bool _expired(_Session s, DateTime now) =>
      now.difference(s.lastUsed) >= idleLimit ||
      now.difference(s.createdAt) >= sessionLimit;

  String? _session(Request request) {
    for (final part in (request.headers['cookie'] ?? '').split(';')) {
      final cookie = part.trim();
      if (!cookie.startsWith('$cookieName=')) continue;
      final key = hashAdminPassword(cookie.substring(cookieName.length + 1));
      final session = _sessions[key];
      if (session == null) continue;
      final now = _clock();
      if (_expired(session, now)) {
        _sessions.remove(key);
        continue;
      }
      session.lastUsed = now;
      return key;
    }
    return null;
  }

  /// The visitor's address. The port is bound to localhost, so X-Real-IP
  /// always comes from our own Nginx. One IPv6 customer owns a whole /64
  /// network and therefore counts as one visitor.
  String _address(Request request) {
    final raw = request.headers['x-real-ip'] ??
        (request.context['shelf.io.connection_info'] as HttpConnectionInfo?)
            ?.remoteAddress
            .address;
    final ip = InternetAddress.tryParse(raw ?? '');
    if (ip == null) return 'unknown';
    if (ip.type != InternetAddressType.IPv6) return ip.address;
    return ip.rawAddress
        .take(8)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<Map<String, dynamic>?> _body(Request request) async {
    final bytes = <int>[];
    await for (final chunk in request.read()) {
      bytes.addAll(chunk);
      if (bytes.length > maxBody) return null;
    }
    try {
      return (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>();
    } on Object {
      return null;
    }
  }

  String _cookie(String value, int maxAge) =>
      '$cookieName=$value; Path=/admin/; Max-Age=$maxAge; '
      'Secure; HttpOnly; SameSite=Strict';

  Response _reply(int status, Map<String, Object?> body, {String? cookie}) =>
      Response(status, body: jsonEncode(body), headers: {
        'content-type': 'application/json',
        'cache-control': 'no-store',
        'x-content-type-options': 'nosniff',
        if (cookie != null) 'set-cookie': cookie,
      });
}
