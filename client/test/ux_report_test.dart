import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/decision_cards.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/turn_report.dart';
import 'package:pckaiser/widgets/war_report.dart';

/// Turn report and decisions after the design review of 2026-12-04
/// (mockup M02): parchment page, deadlines first, decisions as cards
/// asked once, the ledger as a table, one footer button that is never
/// dead.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  gc.GameEvent ev(
    gc.GameState s,
    int slot,
    String type,
    Map<String, dynamic> payload, {
    int? year,
  }) => gc.GameEvent(
    year: year ?? s.year,
    slot: slot,
    type: type,
    visibility: gc.EventVisibility.public,
    payload: payload,
  );

  Future<LocalGameSession> session(WidgetTester tester) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_uxr_');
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
    final s = session.state;
    s.events.clear();
    s.recapBaselines[1] = s.prunedEventCount;
    return session;
  }

  /// A phone (390 × 844) with doubled text unless [size] says otherwise.
  Future<BuildContext> host(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 2,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    return context;
  }

  /// Lets an answer pass through the session (real file I/O for the save).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  gc.PendingDecision proposal(gc.GameState s, {int? targetId}) =>
      gc.PendingDecision(
        id: 'm1',
        type: 'marriageConsent',
        decidingSlot: 1,
        payload: {
          'proposerId': s.realm(3).rulerId,
          'targetId': targetId ?? s.realm(1).rulerId,
        },
      );

  gc.PendingDecision newborn(gc.GameState s) {
    final child = gc.Person(
      id: s.nextPersonId++,
      name: 'Otto',
      age: 0,
      dynasty: 1,
      gender: 0,
    );
    s.persons[child.id] = child;
    s.dynasty(1).memberIds.add(child.id);
    return gc.PendingDecision(
      id: 'c1',
      type: 'childName',
      decidingSlot: 1,
      payload: {
        'childId': child.id,
        'suggestedName': 'Otto',
        'parent': 'Anna',
        'gender': 0,
      },
    );
  }

  testWidgets('phone, large text: deadlines first, decisions in cards, '
      'one footer button, nothing asked twice', (tester) async {
    final local = await session(tester);
    final s = local.state;
    s.pendingDecisions.addAll([proposal(s), newborn(s)]);
    s.events.addAll([
      ev(s, 1, 'debtWarning', {'debt': 900, 'turnsLeft': 2}),
      ev(s, 1, 'townFounded', {'name': 'Neudorf'}),
      ev(s, 2, 'newKurfuerst', {'name': 'Günther'}),
      ev(s, 1, 'turnUpkeep', {'tax': 50, 'foodStock': 100, 'foodNeed': 400}),
    ]);
    final controller = GameController(local);
    final context = await host(tester);
    var done = false;
    showRecapAndDecisions(context, controller, 1).then((_) => done = true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Full screen on a phone, the deadline in the first card.
    final dialog = tester.getSize(find.byType(Dialog));
    expect(dialog.width, 390);
    final attention = tester.getTopLeft(
      find.byKey(const ValueKey('report-attention')),
    );
    final decide = tester.getTopLeft(find.text(tr('uxr.toDecide', {'n': 2})));
    expect(attention.dy, lessThan(decide.dy));
    expect(
      find.textContaining('Noch 2 Züge bis zum Staatsbankrott'),
      findsOneWidget,
    );

    // The real name, never "?".
    final target = s.person(s.realm(1).rulerId)!.name;
    expect(
      find.textContaining('hält um die Hand von $target an.'),
      findsOneWidget,
    );
    expect(find.textContaining('von ?'), findsNothing);

    // Open decisions hold the report: the button says so and stays.
    final open = find.text(tr('uxr.decisionsOpen', {'n': 2}));
    expect(open, findsOneWidget);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.byType(TurnReportView), findsOneWidget);

    await tester.ensureVisible(find.text(tr('dec.accept')));
    await tester.tap(find.text(tr('dec.accept')));
    await settle(tester);
    expect(
      find.text(tr('uxr.marriageAccepted', {'realm': realmName(3)})),
      findsOneWidget,
    );
    expect(find.text(tr('uxr.decisionsOpen', {'n': 1})), findsOneWidget);

    await tester.ensureVisible(find.text(tr('uxr.childNameGive')));
    await tester.enterText(find.byType(TextField), 'Konrad');
    await tester.pump();
    await tester.ensureVisible(find.text(tr('uxr.childNameGive')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('uxr.childNameGive')));
    await settle(tester);

    expect(
      find.text(tr('uxr.childNamedBoy', {'name': 'Konrad'})),
      findsOneWidget,
    );
    expect(controller.state.pendingDecisions, isEmpty);

    // The logs open from their counted heads, still without overflow.
    for (final head in [
      tr('uxr.ownNews', {'n': 1}),
      // Slot 2 is the other human seat (2026-12-06).
      tr('uxr.playerNews', {'n': 1}),
    ]) {
      await tester.ensureVisible(find.text(head));
      await tester.pumpAndSettle();
      await tester.tap(find.text(head));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('gründet Neudorf'), findsOneWidget);
    expect(find.textContaining('Günther'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Everything answered: the button leads into the turn, and no dialog
    // asks the proposal again.
    await tester.tap(find.text(tr('uxr.toTurn')));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a proposal whose partner died asks nothing', (tester) async {
    final local = await session(tester);
    final s = local.state;
    final ghost = gc.Person(
      id: s.nextPersonId++,
      name: 'Ghost',
      age: 30,
      dynasty: 1,
      gender: 0,
    );
    s.pendingDecisions.add(proposal(s, targetId: ghost.id));
    final controller = GameController(local);
    final context = await host(tester);
    showRecapAndDecisions(context, controller, 1);
    await settle(tester);
    expect(find.textContaining('?'), findsNothing);
    expect(find.text(tr('uxr.toTurn')), findsOneWidget);
    expect(controller.state.pendingDecisions, isEmpty);
  });

  testWidgets('ledger: change with sign and color, wide screens a dialog', (
    tester,
  ) async {
    final local = await session(tester);
    final s = local.state;
    s.realm(1).treasury = 400;
    s.events.addAll([
      ev(s, 1, 'turnUpkeep', {'tax': 100, 'treasury': 500}, year: s.year - 1),
      ev(s, 1, 'turnUpkeep', {'tax': 112, 'treasury': 400}),
    ]);
    final controller = GameController(local);
    final context = await host(
      tester,
      size: const Size(1200, 900),
      textScale: 1,
    );
    showRecapAndDecisions(context, controller, 1);
    await tester.pumpAndSettle();
    final sheet = find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first;
    expect(tester.getSize(sheet).width, lessThanOrEqualTo(600));
    final pk = PkColors.standard;
    expect(
      tester.widget<Text>(find.text('+12')).style?.color,
      pk.moosAufPergament,
    );
    expect(
      tester.widget<Text>(find.text('−100')).style?.color,
      pk.zinnoberAufPergament,
    );
    expect(find.text(tr('uxr.colDelta')), findsOneWidget);
  });

  testWidgets('the dice suggests another name from the house pool', (
    tester,
  ) async {
    final local = await session(tester);
    final s = local.state;
    final decision = newborn(s);
    s.pendingDecisions.add(decision);
    await host(tester, textScale: 1);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkParchmentTheme(pkTheme()),
        home: Scaffold(
          body: ChildNameDecisionCard(
            state: s,
            decision: decision,
            onAnswer: (_) async => true,
          ),
        ),
      ),
    );
    expect(find.widgetWithText(TextField, 'Otto'), findsOneWidget);
    await tester.tap(find.byTooltip(tr('uxr.childNameDice')));
    await tester.pump();
    final name = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(name, isNot('Otto'));
    expect(childNamePool(s, 1, male: true), contains(name));
  });

  testWidgets('heir: choose in a list, then confirm', (tester) async {
    final local = await session(tester);
    final s = local.state;
    final ids = <int>[];
    for (final name in ['Kuno', 'Ida']) {
      final p = gc.Person(
        id: s.nextPersonId++,
        name: name,
        age: 20,
        dynasty: 1,
        gender: name == 'Ida' ? 1 : 0,
      );
      s.persons[p.id] = p;
      s.dynasty(1).memberIds.add(p.id);
      ids.add(p.id);
    }
    s.realm(1).rulerId = ids.first;
    s.pendingDecisions.add(
      gc.PendingDecision(
        id: 'h1',
        type: 'heirChoice',
        decidingSlot: 1,
        payload: {
          'candidateIds': ids,
          'provisionalHeirId': ids.first,
          'deceasedName': 'Anna',
          'slots': [1],
        },
      ),
    );
    final controller = GameController(local);
    final context = await host(tester);
    promptDecisionsFor(context, controller, 1);
    await tester.pumpAndSettle();
    expect(find.textContaining('Anna ist gestorben'), findsOneWidget);
    final row = find.ancestor(
      of: find.text('Ida (20)'),
      matching: find.byType(RadioListTile<int>),
    );
    expect(tester.getSize(row).height, greaterThanOrEqualTo(56));
    await tester.ensureVisible(find.text('Ida (20)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ida (20)'));
    await tester.pumpAndSettle();
    // A tap selects; only the button decides.
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text(tr('uxr.heirConfirm')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.state.pendingDecisions, isEmpty);
    expect(controller.state.realm(1).rulerId, ids.last);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the war report is on parchment', (tester) async {
    final state = gc.newGame(
      gc.GameSetup(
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
    );
    final context = await host(tester);
    showWarReport(
      context,
      [ev(state, 2, 'peaceWish', {})],
      viewerSlot: 1,
      state: state,
    );
    await tester.pumpAndSettle();
    final pk = PkColors.standard;
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor ?? pk.pergament, pk.pergament);
    final surface = Theme.of(
      tester.element(find.text(tr('war.reportTitle'))),
    ).colorScheme.surface;
    expect(surface, pk.pergament);
    expect(tester.takeException(), isNull);
  });
}
