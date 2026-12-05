import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/game_session.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/services/settings_service.dart';
import 'package:pckaiser/state/game_controller.dart';

/// Fixes from the state/services review of 2026-12-05.

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// A local session whose actions wait for [gate] — stands in for an online
/// submission that is still out when the screen closes.
class _GatedSession implements GameSession {
  _GatedSession(this._inner);

  final LocalGameSession _inner;
  final Completer<void> gate = Completer<void>();

  @override
  GameState get state => _inner.state;

  @override
  bool get isOnline => false;

  @override
  int? get turnTimeoutHours => null;

  @override
  DateTime? get turnDeadline => null;

  @override
  bool get canUndo => true;

  @override
  bool get awaitingRemote => false;

  @override
  Future<ActionResult> apply(PlayerAction action) async {
    await gate.future;
    return _inner.apply(action);
  }

  @override
  void restore(GameState snapshot) => _inner.restore(snapshot);

  @override
  Future<List<GameEvent>> endWarRound(int slot) => _inner.endWarRound(slot);

  @override
  Future<List<GameEvent>> endTurnAndAdvance() => _inner.endTurnAndAdvance();

  @override
  Future<void> resumeAfterWar() => _inner.resumeAfterWar();

  @override
  Future<void> save() => _inner.save();
}

GameSetup _setup() => GameSetup(
  humans: [
    HumanPlayerSetup(
      founderName: 'Anna',
      gender: 1,
      countrySlot: 1,
      dorfName: 'A',
    ),
  ],
  reformationYear: 1020,
  ottomanYear: 1040,
  seed: 42,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('pckaiser_review_');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
  });

  tearDown(() {
    SettingsService.instance = null;
    appLocale.value = 'de';
    tmp.deleteSync(recursive: true);
  });

  test('settings written back to back without await all land', () async {
    final settings = await SettingsService.init();
    const key = 'online:M:1';
    // The turn report fires these without awaiting (decisions.dart); two
    // writes sharing the temp file used to break the second rename.
    await Future.wait([
      settings.rememberTurnReportYear(key, 1003),
      settings.rememberShownDrama(key, {
        'floor': 4,
        'shown': [5, 6],
      }),
      settings.rememberMapZoom(key, 1.25),
      settings.rememberMapZoom(key, 1.5),
    ]);

    final reloaded = await SettingsService.init();
    expect(reloaded.turnReportYear(key), 1003);
    expect(reloaded.shownDrama(key), {
      'floor': 4,
      'shown': [5, 6],
    });
    expect(reloaded.mapZoom(key), 1.5);
  });

  test('an action answered after the screen closed does not throw', () async {
    final session = _GatedSession(
      await LocalGameSession.create(
        slotName: 'Test',
        setup: _setup(),
        saves: SaveService(tmp),
      ),
    );
    final controller = GameController(session)..confirmHandoff();
    final slot = controller.currentSlot;
    final rate = controller.state.realm(slot).taxRate == taxRateMin
        ? taxRateMin + 1
        : taxRateMin;

    final pending = controller.applyUndoable(
      SetTaxRate(slot: slot, rate: rate),
    );
    controller.dispose();
    session.gate.complete();

    await expectLater(pending, completes);
  });
}
