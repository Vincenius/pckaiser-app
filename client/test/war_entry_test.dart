import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/turn_report.dart';

/// A combatant entering the game for their war must not get the turn-start
/// report (user report 2026-12-03): it is not their turn.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameController> enter(
    WidgetTester tester,
    gc.ActiveWar? war, {
    bool owesPlan = false,
  }) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_warentry_');
      session = await LocalGameSession.create(
        slotName: 'Test',
        setup: gc.GameSetup(
          humans: [
            for (final (name, slot) in [('Anna', 1), ('Bert', 2)])
              gc.HumanPlayerSetup(
                founderName: name,
                gender: 1,
                countrySlot: slot,
                dorfName: name,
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
    session.state.activeWar = war;
    if (owesPlan) {
      session.state.pendingDecisions.add(
        gc.PendingDecision(
          id: 'warplan-2',
          type: 'warPlan',
          decidingSlot: 2,
          payload: {'attackerSlot': 1, 'defenderSlot': 2, 'role': 'defender'},
        ),
      );
    }
    final controller = GameController(session);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    showRecapAndDecisions(context, controller, 2);
    await tester.pumpAndSettle();
    return controller;
  }

  gc.ActiveWar war(gc.WarPhase phase) => gc.ActiveWar(
    attackerSlot: 1,
    defenderSlot: 2,
    phase: phase,
    winnerSlot: phase == gc.WarPhase.settlement ? 2 : null,
  );

  final turnReport = find.byType(TurnReportView);

  testWidgets('preparation: the war plan prompt comes first', (tester) async {
    final controller = await enter(
      tester,
      war(gc.WarPhase.preparation),
      owesPlan: true,
    );
    expect(turnReport, findsNothing);
    // "Wer führt dein Heer?" with one option per answer (design 2026-12-04).
    expect(find.text(tr('uxw.commandTitle')), findsOneWidget);

    await tester.tap(find.text(tr('dec.warPlanLater')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(
      controller.state.recapBaselines[2] ?? 0,
      0,
      reason: 'the news waits for the own turn',
    );
  });

  testWidgets('rounds: no turn report', (tester) async {
    await enter(tester, war(gc.WarPhase.rounds));
    expect(turnReport, findsNothing);
  });

  testWidgets('settlement: straight to the map', (tester) async {
    await enter(tester, war(gc.WarPhase.settlement));
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('peace: the turn report still opens', (tester) async {
    await enter(tester, null);
    expect(turnReport, findsOneWidget);
  });

  testWidgets('a foreign war does not hide the turn report', (tester) async {
    await enter(
      tester,
      gc.ActiveWar(
        attackerSlot: 3,
        defenderSlot: 4,
        phase: gc.WarPhase.preparation,
      ),
    );
    expect(turnReport, findsOneWidget);
  });
}
