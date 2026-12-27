import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart' show realmName;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/menus.dart' show showMilitaryMenu;
import 'package:pckaiser/widgets/war_panel.dart';

/// A troop gift during the war preparation: the panel opens it, the dialog
/// offers it whole even without a free quarter, declining sends it back. Recruiting works with
/// every quarter taken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameController> controller(WidgetTester tester) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_gift_');
      session = await LocalGameSession.create(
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
          seed: 7,
        ),
        saves: SaveService(tmp),
      );
    });
    addTearDown(() => tmp.delete(recursive: true));
    final s = session.state;
    final realm = s.realm(1)..treasury = 5000;
    for (final t in realm.towns) {
      t.garrison = t.troopCapacity;
    }
    realm.troopCapacity = realm.towns.fold(0, (a, t) => a + t.troopCapacity);
    realm.troops.add(
      gc.Troop(
        name: 'Heer',
        men: realm.troopCapacity,
        troopClass: 0,
        quality: 1,
        garrisonCounted: true,
        x: realm.capitalX,
        y: realm.capitalY,
      ),
    );
    s.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      phase: gc.WarPhase.preparation,
      planAnsweredSlots: {1},
    );
    s.pendingDecisions.add(
      gc.PendingDecision(
        id: 'gift',
        type: 'troopTransfer',
        decidingSlot: 1,
        payload: {
          'sourceSlot': 3,
          'sourceTroop': gc.Troop(
            id: s.nextUnitId++,
            name: 'Hilfe',
            men: 68,
            troopClass: 1,
            quality: 4,
            garrisonCounted: true,
            x: 0,
            y: 0,
          ).toJson(),
        },
      ),
    );
    return GameController(session);
  }

  Future<BuildContext> host(WidgetTester tester, GameController c) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (context, _) => WarPanel(controller: c),
          ),
        ),
      ),
    );
    return tester.element(find.byType(WarPanel));
  }

  testWidgets('the panel opens the gift; declining removes it', (tester) async {
    final c = await controller(tester);
    await host(tester, c);
    await tester.tap(find.text(tr('war.troopGift')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        tr('dec.troopTransferBody', {
          'source': realmName(3),
          'name': 'Hilfe',
          'men': 68,
        }),
      ),
      findsOneWidget,
    );
    expect(find.text(tr('uxr.troopPlace')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text(tr('dec.decline')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(c.state.pendingDecisions.where((d) => d.id == 'gift'), isEmpty);
    expect(c.state.realm(1).troops, hasLength(1));
    expect(find.text(tr('war.troopGift')), findsNothing);
  });

  testWidgets('later leaves the gift open', (tester) async {
    final c = await controller(tester);
    await host(tester, c);
    await tester.tap(find.text(tr('war.troopGift')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('dec.later')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.state.pendingDecisions.where((d) => d.id == 'gift'), hasLength(1));
  });

  testWidgets('mobilizing recruits with full quarters', (tester) async {
    final c = await controller(tester);
    final context = await host(tester, c);
    showMilitaryMenu(context, c);
    await tester.pumpAndSettle();
    expect(find.text(tr('uxm.fieldCamp')), findsOneWidget);
    expect(find.text(tr('uxm.noQuarters')), findsNothing);
  });
}
