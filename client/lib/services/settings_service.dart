import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import '../l10n/strings.dart';
import 'push_kinds.dart';

/// App-wide preferences, stored as one small JSON file in the
/// application-documents directory (same pattern as [SaveService]).
/// Holds the UI language, the last-seen "What's new" version and the
/// optional-notification opt-outs.
class SettingsService {
  SettingsService._(this._file, this._data, this.hadStoredSettings);

  /// Loaded once at startup by `main.dart`; null until then (and in
  /// widget tests, which pump screens directly).
  static SettingsService? instance;

  static Future<SettingsService> init() async {
    final docs = await getApplicationDocumentsDirectory();
    final file = File('${docs.path}/settings.json');
    final existed = file.existsSync();
    var data = <String, dynamic>{};
    try {
      if (existed) {
        data = (jsonDecode(file.readAsStringSync()) as Map)
            .cast<String, dynamic>();
      }
    } on Object {
      // Corrupt settings file: fall back to defaults rather than crash.
    }
    final service = SettingsService._(file, data, existed);
    instance = service;
    appLocale.value = service.resolvedLocale;
    return service;
  }

  final File _file;
  final Map<String, dynamic> _data;

  /// True when a settings file was already on disk at startup — one half
  /// of the "is this a first launch" test (the other is whether any save
  /// exists). A returning player who never changed a setting has none.
  final bool hadStoredSettings;

  /// The app version the "What's new" modal was last shown for (null =
  /// never shown — a fresh install or an upgrade from before the modal
  /// existed). Compared against `appVersion` on launch; only one version
  /// is remembered, so re-installing an old build cannot resurrect a
  /// dismissed dialog.
  String? get lastSeenWhatsNewVersion =>
      _data['lastSeenWhatsNewVersion'] as String?;

  /// Records [version] as seen, so its "What's new" modal never shows
  /// again (called after the modal is dismissed).
  Future<void> markWhatsNewSeen(String version) async {
    _data['lastSeenWhatsNewVersion'] = version;
    await _persist();
  }

  /// The stored choice: 'system' (default — follow the device language),
  /// 'de' or 'en'.
  String get languageChoice {
    final v = _data['language'] as String?;
    return v == 'de' || v == 'en' ? v! : 'system';
  }

  /// The UI locale the choice resolves to: 'system' maps German devices
  /// to German and every other device language to English.
  String get resolvedLocale {
    final choice = languageChoice;
    if (choice != 'system') return choice;
    final device = ui.PlatformDispatcher.instance.locale.languageCode;
    return device == 'de' ? 'de' : 'en';
  }

  /// Persists [choice] ('system' | 'de' | 'en') and switches the live UI
  /// language immediately.
  Future<void> setLanguageChoice(String choice) async {
    _data['language'] = choice;
    appLocale.value = resolvedLocale;
    await _persist();
  }

  /// Whether the one-time "notify me about the Weltmeisterschaft?" question
  /// was answered (either way) — the topic is only ever subscribed after an
  /// explicit yes (store guidelines: promotional pushes need opt-in).
  bool get championshipPromptAnswered =>
      _data['championshipPromptAnswered'] == true;

  /// Stores the answer: [enabled] becomes the championship notification
  /// switch, and the question is never asked again.
  Future<void> answerChampionshipPrompt({required bool enabled}) async {
    _data['championshipPromptAnswered'] = true;
    await setPushEnabled(pushChampionship, enabled);
  }

  /// `[DESIGNED 2026-08-24, user request]` The OPTIONAL online
  /// notifications the player switched off — [optionalPushKinds] values.
  /// Stored as an opt-OUT list (all notifications are on by default, and a
  /// kind added by a later build starts out on, exactly as on a fresh
  /// install). The server holds the authoritative copy on the player
  /// record — this is the local mirror the options screen renders and
  /// `OnlineService.syncPushPrefs` uploads.
  Set<String> get pushOptOut => {
        for (final k in (_data['pushOptOut'] as List? ?? const []))
          if (k is String && optionalPushKinds.contains(k)) k,
      };

  /// Whether [kind] is currently switched on (the default for every kind).
  bool pushEnabled(String kind) => !pushOptOut.contains(kind);

  /// Switches notification [kind] on/off. Persists locally; uploading the
  /// new set to the server is the caller's job (`OnlineService`) so the
  /// screen can report a failed sync.
  Future<void> setPushEnabled(String kind, bool enabled) async {
    final next = pushOptOut;
    if (enabled) {
      next.remove(kind);
    } else {
      next.add(kind);
    }
    _data['pushOptOut'] = next.toList()..sort();
    await _persist();
  }

  /// The form of the last local game started, prefilled for the next one
  /// (user request 2026-12-31). Written and read by the setup screen.
  Map<String, dynamic>? get lastLocalSetup =>
      (_data['lastLocalSetup'] as Map?)?.cast<String, dynamic>();

  Future<void> rememberLocalSetup(Map<String, dynamic> setup) async {
    _data['lastLocalSetup'] = setup;
    await _persist();
  }

  /// Whether the player agreed to the message rules (asked before the first
  /// message).
  bool get chatRulesAccepted => _data['chatRulesAccepted'] == true;

  Future<void> acceptChatRules() async {
    _data['chatRulesAccepted'] = true;
    await _persist();
  }

  /// Map zoom last used by a seat of a game ([key] from `MapZoomMemory`).
  /// Kept here because an online match rebuilds its controller every turn
  /// and runs for days across app restarts.
  double? mapZoom(String key) =>
      ((_data['mapZoom'] as Map?)?[key] as num?)?.toDouble();

  /// Only the most recent games are kept, so the file stays small.
  static const int _mapZoomEntries = 40;

  Future<void> rememberMapZoom(String key, double zoom) async {
    final zooms = Map<String, dynamic>.from(
      (_data['mapZoom'] as Map?) ?? const {},
    );
    if (zooms[key] == zoom) return;
    zooms.remove(key);
    zooms[key] = zoom;
    while (zooms.length > _mapZoomEntries) {
      zooms.remove(zooms.keys.first);
    }
    _data['mapZoom'] = zooms;
    await _persist();
  }

  /// Year whose turn report a seat of an online match last saw ([key] from
  /// `TurnReportMemory`).
  int? turnReportYear(String key) =>
      (_data['turnReportYear'] as Map?)?[key] as int?;

  Future<void> rememberTurnReportYear(String key, int year) async {
    final years = Map<String, dynamic>.from(
      (_data['turnReportYear'] as Map?) ?? const {},
    );
    if (years[key] == year) return;
    years.remove(key);
    years[key] = year;
    while (years.length > _mapZoomEntries) {
      years.remove(years.keys.first);
    }
    _data['turnReportYear'] = years;
    await _persist();
  }

  /// Drama popups a seat of an online match already saw ([key] from
  /// `DramaMemory`): `floor` (every event position below it counts as
  /// shown) and `shown` (positions at or above it).
  Map<String, dynamic>? shownDrama(String key) =>
      ((_data['shownDrama'] as Map?)?[key] as Map?)?.cast<String, dynamic>();

  Future<void> rememberShownDrama(String key, Map<String, dynamic> entry) async {
    final all = Map<String, dynamic>.from(
      (_data['shownDrama'] as Map?) ?? const {},
    );
    all.remove(key);
    all[key] = entry;
    while (all.length > _mapZoomEntries) {
      all.remove(all.keys.first);
    }
    _data['shownDrama'] = all;
    await _persist();
  }

  /// The write in progress (completes normally even when it failed), so
  /// the next one waits for it.
  Future<void> _writing = Future<void>.value();

  /// Atomic write of the whole settings JSON (tmp + rename, same pattern
  /// as SaveService) — shared by every setter.
  ///
  /// Writes run one after another: setters are often fired without await
  /// (the turn report remembers its year and its drama back to back), and
  /// two writes sharing the one temp file interleaved — the second rename
  /// found no temp file (an unhandled error), and a shorter write landing
  /// on a longer one left broken JSON, so the next launch dropped every
  /// setting. Each write encodes the data current when it runs.
  Future<void> _persist() {
    final write = _writing.then((_) async {
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(jsonEncode(_data), flush: true);
      await tmp.rename(_file.path);
    });
    _writing = write.catchError((Object _) {});
    return write;
  }
}
