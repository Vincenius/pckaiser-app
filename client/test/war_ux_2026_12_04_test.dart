import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/campaign_sheet.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/menus.dart';

/// UX test round 2026-12-04: war, election and marriage texts and flows.
void main() {
  late Directory tmp;
  late SaveService saves;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_war_ux_');
    saves = SaveService(tmp);
  });

  tearDown(() async {
    appLocale.value = 'de';
    await tmp.delete(recursive: true);
  });

  Future<GameController> twoPlayerGame() async {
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
          HumanPlayerSetup(
            founderName: 'Berta',
            gender: 1,
            countrySlot: 5,
            dorfName: 'B',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 42,
      ),
      saves: saves,
    );
    return GameController(session);
  }

  /// Gives [to] the free tile next to [slot]'s land.
  void shareBorder(GameState state, int slot, int to) {
    final map = state.map;
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) {
          continue;
        }
        for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
          if (map.inBounds(x + dx, y + dy) &&
              map.ownerAt(x + dx, y + dy) == slot) {
            map.owner[map.index(x, y)] = to;
            state.realm(to).tileCount[Building.none]++;
            return;
          }
        }
      }
    }
    fail('no free border tile');
  }

  test('the bribe dialog never offers yourself or the rival', () async {
    final controller = await twoPlayerGame();
    final state = controller.state;
    final me = state.realm(1).rulerId!;
    final rival = state.realm(2).rulerId!;
    final elector = state.realm(3).rulerId!;
    state.activeElection = ActiveElection(
      office: Office.kaiser,
      finalistIds: [me, rival],
      electorIds: [me, rival, elector],
    );
    expect(bribeTargets(state, me, [me, rival, elector]), [elector]);
    expect(bribeTargets(state, me, [me, rival]), isEmpty);
  });

  test('the declare-war list shows non-neighbours greyed out', () async {
    final controller = await twoPlayerGame();
    final state = controller.state;
    state.year = 1010;
    final own = state.realm(1);
    own.troops.add(
      Troop(
        name: 'Heer',
        men: 50,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: false,
        x: own.capitalX,
        y: own.capitalY,
      ),
    );
    shareBorder(state, 1, 5);
    final targets = declareWarTargets(state, 1);
    final bySlot = {for (final (slot, why) in targets) slot: why};
    expect(bySlot[5], isNull, reason: 'a neighbour can be attacked');
    expect(bySlot.containsKey(1), isFalse, reason: 'never yourself');
    final far = [
      for (final (slot, why) in targets)
        if (!state.map.realmNeighbors(1).contains(slot)) why,
    ];
    expect(far, isNotEmpty);
    expect(far, everyElement(coreMessage('noSharedBorder')));
    // Open targets lead the list.
    final firstBlocked = targets.indexWhere((t) => t.$2 != null);
    expect(targets.skip(firstBlocked).every((t) => t.$2 != null), isTrue);
  });

  // Design 2026-12-04: "Feldzug planen" declares and answers the own war
  // plan in one sheet (target, who leads) instead of four dialogs.
  testWidgets('the campaign sheet declares war and answers the plan', (
    tester,
  ) async {
    appLocale.value = 'de';
    late GameController controller;
    await tester.runAsync(() async {
      controller = await twoPlayerGame();
    });
    controller.confirmHandoff();
    final state = controller.state;
    state.year = 1010;
    final own = state.realm(1);
    own.troops.add(
      Troop(
        name: 'Heer',
        men: 50,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: false,
        x: own.capitalX,
        y: own.capitalY,
      ),
    );
    shareBorder(state, 1, 5);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCampaignSheet(context, controller),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Nothing chosen yet: no declaring, no command section.
    final declare = find.byKey(const ValueKey('declare-war'));
    expect(tester.widget<FilledButton>(declare).onPressed, isNull);
    expect(find.text(tr('war.planCommand')), findsNothing);
    // Far realms are one folded line.
    expect(find.textContaining('ohne gemeinsame Grenze'), findsOneWidget);

    await tester.tap(find.text(realmName(5)));
    await tester.pumpAndSettle();
    expect(find.text(tr('war.planCommand')), findsOneWidget);
    await tester.tap(find.text(tr('war.planCommandAi')));
    await tester.pumpAndSettle();
    await tester.tap(declare);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    final war = controller.state.activeWar!;
    expect((war.attackerSlot, war.defenderSlot), (1, 5));
    expect(
      controller.state.pendingDecisions.where(
        (d) => d.type == 'warPlan' && d.decidingSlot == 1,
      ),
      isEmpty,
      reason: 'the sheet answered the plan',
    );
    expect(war.planAnsweredSlots, contains(1));
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('the war briefing announces a declaration, not an invasion', () {
    appLocale.value = 'de';
    for (final key in ['game.warBriefing', 'game.warBriefingClassic']) {
      final text = tr(key, {'attacker': 'Hessen'});
      expect(text, startsWith('Hessen hat dir den Krieg erklärt!'));
      expect(text, isNot(contains('eingefallen')));
    }
    expect(tr('game.warBriefing'), contains('Königssitz'));
    appLocale.value = 'en';
    final en = tr('game.warBriefing', {'attacker': 'Hesse'});
    expect(en, startsWith('Hesse has declared war on you!'));
    expect(en, contains('royal seat'));
  });

  test('hot-seat hands the device to a human whose realm fell', () async {
    final controller = await twoPlayerGame();
    controller.confirmHandoff();
    final state = controller.state;
    state.year = 1010;
    for (final slot in [1, 5]) {
      final realm = state.realm(slot);
      realm.troops.add(
        Troop(
          name: 'Heer$slot',
          men: 50,
          troopClass: TroopClass.infanterie,
          quality: TroopQuality.regular,
          garrisonCounted: false,
          x: realm.capitalX,
          y: realm.capitalY,
        ),
      );
    }
    shareBorder(state, 1, 5);
    await controller.applyIrreversible(DeclareWar(slot: 1, targetSlot: 5));
    for (final slot in [1, 5]) {
      final plan = controller.state.pendingDecisions.singleWhere(
        (d) => d.type == 'warPlan' && d.decidingSlot == slot,
      );
      await controller.resolveDecision(plan.id, slot, {'auto': false});
      if (controller.handoffPending) controller.confirmHandoff();
    }
    await controller.applyWarAction(WarPeaceWish(slot: 1, wantsPeace: true));
    await controller.endWarRound();
    controller.confirmHandoff();

    // The defender's land is gone by the time the war ends.
    final live = controller.state;
    final map = live.map;
    for (var i = 0; i < map.owner.length; i++) {
      if (map.owner[i] == 5) map.owner[i] = 1;
    }
    live.realm(5).tileCount.fillRange(0, live.realm(5).tileCount.length, 0);
    await controller.applyWarAction(WarPeaceWish(slot: 5, wantsPeace: true));
    await controller.endWarRound();

    expect(controller.state.activeWar, isNull);
    expect(controller.state.dynasty(5).status, DynastyStatus.ai);
    expect(controller.handoffPending, isTrue);
    expect(controller.handoffToSlot, 5, reason: 'the fallen player first');
    expect(controller.fallenSeat, 5);
    expect(controller.fallenSeatEvent?.type, 'realmOverrun');

    controller.confirmHandoff();
    controller.fallenSeatShown();
    expect(controller.fallenSeat, isNull);
    expect(controller.handoffPending, isTrue);
    expect(controller.handoffToSlot, 1, reason: 'then back to the attacker');
  });
}
