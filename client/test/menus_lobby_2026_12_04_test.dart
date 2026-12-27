import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/realm_arms.dart';
import 'package:pckaiser/game/realm_palette.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/screens/online_setup_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_game_session.dart';
import 'package:pckaiser/services/online_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/empire_card.dart';
import 'package:pckaiser/widgets/menus.dart';
import 'package:pckaiser/widgets/realm_picker.dart';
import 'package:pckaiser/widgets/realm_shield.dart';

/// Menu and lobby fixes from the 2026-12-04 online test: send money (U4),
/// class surcharges in the military menu (U5), seat count and war-year
/// range (U9), similar colors at setup (U13).

class _FakeApi implements ApiClient {
  _FakeApi(this.view);
  Map<String, dynamic> view;
  final sent = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async =>
      view;

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async => {
    'unread': 0,
    'contacts': const [],
  };

  @override
  Future<Map<String, dynamic>> submitAction({
    required String matchId,
    required String playerId,
    required Map<String, dynamic> action,
  }) async {
    sent.add(action);
    return view;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeService implements OnlineService {
  _FakeService(this.api);
  @override
  final ApiClient api;
  @override
  String? get playerId => 'p1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => appLocale.value = 'de');

  gc.GameState game({gc.Ruleset ruleset = gc.Ruleset.modern}) => gc.newGame(
    gc.GameSetup(
      humans: [
        for (final slot in [1, 5])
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
      ruleset: ruleset,
    ),
  );

  Map<String, dynamic> turnView(gc.GameState state) => {
    'id': 'ABCDE',
    'status': 'active',
    'your_turn': true,
    'your_slot': 1,
    'awaited_player_id': 'p1',
    'awaited_slot': 1,
    'players': [
      {
        'player_id': 'p1',
        'display_name': 'Anna',
        'dynasty_index': 1,
        'controlled_slots': [1],
      },
      {
        'player_id': 'p5',
        'display_name': 'Bernd',
        'dynasty_index': 5,
        'controlled_slots': [5],
      },
    ],
    'state': state.toJson(),
  };

  /// A screen with one button that opens [menu] for an online seat on
  /// slot 1 (Anna) — Bernd plays slot 5, the rest are computer realms.
  Future<(_FakeApi, GameController)> openMenu(
    WidgetTester tester,
    gc.GameState state,
    void Function(BuildContext, GameController) menu,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final api = _FakeApi(turnView(state));
    final controller = GameController(
      OnlineGameSession(
        api: api,
        matchId: 'ABCDE',
        playerId: 'p1',
        view: api.view,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => menu(context, controller),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return (api, controller);
  }

  group('U4 send money', () {
    Future<_FakeApi> pickBernd(WidgetTester tester) async {
      final state = game()..realm(1).treasury = 1000;
      final (api, _) = await openMenu(tester, state, showCommerceMenu);
      await tester.tap(find.text(tr('menus.sendMoney')));
      await tester.pumpAndSettle();
      // The one realm picker: Bernd's realm with arms, ruler and his name.
      expect(find.byType(RealmPickerList), findsOneWidget);
      final bernd = find.ancestor(
        of: find.text(realmName(5)),
        matching: find.byType(ListTile),
      );
      final ruler = state.person(state.realm(5).rulerId)!.name;
      expect(
        find.descendant(
          of: bernd,
          matching: find.text(
            '$ruler · ${tr('uxm.playerName', {'name': 'Bernd'})}',
          ),
        ),
        findsOneWidget,
      );
      final shield = tester.widget<RealmShield>(
        find.descendant(of: bernd, matching: find.byType(RealmShield)),
      );
      expect(shield.arms, RealmArms.of(5, state: state));
      // Computer realms name no player: exactly one in the list.
      expect(find.textContaining('Spieler: '), findsOneWidget);

      await tester.tap(find.text(realmName(5)));
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('the slider starts at 0 and nothing goes out unasked', (
      tester,
    ) async {
      final api = await pickBernd(tester);
      expect(
        find.text('${tr('menus.taler')} → ${realmName(5)}'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, '0'), findsOneWidget);
      final ok = find.byKey(const ValueKey('amount-confirm'));
      expect(tester.widget<FilledButton>(ok).onPressed, isNull);

      await tester.drag(find.byType(Slider), const Offset(200, 0));
      await tester.pumpAndSettle();
      await tester.tap(ok);
      await tester.pumpAndSettle();
      // Title = action + recipient; the summary names amount and player;
      // final online.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(tr('uxm.sendMoneyTitle', {'realm': realmName(5)})),
        findsOneWidget,
      );
      expect(
        find.textContaining(' T → ${realmName(5)} (Bernd)'),
        findsOneWidget,
      );
      expect(find.text(tr('menus.sendMoneyFinal')), findsOneWidget);
      await tester.tap(find.text(tr('cancel')));
      await tester.pumpAndSettle();
      expect(api.sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('confirming sends the chosen amount', (tester) async {
      final api = await pickBernd(tester);
      await tester.drag(find.byType(Slider), const Offset(200, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('amount-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.sent, hasLength(1));
      expect(api.sent.single['type'], gc.SendMoney.kind);
      expect(api.sent.single['targetSlot'], 5);
      expect(api.sent.single['amount'] as int, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('U5 recruit costs', () {
    for (final ruleset in gc.Ruleset.values) {
      // Redesign 2026-12-04: the menu row says "ab 5 T pro Mann", the
      // recruit sheet's class picker names each class's price.
      testWidgets('the recruit sheet names the class surcharges '
          '(${ruleset.name})', (tester) async {
        await openMenu(tester, game(ruleset: ruleset), showMilitaryMenu);
        expect(
          find.text(tr('uxm.recruitFrom', {'cost': gc.recruitCostPerMan})),
          findsOneWidget,
        );
        await tester.tap(find.text(tr('recruit')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('menus.capital')));
        await tester.pumpAndSettle();
        for (final cls in [
          gc.TroopClass.kavallerie,
          gc.TroopClass.artillerie,
        ]) {
          expect(find.text(troopClassName(cls)), findsOneWidget);
          expect(
            find.text(
              tr('uxm.perManPlus', {
                'cost': gc.recruitCostPerMan,
                'extra': gc.classSurcharge(cls),
              }),
            ),
            findsOneWidget,
          );
        }
        expect(find.text('5 T/Mann +500 T'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('U9 lobby', () {
    Future<void> showWaiting(WidgetTester tester, {int? seatCap}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      final view = <String, dynamic>{
        'id': 'ABCDE',
        'status': 'waiting',
        'your_turn': false,
        'your_slot': 1,
        'creator_id': 'p1',
        'seat_cap': ?seatCap,
        'players': [
          {'player_id': 'p1', 'display_name': 'Anna', 'dynasty_index': 1},
          {'player_id': 'p5', 'display_name': 'Bernd', 'dynasty_index': 5},
        ],
        'settings': const {'map_size': 'klein', 'realm_count': 6},
      };
      await tester.pumpWidget(
        MaterialApp(
          home: OnlineMatchScreen(
            service: _FakeService(_FakeApi(view)),
            matchId: 'ABCDE',
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the waiting room shows taken and total seats', (tester) async {
      await showWaiting(tester, seatCap: 6);
      expect(
        find.text(tr('online.waitingSeats', {'n': 2, 'max': 6})),
        findsOneWidget,
      );
      expect(find.text('Wartet auf Spieler (2/6 Plätze)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an older server without seat cap keeps the plain count', (
      tester,
    ) async {
      await showWaiting(tester);
      expect(find.text(tr('online.waitingJoined', {'n': 2})), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the war-start field names its allowed range', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: OnlineSetupScreen(mode: OnlineSetupMode.host)),
      );
      await tester.tap(find.text(tr('setup.advancedOptions')));
      await tester.pumpAndSettle();
      expect(
        find.text('1000–1100, Original: ${gc.defaultWarStartYear}'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('U13 similar colors', () {
    int argbOf(String name) => RealmPalette
        .setupChoices[RealmPalette.setupChoiceNames.indexOf(name)]
        .toARGB32();

    Future<void> showCard(
      WidgetTester tester, {
      required int? color,
      required Set<int> taken,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EmpireCard(
                name: TextEditingController(text: 'Anna'),
                nameLabel: 'Name',
                nameMaxLength: 20,
                dorf: TextEditingController(),
                gender: 0,
                onGenderChanged: (_) {},
                countrySlot: null,
                onCountryChanged: (_) {},
                color: color,
                onColorChanged: (_) {},
                takenColors: taken,
              ),
            ),
          ),
        ),
      );
    }

    test('purple and indigo count as similar, red and blue do not', () {
      expect(
        RealmPalette.looksSimilar(
          Color(argbOf('purple')),
          Color(argbOf('indigo')),
        ),
        isTrue,
      );
      expect(
        RealmPalette.looksSimilar(Color(argbOf('red')), Color(argbOf('blue'))),
        isFalse,
      );
    });

    testWidgets('a pick close to a taken color warns but stays allowed', (
      tester,
    ) async {
      await showCard(
        tester,
        color: argbOf('indigo'),
        taken: {argbOf('purple')},
      );
      expect(find.text(tr('setup.colorSimilar')), findsOneWidget);
      // Deep purple is close to the taken purple too: marked, not blocked.
      final deepPurple = tr('game.color.deepPurple');
      expect(
        find.bySemanticsLabel(
          tr('setup.colorSimilarLabel', {'color': deepPurple}),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a distinct pick shows no warning', (tester) async {
      await showCard(tester, color: argbOf('red'), taken: {argbOf('purple')});
      expect(find.text(tr('setup.colorSimilar')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
