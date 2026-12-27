import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/drama_memory.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/event_feed.dart';

/// Recap, popups and titles after the online test of 2026-12-04: one
/// record of shown popups (O5), offices in the ruler's name (O6), places
/// instead of coordinates (O13), the answer to an own proposal (U1).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  gc.GameEvent ev(
    gc.GameState s,
    int slot,
    String type,
    Map<String, dynamic> payload,
  ) => gc.GameEvent(
    year: s.year,
    slot: slot,
    type: type,
    visibility: gc.EventVisibility.public,
    payload: payload,
  );

  Future<LocalGameSession> session(WidgetTester tester) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_recap_');
      session = await LocalGameSession.create(
        slotName: 'Test',
        setup: gc.GameSetup(
          humans: [
            for (final (name, slot) in [('Anna', 1), ('Bert', 2)])
              gc.HumanPlayerSetup(
                founderName: name,
                gender: 0,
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
    final s = session.state;
    s.events.clear();
    s.recapBaselines[1] = s.prunedEventCount;
    return session;
  }

  /// Shows the turn start of slot 1 (the report stays open: since
  /// 2026-12-04 it carries the drama instead of popups after it).
  Future<void> turnStart(WidgetTester tester, GameController controller) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
    showRecapAndDecisions(context, controller, 1);
    await tester.pumpAndSettle();
  }

  testWidgets('O5: a coronation already shown on the overview stays quiet', (
    tester,
  ) async {
    final local = await session(tester);
    final crowned = ev(local.state, 3, 'crowned', {
      'office': 'kaiser',
      'name': 'Otto',
    });
    local.state.events.add(crowned);
    final controller = GameController(local);
    controller.dramaMemory.markEvents(controller.state, 1, [crowned]);
    await turnStart(tester, controller);
    expect(find.textContaining('Ein neuer'), findsNothing);
  });

  testWidgets('O5: an unseen coronation shows once in the turn report', (
    tester,
  ) async {
    final local = await session(tester);
    local.state.events.add(
      ev(local.state, 3, 'crowned', {
        'office': 'kaiser',
        'name': 'Otto',
        'votes': 3,
        'votesAgainst': 2,
      }),
    );
    final controller = GameController(local);
    await turnStart(tester, controller);
    expect(find.textContaining('Ein neuer'), findsOneWidget);
    expect(find.textContaining('Stimmen: 3 zu 2'), findsOneWidget);
    final pos = local.state.prunedEventCount;
    expect(controller.dramaMemory.isShown(1, pos), isTrue);
  });

  testWidgets('U1: the answer to the own proposal is in the report', (
    tester,
  ) async {
    final local = await session(tester);
    local.state.events.add(
      ev(local.state, 1, 'wedding', {
        'a': 'Anna',
        'b': 'Bert',
        'consented': true,
      }),
    );
    await turnStart(tester, GameController(local));
    expect(find.text(tr('ev.dramaProposalAcceptedTitle')), findsOneWidget);
  });

  // Design 2026-12-04: a proposal is answered inside the report, and
  // the drama no longer follows as a popup after it.
  testWidgets('a marriage proposal is answered in the report', (tester) async {
    final local = await session(tester);
    final state = local.state;
    state.pendingDecisions.add(
      gc.PendingDecision(
        id: 'm1',
        type: 'marriageConsent',
        decidingSlot: 1,
        payload: {
          'proposerId': state.realm(3).rulerId,
          'targetId': state.realm(1).rulerId,
        },
      ),
    );
    final controller = GameController(local);
    await turnStart(tester, controller);
    expect(
      find.text(tr('uxr.marriageTitle', {'realm': realmName(3)})),
      findsOneWidget,
    );
    await tester.tap(find.text(tr('dec.decline')));
    // The answer goes through the session (real I/O for the save).
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(
      find.text(tr('uxr.marriageDeclined', {'realm': realmName(3)})),
      findsOneWidget,
    );
    expect(
      controller.state.pendingDecisions.where((d) => d.id == 'm1'),
      isEmpty,
    );
    // Closing the report asks nothing more.
    await tester.tap(find.text(tr('uxr.toTurn')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('O6: the turn report greets the Kaiser by office', (
    tester,
  ) async {
    final local = await session(tester);
    final s = local.state;
    s.kaiserId = s.realm(1).rulerId;
    s.events.add(ev(s, 1, 'turnUpkeep', {'tax': 10}));
    final controller = GameController(local);
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
    showRecapAndDecisions(context, controller, 1);
    await tester.pumpAndSettle();
    expect(find.textContaining('Kaiser Anna, Ihr seid am Zug'), findsOneWidget);
  });

  test('O6: offices in the ruler label', () {
    expect(
      rulerLabel(titleClass: 1, name: 'Bernd', personId: 4, kaiserId: 4),
      'Kaiser Bernd',
    );
    expect(
      rulerLabel(
        titleClass: 1,
        name: 'Konrad',
        personId: 3,
        kaiserId: 4,
        electorIds: const [3],
      ),
      'Ritter Konrad, Kurfürst',
    );
    expect(
      rulerLabel(titleClass: 13, name: 'Anna', personId: 1, kaiserId: 1),
      'Kaiserin Anna',
    );
    expect(
      rulerLabel(titleClass: 1, name: 'Willi', personId: 9),
      'Ritter Willi',
    );
  });

  testWidgets('O13: the feed names places, not coordinates', (tester) async {
    final s = (await session(tester)).state;
    final town = s.realm(1).towns.first;
    final built = ev(s, 1, 'buildingBuilt', {
      'x': town.x,
      'y': town.y,
      'building': s.map.buildingAt(town.x, town.y),
    });
    final line = describeEvent(built, state: s);
    expect(line, isNot(contains('(${town.x + 1}, ')));
    expect(line, contains(town.name));
    // Without a state the coordinates stay the fallback.
    expect(describeEvent(built), contains('(${town.x + 1}, '));
  });

  test('O5: the record is shared by every screen of a match', () {
    DramaMemory.forMatch('M1').markShown(2, [17]);
    expect(DramaMemory.forMatch('M1').isShown(2, 17), isTrue);
    expect(DramaMemory.forMatch('M1').isShown(2, 18), isFalse);
    expect(DramaMemory.forMatch('M2').isShown(2, 17), isFalse);
    DramaMemory.forMatch('M1').markShown(2, const [], floor: 30);
    expect(DramaMemory.forMatch('M1').isShown(2, 29), isTrue);
  });
}
