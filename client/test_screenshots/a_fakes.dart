// Fork A helpers: a fake documents directory (saves, settings, online
// profile) and a fake HTTP layer so the REAL OnlineService/ApiClient talk
// to an in-memory "server".
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pckaiser/app_version.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/services/settings_service.dart';
import 'package:pckaiser/theme/pk_theme.dart';

import 'shot.dart';

class FakePathProvider extends PathProviderPlatform {
  FakePathProvider(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// What the fake server answers: `(status, data)`; a status != 200 sends
/// `{error: data}`.
typedef Handler = (int, Object?) Function(
  String method,
  Uri uri,
  Map<String, dynamic>? body,
);

/// Mutable, scenario-driven in-memory server.
class FakeServer {
  List<Map<String, dynamic>> myMatches = [];
  List<Map<String, dynamic>> publicMatches = [];
  Map<String, dynamic>? championship;
  List<Map<String, dynamic>> championshipResults = [];
  Map<String, Map<String, dynamic>> matchViews = {};
  Map<String, dynamic> openSlots = {
    'status': 'waiting',
    'taken_slots': [1, 9],
    'taken_colors': <int>[],
    'realm_count': 30,
  };

  /// When set, every request fails like an unreachable server.
  bool down = false;

  (int, Object?) handle(String method, Uri uri, Map<String, dynamic>? body) {
    final p = uri.path;
    if (down) return (503, null);
    if (method == 'POST' && p == '/api/v1/players') return (200, {});
    if (method == 'PATCH' && p.startsWith('/api/v1/players/')) {
      return (200, {});
    }
    if (p.endsWith('/matches') && p.startsWith('/api/v1/players/')) {
      return (200, myMatches);
    }
    if (p == '/api/v1/matches/public') return (200, publicMatches);
    if (p == '/api/v1/championship') {
      return (200, {'championship': championship});
    }
    if (p == '/api/v1/championship/results') {
      return (200, championshipResults);
    }
    final m = RegExp(r'^/api/v1/matches/([A-Z0-9]+)(/.*)?$').firstMatch(p);
    if (m != null) {
      final id = m.group(1)!;
      final rest = m.group(2) ?? '';
      if (rest == '/openslots') return (200, openSlots);
      if (rest == '/messages') {
        return (200, {'unread': 0, 'contacts': const []});
      }
      if (rest.isEmpty && matchViews[id] != null) {
        return (200, matchViews[id]);
      }
      if (rest == '/start' || rest == '/leave' || rest == '/kick') {
        return (200, matchViews[id] ?? {});
      }
    }
    return (404, 'not found: $method $p');
  }
}

final server = FakeServer();

class FakeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient();
}

class _FakeClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(method, url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  @override
  ContentType? contentType;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.method, this.uri);
  @override
  final String method;
  @override
  final Uri uri;
  final _body = StringBuffer();

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  void write(Object? object) => _body.write(object);

  @override
  Future<HttpClientResponse> close() async {
    final body = _body.isEmpty
        ? null
        : (jsonDecode(_body.toString()) as Map).cast<String, dynamic>();
    final (status, data) = server.handle(method, uri, body);
    final text = status == 200
        ? jsonEncode({'data': data, 'error': null})
        : status >= 500
        ? '<html>502 Bad Gateway</html>'
        : jsonEncode({'data': null, 'error': data});
    return _FakeResponse(status, text);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends StreamView<List<int>>
    implements HttpClientResponse {
  _FakeResponse(this.statusCode, String text)
    : super(Stream.value(utf8.encode(text)));
  @override
  final int statusCode;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// --- Documents directory -------------------------------------------------

late Directory docs;

/// Fresh fake documents dir + fake HTTP. Call inside a test body.
bool _symbolsLoaded = false;

/// Glyphs the bundled fonts lack (⚔ in some status lines) come from the
/// system on a phone; the test renderer only knows loaded fonts.
Future<void> loadSymbolFallback() async {
  if (_symbolsLoaded) return;
  _symbolsLoaded = true;
  final bytes = await File('/System/Library/Fonts/Apple Symbols.ttf').readAsBytes();
  final loader = FontLoader('AppleSymbols')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> setUpDevice(
  WidgetTester tester, {
  bool online = true,
  bool whatsNewSeen = true,
}) async {
  HttpOverrides.global = FakeHttpOverrides();
  await tester.runAsync(() async {
    await loadSymbolFallback();
    docs = await Directory.systemTemp.createTemp('shots_docs');
    await Directory('${docs.path}/saves').create();
    PathProviderPlatform.instance = FakePathProvider(docs.path);
    final settings = await SettingsService.init();
    await settings.setLanguageChoice('de');
    if (whatsNewSeen) await settings.markWhatsNewSeen(appVersion);
    if (online) await writeProfile();
  });
  appLocale.value = 'de';
}

Future<void> writeProfile({String name = 'Anna'}) async {
  await File('${docs.path}/pckaiser_online.json').writeAsString(
    jsonEncode({
      'server_url': 'https://pckaiser.example',
      'display_name': name,
      'player_id': 'p1',
    }),
  );
}

Future<void> deleteProfile() async {
  final f = File('${docs.path}/pckaiser_online.json');
  if (f.existsSync()) await f.delete();
}

SaveService get saves => SaveService(Directory('${docs.path}/saves'));

/// Writes a save slot whose schema is newer than this build supports.
Future<void> writeFutureSave(String name) async {
  await File('${docs.path}/saves/${Uri.encodeComponent(name)}.json')
      .writeAsString(
        jsonEncode({
          'meta': {
            'name': name,
            'savedAt': DateTime(2026, 11, 2, 19, 5).toIso8601String(),
            'year': 1034,
            'humanCount': 2,
            'playerNames': ['Anna', 'Bernd'],
            'schemaVersion': gc.currentSchemaVersion + 5,
          },
          'state': <String, dynamic>{},
        }),
      );
}

/// [app] from shot.dart plus a system-symbol fallback font, as a phone
/// has (the ⚔ in war status lines).
Widget appA(Widget home) {
  final base = pkTheme();
  const fallback = ['AppleSymbols'];
  return capturable(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamilyFallback: fallback),
        primaryTextTheme: base.primaryTextTheme.apply(
          fontFamilyFallback: fallback,
        ),
        listTileTheme: base.listTileTheme.copyWith(
          titleTextStyle: base.listTileTheme.titleTextStyle?.copyWith(
            fontFamilyFallback: fallback,
          ),
          subtitleTextStyle: base.listTileTheme.subtitleTextStyle?.copyWith(
            fontFamilyFallback: fallback,
          ),
        ),
      ),
      locale: const Locale('de'),
      supportedLocales: const [Locale('de'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}
