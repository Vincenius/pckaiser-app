import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/home_screen.dart';
import 'package:pckaiser/screens/setup_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/widgets/advanced_options.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Routes `getApplicationDocumentsDirectory` to a temp dir, so the home
/// screen's [SaveService.open] lists a save folder the test controls.
class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Writes a real save named [name] into [saves].
Future<void> _save(SaveService saves, String name) => LocalGameSession.create(
  slotName: name,
  setup: gc.GameSetup(
    humans: [
      gc.HumanPlayerSetup(
        founderName: 'Anna',
        gender: 1,
        countrySlot: 1,
        dorfName: gc.cityNames[0],
      ),
    ],
    reformationYear: gc.defaultReformationYear,
    ottomanYear: gc.defaultOttomanYear,
    mapSize: gc.MapSize.klein,
    realmCount: gc.MapSize.klein.minRealmCount,
    seed: 7,
  ),
  saves: saves,
);

/// Lets the screens' real file I/O finish: each round gives the event loop
/// real time, then pumps the callbacks that were waiting for it.
Future<void> _settleIo(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

void main() {
  setUp(() => appLocale.value = 'de');

  group('home screen', () {
    late Directory docs;

    setUp(() {
      docs = Directory.systemTemp.createTempSync('home_');
      PathProviderPlatform.instance = _FakePathProvider(docs.path);
    });
    tearDown(() => docs.deleteSync(recursive: true));

    Future<void> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await _settleIo(tester);
    }

    bool isFilled(WidgetTester tester, String label) => find
        .ancestor(of: find.text(label), matching: find.byType(FilledButton))
        .evaluate()
        .isNotEmpty;

    testWidgets('without saves the tutorial is the main button', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(isFilled(tester, tr('tutorial')), isTrue);
      expect(isFilled(tester, tr('newGame')), isFalse);
      // The tutorial comes first.
      expect(
        tester.getTopLeft(find.text(tr('tutorial'))).dy,
        lessThan(tester.getTopLeft(find.text(tr('newGame'))).dy),
      );
    });

    testWidgets('with a save "Fortsetzen" is the one filled button', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final dir = Directory('${docs.path}/saves')..createSync();
        await _save(SaveService(dir), 'Partie 1');
      });
      await pumpHome(tester);
      // The continue card names the last save.
      expect(find.text('Partie 1'), findsWidgets);
      expect(isFilled(tester, tr('uxl.resume')), isTrue);
      expect(isFilled(tester, tr('newGame')), isFalse);
      expect(isFilled(tester, tr('tutorial')), isFalse);
      expect(find.byType(FilledButton), findsOneWidget);
    });
  });

  group('setup screen', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('setup_'));
    tearDown(() => dir.deleteSync(recursive: true));

    testWidgets('the default save name skips names already in use', (
      tester,
    ) async {
      final saves = SaveService(dir);
      await tester.runAsync(() => _save(saves, 'Partie 1'));
      await tester.pumpWidget(MaterialApp(home: SetupScreen(saves: saves)));
      await _settleIo(tester);
      expect(find.text('Partie 2'), findsOneWidget);
      expect(find.text('Partie 1'), findsNothing);
    });

    testWidgets('an empty founder name is marked at its field', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: SetupScreen(saves: SaveService(dir))),
      );
      expect(find.text(tr('setup.errorFounderName')), findsNothing);
      await tester.tap(find.text(tr('setup.startGame')));
      await tester.pump();
      // In place, not as a snackbar, and the field has the focus.
      expect(find.text(tr('setup.errorFounderName')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      final field = tester.widget<TextField>(
        find.widgetWithText(TextField, tr('setup.founderNameLabel')),
      );
      expect(field.focusNode?.hasFocus, isTrue);
      // Typing a name clears the error.
      await tester.enterText(
        find.widgetWithText(TextField, tr('setup.founderNameLabel')),
        'Anna',
      );
      await tester.pump();
      expect(find.text(tr('setup.errorFounderName')), findsNothing);
    });
  });

  group('event year fields', () {
    test('accept only years within the allowed range', () {
      expect(reformationYearError('1020'), isNull);
      expect(reformationYearError('${gc.minEventYear - 1}'), isNotNull);
      expect(reformationYearError(''), isNotNull);
      expect(ottomanYearError('$maxEventYear'), isNull);
      expect(ottomanYearError('${maxEventYear + 1}'), isNotNull);
      expect(warStartYearError('$minWarStartYear'), isNull);
      // The report's typo: wars would never be allowed.
      expect(warStartYearError('10101001'), isNotNull);
      expect(
        validateEventYears(
          reformation: '1020',
          ottoman: '1040',
          warStart: '1010',
        ),
        isNull,
      );
    });

    testWidgets('take four digits at most and show the error in place', (
      tester,
    ) async {
      final reformation = TextEditingController(text: '1020');
      final ottoman = TextEditingController(text: '1040');
      final warStart = TextEditingController(text: '1010');
      addTearDown(reformation.dispose);
      addTearDown(ottoman.dispose);
      addTearDown(warStart.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdvancedOptionsCard(
                reformation: reformation,
                ottoman: ottoman,
                warStart: warStart,
                mapSize: gc.MapSize.gross,
                onMapSizeChanged: (_) {},
                realmCount: gc.MapSize.gross.defaultRealmCount,
                onRealmCountChanged: (_) {},
                aiDifficulty: gc.AiDifficulty.mittel,
                onAiDifficultyChanged: (_) {},
                suggestChildNames: true,
                onSuggestChildNamesChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(tr('setup.advancedOptions')));
      await tester.pumpAndSettle();
      final field = find.widgetWithText(
        TextField,
        tr('setup.warStartYearLabel'),
      );
      await tester.enterText(field, '10x101001');
      await tester.pump();
      expect(warStart.text, '1010');
      await tester.enterText(field, '1200');
      await tester.pump();
      expect(
        find.text(tr('setup.tooLateWar', {'year': maxEventYear})),
        findsOneWidget,
      );
      final textField = tester.widget<TextField>(field);
      expect(textField.inputFormatters, isNotEmpty);
      expect(
        textField.inputFormatters!.first,
        isA<FilteringTextInputFormatter>(),
      );
    });
  });
}
