import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/menus.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_feedback_');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  void german() {
    final before = appLocale.value;
    addTearDown(() => appLocale.value = before);
    appLocale.value = 'de';
  }

  Future<GameController> soloGame() async {
    final session = await LocalGameSession.create(
      slotName: 'Test',
      setup: GameSetup(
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
      ),
      saves: SaveService(tmp),
    );
    return GameController(session)..confirmHandoff();
  }

  RecruitTroops recruit(GameController c) {
    final realm = c.currentRealm;
    // Odd-sized so the quartering hands out leftovers by RNG.
    final free = realm.troopCapacity - realm.armySize;
    expect(free, greaterThan(1), reason: 'test needs free quarters');
    return RecruitTroops(
      slot: c.currentSlot,
      men: free.isOdd ? free : free - 1,
      troopClass: TroopClass.infanterie,
      name: 'Infanterie 1',
      x: realm.capitalX,
      y: realm.capitalY,
    );
  }

  test('recruiting is undoable and replays identically after undo', () async {
    german();
    final controller = await soloGame();
    final messages = <String>[];
    controller.onFeedback = messages.add;
    expect(controller.canUndo, isFalse);

    await controller.applyUndoable(recruit(controller));
    final first = jsonEncode(controller.state.toJson());
    expect(controller.canUndo, isTrue);
    expect(messages.last, startsWith('Truppe „Infanterie 1“ gebildet · −'));

    controller.undo();
    expect(messages.last, 'Rückgängig: Truppe „Infanterie 1“ gebildet');
    expect(controller.currentRealm.troops, isEmpty);

    // The snapshot carries the rngSeed — the quartering roll repeats
    // exactly, so undo can never be used to re-roll.
    await controller.applyUndoable(recruit(controller));
    expect(jsonEncode(controller.state.toJson()), first);
  });

  test('the greyed undo button names its reason', () async {
    german();
    final controller = await soloGame();
    expect(controller.undoUnavailableReason, tr('game.undoNothing'));
    // A spy mission rolls its outcome — irreversible.
    final target = controller.state.realms
        .firstWhere((r) => r.slot != controller.currentSlot && !r.isVacant)
        .slot;
    await controller.applyIrreversible(
      SpyMission(
        slot: controller.currentSlot,
        targetSlot: target,
        agents: 1,
        spyKind: SpyKind.economy,
      ),
    );
    expect(controller.canUndo, isFalse);
    expect(controller.undoUnavailableReason, tr('game.undoIrreversible'));
  });

  test('tax preview shows the yearly range and popularity effect', () async {
    german();
    final controller = await soloGame();
    final state = controller.state;
    final realm = controller.currentRealm;
    realm.hungerYears = 0;
    final pop = realm.population;
    final range = taxRange(pop, 120);
    expect(range.min, pop * 120 ~/ 100);
    expect(range.max, (2 * pop - 1) * 120 ~/ 100);
    final delta = taxRatePopularityDelta(state, realm, 120);
    expect(delta, -(20 ~/ taxPopularityHighStep));
    expect(
      taxPreview(state, realm, 120),
      '≈ ${range.min}–${range.max} T Steuern im Jahr\n'
      'Beliebtheit −${-delta} im Jahr',
    );
    expect(taxPreview(state, realm, 100), endsWith('Beliebtheit ±0 im Jahr'));
    realm.hungerYears = 1;
    expect(
      taxPreview(state, realm, 100),
      contains('weniger, solange dein Volk hungert'),
    );

    // War-weary: low taxes buy no goodwill.
    realm.recentWars = 1;
    expect(
      taxPreview(state, realm, 50),
      endsWith('Beliebtheit ±0 im Jahr (im Krieg kein Bonus)'),
    );
  });

  test('default troop names count up per realm', () async {
    final controller = await soloGame();
    final realm = controller.currentRealm;
    expect(defaultTroopName(realm, 'Infanterie'), 'Infanterie 1');
    realm.troops.add(
      Troop(
        id: 99,
        name: 'Infanterie 1',
        men: 10,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY,
      ),
    );
    expect(defaultTroopName(realm, 'Infanterie'), 'Infanterie 2');
    expect(defaultTroopName(realm, 'Kavallerie'), 'Kavallerie 1');
  });

  testWidgets('the spy slider starts at one agent', (tester) async {
    german();
    late GameController controller;
    await tester.runAsync(() async => controller = await soloGame());
    controller.currentRealm.treasury = 5000;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showEspionageMenu(context, controller),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('menus.spyEconomy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    expect(find.text(tr('menus.confirmSpies', {'n': 1})), findsOneWidget);
  });

  // Design 2026-12-04: every amount sheet has −/+, a number field, the
  // 0/max bounds, quick picks and a confirm button naming verb and amount.
  testWidgets('the amount sheet steps, picks and clamps', (tester) async {
    german();
    late GameController controller;
    await tester.runAsync(() async => controller = await soloGame());
    controller.currentRealm.treasury = 5000;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showEspionageMenu(context, controller),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('menus.spyEconomy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    String confirm() => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('amount-confirm')),
            matching: find.byType(Text),
          ),
        )
        .data!;

    expect(confirm(), tr('menus.confirmSpies', {'n': 1}));
    await tester.tap(find.byTooltip(tr('menus.amountMore')));
    await tester.pumpAndSettle();
    expect(confirm(), tr('menus.confirmSpies', {'n': 2}));

    // Max = what the treasury pays (engine cap 30); "Alles" jumps there,
    // typing past it clamps.
    final max = math.min(30, 5000 ~/ economySpyCost);
    expect(find.text('$max'), findsOneWidget, reason: 'max label');
    await tester.tap(find.text(tr('menus.amountAll')));
    await tester.pumpAndSettle();
    expect(confirm(), tr('menus.confirmSpies', {'n': max}));
    await tester.enterText(find.byType(TextField), '500');
    await tester.pumpAndSettle();
    expect(confirm(), tr('menus.confirmSpies', {'n': max}));
    await tester.enterText(find.byType(TextField), '7');
    await tester.pumpAndSettle();
    expect(confirm(), tr('menus.confirmSpies', {'n': 7}));
  });

  Future<void> openMenu(
    WidgetTester tester,
    GameController controller,
    void Function(BuildContext, GameController) menu,
  ) async {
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
  }

  // Design 2026-12-04: the Militär sheet lists the troops itself.
  testWidgets('the military menu shows the troops directly', (tester) async {
    german();
    late GameController controller;
    await tester.runAsync(() async => controller = await soloGame());
    final realm = controller.currentRealm;
    realm.troops.add(
      Troop(
        id: 77,
        name: 'Garde',
        men: 12,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY,
      ),
    );
    await openMenu(tester, controller, showMilitaryMenu);
    expect(
      find.text(tr('menus.troopTitle', {'name': 'Garde', 'men': 12})),
      findsOneWidget,
    );
  });

  // Design 2026-12-04: the Spionage sheet shows what the spies found.
  testWidgets('the espionage menu shows what you know', (tester) async {
    german();
    late GameController controller;
    await tester.runAsync(() async => controller = await soloGame());
    controller.currentRealm.intelReports.add(
      IntelReport(targetSlot: 2, year: 1000, values: {'unitCount': 3}),
    );
    await openMenu(tester, controller, showEspionageMenu);
    // Group header in small caps.
    expect(find.text(tr('menus.whatYouKnow').toUpperCase()), findsOneWidget);
    // Intel as a label | value list with the year in its head.
    expect(find.text(tr('uxm.intelUnits')), findsOneWidget);
    expect(find.text(tr('uxm.intelUnitsValue', {'n': 3})), findsOneWidget);
    expect(find.text(tr('uxm.intelAsOf', {'year': 1000})), findsOneWidget);
    // Every other realm is summed up once, as a hint on top.
    expect(find.textContaining('weißt du nichts'), findsOneWidget);
  });
}
