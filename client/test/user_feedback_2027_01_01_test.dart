import 'dart:io';

import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/screens/setup_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/services/settings_service.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/height_reporter.dart';
import 'package:pckaiser/widgets/menus.dart';
import 'package:pckaiser/widgets/realm_picker.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Player feedback of 29–31 Dec 2026.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() {
    appLocale.value = 'de';
    dir = Directory.systemTemp.createTempSync('pckaiser_feedback_');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
    SettingsService.instance = null;
  });
  tearDown(() {
    SettingsService.instance = null;
    dir.deleteSync(recursive: true);
  });

  Future<LocalGameSession> newSession() => LocalGameSession.create(
    slotName: 'Test',
    setup: gc.GameSetup(
      humans: [
        gc.HumanPlayerSetup(
          founderName: 'Anna',
          gender: 1,
          countrySlot: 17,
          dorfName: 'A',
        ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 7,
    ),
    saves: SaveService(dir),
  );

  testWidgets('the map starts below the full-width top bar', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final session = (await tester.runAsync(newSession))!;
    await tester.pumpWidget(
      MaterialApp(home: GameScreen.online(session: session)),
    );
    MapGame? game;
    for (var i = 0; i < 600 && (game == null || !game.isLoaded); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      final widgets = find.byType(GameWidget<MapGame>).evaluate();
      if (widgets.isNotEmpty) {
        game = (widgets.first.widget as GameWidget<MapGame>).game;
      }
    }
    await tester.pump(const Duration(milliseconds: 100));
    final bar = tester.getRect(find.byType(HeightReporter));
    expect(bar.left, 0);
    expect(bar.width, 360);
    expect(game!.topInset, bar.height);

    // Scrolled to the very top, row 0 begins right below the bar.
    game.centerOnTile(0, 0);
    final top = game.camera.localToGlobal(Vector2.zero());
    expect(top.y, closeTo(bar.height, 0.01));
    expect(top.x, closeTo(0, 0.01));
    expect(game.isTileVisible(0, 0), isTrue);

    // Zoomed out as far as it goes, the top row is still reachable.
    game.camera.viewfinder.zoom = 0.0001;
    game.onGameResize(game.size);
    game.centerOnTile(0, 0);
    expect(
      game.camera.localToGlobal(Vector2.zero()).y,
      closeTo(bar.height, 0.01),
    );
  });

  testWidgets('"Mein Reich" lists grain and cattle apart', (tester) async {
    for (final width in [360.0, 700.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 740);
      addTearDown(tester.view.reset);
      final session = (await tester.runAsync(newSession))!;
      final realm = session.state.realm(17)
        ..grainHarvest = 120
        ..livestockHarvest = 80;
      await tester.pumpWidget(
        MaterialApp(
          theme: pkTheme(),
          home: Scaffold(
            body: RealmFigures(state: session.state, realm: realm),
          ),
        ),
      );
      expect(find.text('Vorrat Korn / Vieh'), findsOneWidget);
      expect(find.text('120 / 80'), findsOneWidget);
    }
  });

  testWidgets('a new local game starts with the last settings', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final settings = await SettingsService.init();
      await settings.rememberLocalSetup({
        'mapSize': 'klein',
        'realmCount': 10,
        'ruleset': 'classic',
        'aiDifficulty': 'schwer',
        'suggestChildNames': false,
        'reformation': '1033',
        'ottoman': '1055',
        'warStart': '1012',
        'players': [
          {
            'name': 'Otto',
            'dorf': 'Ottodorf',
            'countrySlot': 7,
            'gender': 1,
            'color': null,
          },
          // Same realm twice: the second falls back to random.
          {
            'name': 'Berta',
            'dorf': '',
            'countrySlot': 7,
            'gender': 0,
            'color': null,
          },
        ],
      });
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: SetupScreen(saves: SaveService(dir)),
      ),
    );
    await tester.pump();
    expect(find.widgetWithText(TextField, 'Otto'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Ottodorf'), findsOneWidget);
    expect(tester.widget<RealmField>(find.byType(RealmField).first).slot, 7);
    expect(find.textContaining('Berta'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The tutorial's end brings its own values.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: SetupScreen(
          saves: SaveService(dir),
          initialRealm: 3,
          initialName: 'Tina',
        ),
      ),
    );
    await tester.pump();
    expect(find.widgetWithText(TextField, 'Tina'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Otto'), findsNothing);
  });

  testWidgets('starting a game remembers the form', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    await tester.runAsync(SettingsService.init);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: SetupScreen(saves: SaveService(dir)),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, tr('setup.founderNameLabel')),
      'Stefan',
    );
    await tester.tap(find.text(tr('setup.startGame')));
    for (
      var i = 0;
      i < 200 && SettingsService.instance!.lastLocalSetup == null;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    final stored = SettingsService.instance!.lastLocalSetup!;
    expect((stored['players'] as List).single['name'], 'Stefan');
    expect(stored['mapSize'], 'gross');
    // Let the write finish before the folder goes.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
