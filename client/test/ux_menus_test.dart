import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/event_feed.dart';
import 'package:pckaiser/widgets/family_tree.dart';
import 'package:pckaiser/widgets/menu_sheet.dart';
import 'package:pckaiser/widgets/menus.dart';

/// Redesign 2026-12-04, package D (action menus & sheets): grouped rows
/// with icons and values, final actions last and in vermilion, locked
/// rows that say why, amount sheets set against the treasury, and no
/// overflow on a phone with 200 % text.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_ux_menus_');
    final before = appLocale.value;
    appLocale.value = 'de';
    addTearDown(() => appLocale.value = before);
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  Future<GameController> soloGame(WidgetTester tester) async {
    late GameController controller;
    await tester.runAsync(() async {
      final session = await LocalGameSession.create(
        slotName: 'Test',
        setup: gc.GameSetup(
          humans: [
            gc.HumanPlayerSetup(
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
      controller = GameController(session)..confirmHandoff();
    });
    return controller;
  }

  /// A phone (390×844) with [textScale] and a button that opens [menu].
  Future<void> openMenu(
    WidgetTester tester,
    GameController controller,
    void Function(BuildContext, GameController) menu, {
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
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

  Text textOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text));

  group('Handel', () {
    testWidgets('groups, icons and the expected proceeds', (tester) async {
      final c = await soloGame(tester);
      final realm = c.currentRealm;
      realm.grainHarvest = 420;
      realm.soldGrainThisTurn = false;
      await openMenu(tester, c, showCommerceMenu);

      for (final group in ['uxm.groupIncome', 'uxm.groupMarket']) {
        expect(find.text(tr(group).toUpperCase()), findsOneWidget);
      }
      // Every row leads with an icon.
      final sell = find.ancestor(
        of: find.text(tr('sellGrain')),
        matching: find.byType(ListTile),
      );
      expect(tester.widget<ListTile>(sell).leading, isNotNull);
      // Surplus × market price as the trailing value.
      final proceeds = (420 * c.visibleState.grainPrice).round();
      expect(
        find.descendant(
          of: sell,
          matching: find.text(tr('uxm.upTo', {'amount': proceeds})),
        ),
        findsOneWidget,
      );
    });

    testWidgets('final actions sit last, in vermilion', (tester) async {
      final c = await soloGame(tester);
      await openMenu(tester, c, showCommerceMenu);
      final title = tr('menus.transferTiles');
      if (find.text(title).evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text(title),
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      expect(find.byType(MenuFinalDivider), findsOneWidget);
      expect(textOf(tester, title).style?.color, PkColors.standard.zinnober);
      // Below the divider: nothing everyday follows the final group.
      final dividerY = tester.getTopLeft(find.byType(MenuFinalDivider)).dy;
      expect(tester.getTopLeft(find.text(title)).dy, greaterThan(dividerY));
      expect(
        tester.getTopLeft(find.text(tr('menus.sendMoney'))).dy,
        lessThan(dividerY),
      );
    });

    testWidgets('a locked row names the reason and explains on tap', (
      tester,
    ) async {
      final c = await soloGame(tester);
      expect(c.currentRealm.tileCount[gc.Building.hafen], 0);
      await openMenu(tester, c, showCommerceMenu);
      final reason = tr('uxm.needHarbor');
      expect(find.text(reason), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      await tester.tap(find.text(tr('investShips')));
      await tester.pump();
      // No amount sheet; the reason comes as a notice instead.
      expect(find.byType(Slider), findsNothing);
      expect(find.text(reason), findsNWidgets(2));
    });
  });

  group('amount sheet', () {
    testWidgets('result against the treasury, exact chips, verb button', (
      tester,
    ) async {
      final c = await soloGame(tester);
      final realm = c.currentRealm;
      realm.treasury = 5000;
      await openMenu(tester, c, showEspionageMenu);
      await tester.tap(find.text(tr('menus.spyEconomy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();

      // One agent: cost set against the treasury.
      expect(
        find.text(
          tr('uxm.costOf', {'cost': gc.economySpyCost, 'treasury': 5000}),
        ),
        findsOneWidget,
      );
      ChoiceChip chip(String label) => tester.widget<ChoiceChip>(
        find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
      );
      // 1 is no quick-pick share: no chip marked.
      expect(chip('25 %').selected, isFalse);
      expect(chip(tr('menus.amountAll')).selected, isFalse);
      await tester.tap(find.text(tr('menus.amountAll')));
      await tester.pumpAndSettle();
      expect(chip(tr('menus.amountAll')).selected, isTrue);
      // One step off the share: the chip lets go.
      await tester.tap(find.byTooltip(tr('menus.amountLess')));
      await tester.pumpAndSettle();
      expect(chip(tr('menus.amountAll')).selected, isFalse);
      expect(find.text(tr('menus.confirmSpies', {'n': 24})), findsOneWidget);
    });

    testWidgets('zero asks for an amount instead of a grey verb', (
      tester,
    ) async {
      final c = await soloGame(tester);
      c.currentRealm.treasury = 1000;
      await openMenu(tester, c, showCommerceMenu);
      await tester.tap(find.text(tr('menus.sendMoney')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      final ok = find.byKey(const ValueKey('amount-confirm'));
      expect(tester.widget<FilledButton>(ok).onPressed, isNull);
      expect(
        find.descendant(of: ok, matching: find.text(tr('uxm.chooseAmount'))),
        findsOneWidget,
      );
    });
  });

  testWidgets('troop sheet: disband last, vermilion, confirmed as final', (
    tester,
  ) async {
    final c = await soloGame(tester);
    final realm = c.currentRealm;
    realm.troops.add(
      gc.Troop(
        id: 77,
        name: 'Garde',
        men: 12,
        troopClass: gc.TroopClass.infanterie,
        quality: gc.TroopQuality.regular,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY,
      ),
    );
    await openMenu(
      tester,
      c,
      (context, controller) =>
          showTroopActions(context, controller, realm.troops.length - 1),
    );
    // The head (name) is outside the scrolling rows.
    expect(
      find.ancestor(of: find.text('Garde'), matching: find.byType(ListView)),
      findsNothing,
    );
    final disband = tr('menus.disbandTroop');
    await tester.scrollUntilVisible(
      find.text(disband),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(textOf(tester, disband).style?.color, PkColors.standard.zinnober);
    expect(
      tester.getTopLeft(find.text(disband)).dy,
      greaterThan(tester.getTopLeft(find.byType(MenuFinalDivider)).dy),
    );
    await tester.tap(find.text(disband));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(tr('uxm.disbandConfirm')), findsOneWidget);
    expect(find.text('OK'), findsNothing);
    await tester.tap(find.text(tr('cancel')));
    await tester.pumpAndSettle();
    expect(realm.troops.any((t) => t.name == 'Garde'), isTrue);
  });

  testWidgets('Info: figures grid, no version entry', (tester) async {
    final c = await soloGame(tester);
    await openMenu(tester, c, showInfoMenu);
    expect(find.byType(RealmFigures), findsOneWidget);
    expect(find.text(tr('treasury')), findsOneWidget);
    expect(find.textContaining('Version'), findsNothing);
  });

  testWidgets('Info: working fields and war weariness', (tester) async {
    final c = await soloGame(tester);
    final realm = c.currentRealm;
    final map = c.state.map;
    final own = [
      for (var i = 0; i < map.owner.length; i++)
        if (map.owner[i] == realm.slot &&
            map.building[i] == gc.Building.kornfeld)
          i,
    ];
    final grain = realm.tileCount[gc.Building.kornfeld];
    final pasture = realm.tileCount[gc.Building.weide];
    expect(own, isNotEmpty);

    await openMenu(tester, c, showInfoMenu);
    expect(find.text('$grain / $pasture'), findsOneWidget);
    expect(find.textContaining('Kriegsmüdigkeit'), findsNothing);
    Navigator.of(tester.element(find.byType(RealmFigures))).pop();
    await tester.pumpAndSettle();

    map.devastatedUntil[own.first] = c.state.year + 2;
    realm.recentWars = 2;
    await openMenu(tester, c, showInfoMenu, textScale: 2);
    expect(find.text('${grain - 1} / $pasture (1 verwüstet)'), findsOneWidget);
    expect(find.text('Kriegsmüdigkeit 2'), findsOneWidget);
    expect(find.textContaining('nur bis 80'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chronicle filters wrap and explain an empty list', (
    tester,
  ) async {
    final c = await soloGame(tester);
    await openMenu(tester, c, (context, controller) {
      showEventFeed(context, controller);
    });
    expect(
      find.ancestor(
        of: find.text(tr('uxm.filterAll')),
        matching: find.byType(Wrap),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(tr('uxm.filterWars')));
    await tester.pumpAndSettle();
    expect(find.text(tr('uxm.feedEmptyWars')), findsOneWidget);
  });

  testWidgets('family tree: cards grow with text, "Zu mir" is there', (
    tester,
  ) async {
    final c = await soloGame(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(body: FamilyTreeView(state: c.state, slot: 1)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip(tr('uxm.toMe')), findsOneWidget);
    expect(buildFamilyTree(c.state, 1).cardHeight, 72);
  });

  // Review 2026-12-06: every realm starts on a Burg, which alone unlocked
  // "Königssitz verlegen" — the map pick then offered only the current
  // seat, which the engine rejects. Mid-war the engine refuses as well.
  testWidgets('a foreign house hides a pending proposal (2026-12-06)', (
    tester,
  ) async {
    final c = await soloGame(tester);
    final state = c.state;
    final p = state.persons.values.firstWhere(
      (p) => p.dynasty != 1 && p.spouseId == null && p.age >= 14,
    );
    state.pendingDecisions.add(
      gc.PendingDecision(
        id: 'marriage-test',
        type: 'marriageConsent',
        decidingSlot: p.dynasty,
        payload: {'proposerId': -1, 'targetId': p.id},
      ),
    );
    expect(marriageableChip(state, p, own: false), isTrue);
    expect(marriageableChip(state, p, own: true), isFalse);
  });

  group('Königssitz verlegen', () {
    Finder relocateRow() => find.ancestor(
      of: find.text(tr('menus.relocateSeat')),
      matching: find.byType(ListTile),
    );

    testWidgets('locked while the current seat is the only seat tile', (
      tester,
    ) async {
      final c = await soloGame(tester);
      c.currentRealm.treasury = 40000;
      expect(relocationTargets(c.state, 1), isEmpty);
      await openMenu(tester, c, showMiscMenu);
      expect(
        find.descendant(
          of: relocateRow(),
          matching: find.text(tr('menus.needSeatBuilding')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a second seat tile unlocks it, without the current one', (
      tester,
    ) async {
      final c = await soloGame(tester);
      final state = c.state;
      final realm = c.currentRealm;
      realm.treasury = 40000;
      final map = state.map;
      final seat = map.index(realm.capitalX, realm.capitalY);
      final other = [
        for (var i = 0; i < map.owner.length; i++)
          if (i != seat && map.owner[i] == 1) i,
      ].first;
      map.building[other] = gc.Building.burg;
      expect(relocationTargets(state, 1), {other});
      await openMenu(tester, c, showMiscMenu);
      expect(
        find.descendant(
          of: relocateRow(),
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsNothing,
      );
    });

    testWidgets('locked mid-war', (tester) async {
      final c = await soloGame(tester);
      final state = c.state;
      final realm = c.currentRealm;
      realm.treasury = 40000;
      final map = state.map;
      final seat = map.index(realm.capitalX, realm.capitalY);
      final other = [
        for (var i = 0; i < map.owner.length; i++)
          if (i != seat && map.owner[i] == 1) i,
      ].first;
      map.building[other] = gc.Building.burg;
      state.activeWar = gc.ActiveWar(attackerSlot: 2, defenderSlot: 1);
      await openMenu(tester, c, showMiscMenu);
      expect(
        find.descendant(
          of: relocateRow(),
          matching: find.text(tr('menus.notMidWar')),
        ),
        findsOneWidget,
      );
    });
  });

  // Review 2026-12-06: MoveTroop is a mobilization action — the engine
  // refuses it once the war rounds run, so the row says so up front.
  testWidgets('troop sheet: moving is locked during the war rounds', (
    tester,
  ) async {
    final c = await soloGame(tester);
    final realm = c.currentRealm;
    realm.troops.add(
      gc.Troop(
        id: 78,
        name: 'Garde',
        men: 12,
        troopClass: gc.TroopClass.infanterie,
        quality: gc.TroopQuality.regular,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY,
      ),
    );
    c.state.activeWar = gc.ActiveWar(attackerSlot: 2, defenderSlot: 1);
    await openMenu(
      tester,
      c,
      (context, controller) =>
          showTroopActions(context, controller, realm.troops.length - 1),
    );
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text(tr('menus.moveTroop')),
          matching: find.byType(ListTile),
        ),
        matching: find.text(tr('menus.notMidWar')),
      ),
      findsOneWidget,
    );
  });

  // Every action sheet at 390×844 with 200 % text: no overflow.
  group('no overflow with large text', () {
    final menus = <String, void Function(BuildContext, GameController)>{
      'Handel': showCommerceMenu,
      'Militär': showMilitaryMenu,
      'Spionage': showEspionageMenu,
      'Dynastie': showMiscMenu,
      'Info': showInfoMenu,
    };
    for (final MapEntry(key: name, value: menu) in menus.entries) {
      testWidgets(name, (tester) async {
        final c = await soloGame(tester);
        c.currentRealm.intelReports.add(
          gc.IntelReport(
            targetSlot: 2,
            year: 1000,
            values: {'treasury': 5300, 'grainStock': 708, 'unitCount': 2},
          ),
        );
        await openMenu(tester, c, menu, textScale: 2);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Ausheben', (tester) async {
      final c = await soloGame(tester);
      c.currentRealm.treasury = 40000;
      await openMenu(tester, c, showMilitaryMenu, textScale: 2);
      await tester.tap(find.text(tr('recruit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('menus.capital')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Order: title → class → amount → name.
      final classY = tester.getTopLeft(find.byType(SegmentedButton<int>)).dy;
      final sliderY = tester.getTopLeft(find.byType(Slider)).dy;
      final nameY = tester
          .getTopLeft(
            find.widgetWithText(TextField, tr('menus.troopNameLabel')),
          )
          .dy;
      expect(classY, lessThan(sliderY));
      expect(sliderY, lessThan(nameY));
      expect(find.textContaining(' T von 40000 T'), findsOneWidget);
    });

    testWidgets('Truppe', (tester) async {
      final c = await soloGame(tester);
      final realm = c.currentRealm;
      realm.troops.add(
        gc.Troop(
          id: 78,
          name: 'Leibgarde der Königin',
          men: 120,
          troopClass: gc.TroopClass.kavallerie,
          quality: gc.TroopQuality.regular,
          garrisonCounted: true,
          x: realm.capitalX,
          y: realm.capitalY,
        ),
      );
      await openMenu(
        tester,
        c,
        (context, controller) =>
            showTroopActions(context, controller, realm.troops.length - 1),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dynastien', (tester) async {
      final c = await soloGame(tester);
      c.currentRealm.intelReports.add(
        gc.IntelReport(
          targetSlot: 2,
          year: 1000,
          values: {'treasury': 5300, 'population': 1200},
        ),
      );
      await openMenu(tester, c, showInfoMenu, textScale: 2);
      await tester.scrollUntilVisible(
        find.text(tr('menus.dynasties')),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('menus.dynasties')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // "Nothing known" is said once on top, rows show "—".
      expect(find.text(tr('uxm.intelHint')), findsOneWidget);
      expect(find.textContaining('keine Informationen'), findsNothing);
    });
  });
}
