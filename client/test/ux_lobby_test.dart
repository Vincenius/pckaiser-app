import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/home_screen.dart';
import 'package:pckaiser/screens/messages_screen.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/screens/online_setup_screen.dart';
import 'package:pckaiser/screens/options_screen.dart';
import 'package:pckaiser/screens/setup_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/empire_card.dart';
import 'package:pckaiser/widgets/lobby_game_row.dart';
import 'package:pckaiser/widgets/lobby_status_card.dart';
import 'package:pckaiser/widgets/realm_picker.dart';
import 'package:pckaiser/widgets/room_card.dart' show formatCountdown;
import 'package:pckaiser/widgets/setup_player_row.dart';

/// Main menu, online lobby, match overview and setup after the design
/// review 2026-12-04 (M05, M08, M09).

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  Map<String, dynamic> view;
  int unread = 0;
  final kicked = <String>[];

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async =>
      view;

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async => {
    'unread': unread,
    'contacts': [
      {
        'ref': 'r1',
        'name': 'Bernd',
        'order': 1,
        'unread': unread,
        'last': 'Abgemacht.',
        'last_at': '2026-12-03T10:00:00Z',
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> openSlots(String matchId) async => {
    'status': 'waiting',
    'realm_count': 12,
    'taken_slots': [3],
    'taken_colors': const [],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeService implements OnlineService {
  _FakeService(this.api);
  @override
  final ApiClient api;
  @override
  String? get playerId => 'p5';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A small phone with doubled text — nothing may overflow.
void _bigText(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
}

Widget _app(Widget home, {double textScale = 1}) => MaterialApp(
  theme: pkTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: home,
);

Future<void> _settleIo(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

gc.GameState _game(List<int> slots) => gc.newGame(
  gc.GameSetup(
    humans: [
      for (final slot in slots)
        gc.HumanPlayerSetup(
          founderName: 'P$slot',
          gender: 1,
          countrySlot: slot,
          dorfName: 'D$slot',
        ),
    ],
    reformationYear: 1020,
    ottomanYear: 1040,
    seed: 42,
  ),
);

Map<String, dynamic> _activeView(
  gc.GameState state, {
  int awaited = 1,
  bool yourTurn = false,
  String? creator,
  int idle = 0,
}) => {
  'id': 'ABCDE',
  'status': 'active',
  'your_turn': yourTurn,
  'your_slot': 5,
  'creator_id': creator,
  'awaited_player_id': 'p$awaited',
  'awaited_slot': awaited,
  'turn_deadline': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 17, minutes: 41, seconds: 30))
      .toIso8601String(),
  'players': [
    for (final s in [1, 3, 5])
      {
        'player_id': 'p$s',
        'display_name': 'Spieler $s',
        'dynasty_index': s,
        'controlled_slots': [s],
        'idle_turns': s == 3 ? idle : 0,
      },
  ],
  'state': state.toJson(),
};

Future<_FakeApi> _showMatch(
  WidgetTester tester,
  Map<String, dynamic> view, {
  double textScale = 1,
}) async {
  final api = _FakeApi(view);
  await tester.pumpWidget(
    _app(
      OnlineMatchScreen(service: _FakeService(api), matchId: 'ABCDE'),
      textScale: textScale,
    ),
  );
  await tester.pump();
  await tester.pump();
  return api;
}

void main() {
  setUp(() => appLocale.value = 'de');

  group('row texts', () {
    test('title = status, subtitle = room + deadline, war as a chip', () {
      final m = {
        'id': 'KRONE',
        'status': 'active',
        'your_turn': false,
        'awaited_name': 'Bernd',
        'turn_deadline': '2026-12-05T16:10:00Z',
        'war': {'phase': 'rounds', 'round': 3},
      };
      expect(onlineMatchTitle(m), 'Bernd ist am Zug');
      expect(onlineMatchTitle({...m, 'your_turn': true}), 'Du bist am Zug');
      expect(onlineMatchSubtitle(m), startsWith('Raum KRONE · Frist '));
      expect(onlineMatchSubtitle(m, online: true), startsWith('Online · '));
      expect(warChipLabel(m['war'] as Map), 'Krieg · Runde 4/20');
      expect(warChipLabel(null), isNull);
    });

    test('a countdown never wraps inside', () {
      final at = DateTime.now().toUtc().add(
        const Duration(hours: 17, minutes: 41, seconds: 30),
      );
      expect(formatCountdown(at.toIso8601String()), '17 h 41 min');
    });
  });

  group('main menu', () {
    late Directory docs;

    setUp(() {
      docs = Directory.systemTemp.createTempSync('ux_home_');
      PathProviderPlatform.instance = _FakePathProvider(docs.path);
    });
    tearDown(() => docs.deleteSync(recursive: true));

    Future<void> writeSaves(WidgetTester tester) => tester.runAsync(() async {
      final dir = Directory('${docs.path}/saves')..createSync();
      await LocalGameSession.create(
        slotName: 'Partie 1',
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
        saves: SaveService(dir),
      );
      // A save from a newer app version: listed, but locked.
      File('${dir.path}/Zukunft.json').writeAsStringSync(
        jsonEncode({
          'meta': {
            'name': 'Zukunft',
            'savedAt': '2020-01-01T00:00:00.000',
            'year': 1010,
            'humanCount': 1,
            'schemaVersion': 9999,
          },
          'state': const {},
        }),
      );
    });

    testWidgets('labelled links instead of corner icons, no bare overflow', (
      tester,
    ) async {
      _bigText(tester);
      await writeSaves(tester);
      await tester.pumpWidget(_app(const HomeScreen(), textScale: 2));
      await _settleIo(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(tr('uxl.continue')), findsOneWidget);
      expect(find.byType(LobbyLogo), findsOneWidget);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text(tr('options')),
        300,
        scrollable: scrollable,
      );
      expect(find.text(tr('championship.hallOfFame')), findsOneWidget);
      expect(find.text(tr('about')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rows have a ⋮ menu; a newer save opens the update hint', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2000);
      addTearDown(tester.view.reset);
      await writeSaves(tester);
      await tester.pumpWidget(_app(const HomeScreen()));
      await _settleIo(tester);
      // No trash can next to the rows.
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byType(LobbyGameRow), findsNWidgets(2));

      await tester.tap(find.text('Zukunft'));
      await tester.pumpAndSettle();
      expect(find.text(tr('setup.updateRequiredTitle')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.text(tr('uxl.close')));
      await tester.pumpAndSettle();

      final row = find.widgetWithText(LobbyGameRow, 'Zukunft');
      await tester.tap(
        find.descendant(of: row, matching: find.byIcon(Icons.more_vert)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('delete')).last);
      await tester.pumpAndSettle();
      // A destructive confirmation names the action, not a question.
      expect(find.text(tr('uxl.deleteSaveTitle')), findsOneWidget);
      final confirm = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, tr('delete')),
      );
      expect(
        confirm.style?.backgroundColor?.resolve({}),
        PkColors.standard.zinnoberFlaeche,
      );
      await tester.tap(find.widgetWithText(FilledButton, tr('delete')));
      await _settleIo(tester);
      expect(find.text('Zukunft'), findsNothing);
    });
  });

  group('match overview', () {
    testWidgets('status card, no exit icon, leave only via ⋮ in vermilion', (
      tester,
    ) async {
      _bigText(tester);
      final state = _game([1, 3, 5])..currentPlayer = 1;
      await _showMatch(tester, _activeView(state), textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.byType(LobbyStatusCard), findsOneWidget);
      expect(find.text('Spieler 1 ist am Zug'), findsOneWidget);
      expect(find.textContaining('noch 17 h 41 min'), findsOneWidget);
      expect(find.text(tr('uxl.change')), findsOneWidget);
      // The old exit icon next to "Aktualisieren" is gone.
      expect(find.byIcon(Icons.logout), findsNothing);
      // One footer button: the outlined map button while waiting.
      expect(find.byType(FilledButton), findsNothing);
      expect(
        find.widgetWithText(OutlinedButton, tr('online.viewRealmAndMap')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip(tr('uxl.moreActions')));
      await tester.pumpAndSettle();
      final leave = tester.widget<Text>(find.text(tr('online.leaveGame')));
      expect(leave.style?.color, PkColors.standard.zinnober);
      await tester.tap(find.text(tr('online.leaveGame')));
      await tester.pumpAndSettle();
      expect(find.text(tr('uxl.leaveFinal')), findsOneWidget);
      await tester.tap(find.text(tr('cancel')));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('your turn: brass card and "Zug spielen" as the one button', (
      tester,
    ) async {
      _bigText(tester);
      final state = _game([1, 3, 5])..currentPlayer = 5;
      await _showMatch(
        tester,
        _activeView(state, awaited: 5, yourTurn: true),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final card = tester.widget<LobbyStatusCard>(find.byType(LobbyStatusCard));
      expect(card.kind, LobbyStatusKind.yourTurn);
      expect(find.text(tr('uxl.yourTurn')), findsOneWidget);
      expect(find.text(tr('uxl.nextName', {'name': 'Spieler 1'})), findsOne);
      expect(
        find.widgetWithText(FilledButton, tr('online.playTurn')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a war shows its header on the dark vermilion ground', (
      tester,
    ) async {
      _bigText(tester);
      final state = _game([1, 3, 5])
        ..currentPlayer = 1
        ..activeWar = gc.ActiveWar(
          attackerSlot: 1,
          defenderSlot: 5,
          phase: gc.WarPhase.rounds,
        );
      await _showMatch(tester, _activeView(state), textScale: 2);
      expect(tester.takeException(), isNull);
      final card = tester.widget<LobbyStatusCard>(find.byType(LobbyStatusCard));
      expect(card.kind, LobbyStatusKind.war);
      expect(
        card.header,
        tr('uxl.warWith', {'realm': realmName(1), 'round': 1}),
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('messages row, kick in its own line, value grid', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2400);
      addTearDown(tester.view.reset);
      final state = _game([1, 3, 5])..currentPlayer = 1;
      final api = _FakeApi(_activeView(state, creator: 'p5', idle: 3))
        ..unread = 2;
      await tester.pumpWidget(
        _app(OnlineMatchScreen(service: _FakeService(api), matchId: 'ABCDE')),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.text('Bernd: Abgemacht.'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      // "Rauswerfen" below the row, with the reason next to it.
      final kick = find.text(tr('online.kick'));
      expect(kick, findsOneWidget);
      final name = find.textContaining('Spieler 3 — ');
      expect(
        tester.getTopLeft(kick).dy,
        greaterThan(tester.getBottomLeft(name).dy),
      );
      expect(find.text('${state.realm(5).treasury} T'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the waiting room: arms, a readable code and a copy button', (
      tester,
    ) async {
      _bigText(tester);
      await _showMatch(tester, {
        'id': 'BURGX',
        'status': 'waiting',
        'your_turn': false,
        'creator_id': 'p5',
        'seat_cap': 6,
        'players': [
          {'player_id': 'p1', 'display_name': 'Bernd', 'dynasty_index': 1},
          {'player_id': 'p5', 'display_name': 'Anna', 'dynasty_index': 5},
        ],
        'settings': const {'map_size': 'klein', 'realm_count': 6},
      }, textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('BURGX'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final code = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(code.data, 'BURGX');
      expect(code.style?.fontFamily, pkBodyFont);
      expect(code.style?.letterSpacing, 4);
      expect(find.text(tr('uxl.copy')), findsOneWidget);
      expect(find.byIcon(Icons.person), findsNothing);
      // The host starts from the pinned footer.
      expect(
        find.widgetWithText(FilledButton, tr('online.startGame')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a failed refresh: dark vermilion card with a retry', (
      tester,
    ) async {
      final card = LobbyStatusCard(
        kind: LobbyStatusKind.error,
        title: 'Keine Verbindung',
        lines: const ['offline'],
        onRetry: () async {},
      );
      await tester.pumpWidget(_app(Scaffold(body: card)));
      final material = tester.widget<Card>(find.byType(Card));
      expect(material.color, PkColors.standard.zinnoberGrund);
      expect(
        find.widgetWithText(OutlinedButton, tr('online.retry')),
        findsOneWidget,
      );
    });
  });

  group('chat', () {
    testWidgets('the rules hint fits large text', (tester) async {
      _bigText(tester);
      await tester.pumpWidget(
        _app(
          ConversationScreen(
            api: _ChatApi(),
            matchId: 'ABCDE',
            playerId: 'me',
            ref: 'r1',
            name: 'Berta',
          ),
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(tr('uxl.rulesGotIt')), findsOneWidget);
    });
  });

  group('setup', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ux_setup_'));
    tearDown(() => dir.deleteSync(recursive: true));

    testWidgets('fits a small phone with doubled text', (tester) async {
      _bigText(tester);
      await tester.pumpWidget(
        _app(SetupScreen(saves: SaveService(dir)), textScale: 2),
      );
      await _settleIo(tester);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text(tr('setup.advancedOptions')),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.text(tr('setup.advancedOptions')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(tr('setup.aiStrengthLabel')),
        300,
        scrollable: scrollable,
      );
      expect(tester.takeException(), isNull);
      // Label above the segments, in one piece.
      final label = tester.getRect(find.text(tr('setup.aiStrengthLabel')));
      final segments = tester.getRect(
        find.byType(SegmentedButton<gc.AiDifficulty>),
      );
      expect(label.bottom, lessThanOrEqualTo(segments.top));
    });

    testWidgets('the collapsed options show a one-line summary', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(SetupScreen(saves: SaveService(dir))));
      await _settleIo(tester);
      expect(find.text('Groß · 30 Reiche · Computer: Mittel'), findsOneWidget);
    });

    testWidgets('leaving with changes asks first, untouched leaves at once', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SetupScreen(saves: SaveService(dir)),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      Future<void> settle() async {
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('open'));
      await settle();
      await tester.tap(find.byType(BackButton));
      await settle();
      expect(find.byType(SetupScreen), findsNothing);

      await tester.tap(find.text('open'));
      await settle();
      await tester.enterText(
        find.widgetWithText(TextField, tr('setup.founderNameLabel')),
        'Anna',
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(tr('uxl.discardSetupTitle')), findsOneWidget);
      await tester.tap(find.text(tr('cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('uxl.discard')));
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsNothing);
    });

    testWidgets('an existing save name: inline hint and "Überschreiben"', (
      tester,
    ) async {
      final saves = SaveService(dir);
      await tester.runAsync(
        () => File('${dir.path}/Alt.json').writeAsString('{}'),
      );
      await tester.pumpWidget(_app(SetupScreen(saves: saves)));
      await _settleIo(tester);
      expect(find.text(tr('uxl.overwriteAndStart')), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, tr('setup.slotNameLabel')),
        'Alt',
      );
      await _settleIo(tester);
      expect(find.text(tr('uxl.slotExists')), findsOneWidget);
      expect(find.text(tr('uxl.overwriteAndStart')), findsOneWidget);
    });

    testWidgets('a prefill sets realm and founder of player 1', (tester) async {
      await tester.pumpWidget(
        _app(
          SetupScreen(
            saves: SaveService(dir),
            initialRealm: 7,
            initialName: 'Otto',
          ),
        ),
      );
      await _settleIo(tester);
      expect(find.widgetWithText(TextField, 'Otto'), findsOneWidget);
      expect(tester.widget<RealmField>(find.byType(RealmField)).slot, 7);
      expect(find.text(gc.cityNames[6]), findsOneWidget);
    });

    testWidgets('player 2 is a compact row; its realm sheet locks player 1', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(SetupScreen(saves: SaveService(dir))));
      await _settleIo(tester);
      await tester.enterText(
        find.widgetWithText(TextField, tr('setup.founderNameLabel')),
        'Anna',
      );
      await tester.tap(find.text(tr('uxl.addPlayerHotSeat')));
      await tester.pumpAndSettle();
      // The edit sheet opened for the new player.
      expect(find.byType(BottomSheet), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      await tester.enterText(
        find.descendant(
          of: sheet,
          matching: find.widgetWithText(
            TextField,
            tr('setup.founderNameLabel'),
          ),
        ),
        'Bernd',
      );
      await tester.tap(
        find.descendant(of: sheet, matching: find.byType(RealmField)),
      );
      await tester.pumpAndSettle();
      final locked = find.descendant(
        of: find.byType(RealmPickerList),
        matching: find.text(tr('uxl.realmChosenBy', {'name': 'Anna'})),
      );
      expect(locked, findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('uxl.done')));
      await tester.pumpAndSettle();
      expect(find.byType(SetupPlayerRow), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SetupPlayerRow),
          matching: find.text('Bernd'),
        ),
        findsOneWidget,
      );
      // Only player 1 keeps the full card on the page.
      expect(find.byType(EmpireCard), findsOneWidget);
    });
  });

  group('online setup', () {
    testWidgets('joining: Land via the realm sheet, taken realms locked', (
      tester,
    ) async {
      _bigText(tester);
      await tester.pumpWidget(
        _app(
          OnlineSetupScreen(
            mode: OnlineSetupMode.joinPublic,
            api: _FakeApi(const {}),
            matchId: 'ABCDE',
          ),
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButtonFormField<int?>), findsNothing);
      await tester.tap(find.byType(RealmField));
      await tester.pumpAndSettle();
      final list = tester.widget<RealmPickerList>(find.byType(RealmPickerList));
      expect(list.choices, hasLength(12));
      expect(list.choices[2].lockedReason, tr('uxl.realmTaken'));
      expect(list.randomLabel, tr('game.random'));
    });

    testWidgets('a missing room code is marked at its field', (tester) async {
      await tester.pumpWidget(
        _app(const OnlineSetupScreen(mode: OnlineSetupMode.joinByCode)),
      );
      await tester.tap(find.text(tr('online.join')));
      await tester.pump();
      expect(find.text(tr('online.enterRoomCode')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  testWidgets('the language is chosen with radio buttons', (tester) async {
    await tester.pumpWidget(_app(const OptionsScreen()));
    await tester.pump();
    expect(find.byType(RadioListTile<String>), findsNWidgets(3));
  });
}

class _ChatApi implements ApiClient {
  @override
  Future<Map<String, dynamic>> conversation(
    String matchId,
    String playerId,
    String ref,
  ) async => {'blocked': false, 'messages': const []};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
