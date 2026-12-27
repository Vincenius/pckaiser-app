import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/event_feed.dart';
import 'package:pckaiser/widgets/turn_report.dart';

/// Turn-start report and recap after the UX tests of 2026-12-04: one dialog
/// for numbers and news, year-on-year deltas, own rows for ship returns and
/// promotions, and popups only after the summary.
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

  Future<GameController> start(
    WidgetTester tester,
    void Function(gc.GameState) arrange,
  ) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_report_');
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
    arrange(s);
    final controller = GameController(session);
    // Tall enough that the dialog's lazy list builds every row.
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
    return controller;
  }

  void upkeeps(gc.GameState s) {
    final realm = s.realm(1);
    realm.treasury = 620;
    realm.population = 400;
    s.events.add(
      ev(s, 1, 'turnUpkeep', {
        'tax': 100,
        'treasury': 500,
        'population': 300,
      }, year: s.year - 1),
    );
    s.events.add(ev(s, 1, 'shipsReturned', {'invested': 80, 'returned': 49}));
    s.events.add(ev(s, 1, 'titlePromoted', {'titleClass': realm.titleClass}));
    s.events.add(
      ev(s, 1, 'turnUpkeep', {
        'tax': 112,
        'tribute': 0,
        'wages': 7,
        'treasury': 620,
        'population': 400,
        'populationDelta': 10,
        'foodStock': 500,
        'foodNeed': 390,
      }),
    );
  }

  testWidgets('report: deltas, ship and title rows, no zero tribute', (
    tester,
  ) async {
    await start(tester, upkeeps);
    // Design 2026-12-04: the ledger is a table — item, amount, change.
    expect(find.text('Steuern'), findsOneWidget);
    expect(find.text('+112 T'), findsOneWidget);
    expect(find.text('+12'), findsOneWidget);
    expect(find.text(tr('treasury')), findsOneWidget);
    expect(find.text('620 T'), findsOneWidget);
    expect(find.text('+120'), findsOneWidget);
    // New settlements count: +100 on last year, not just the +10 growth.
    expect(find.text('Bevölkerung'), findsOneWidget);
    expect(find.text('+100'), findsOneWidget);
    expect(find.text('Sold'), findsOneWidget);
    expect(find.text('−7 T'), findsOneWidget);
    expect(find.textContaining('Tribut'), findsNothing);
    expect(find.text('Handelsschiffe'), findsOneWidget);
    expect(find.text('49 T zurück bei 80 T Einsatz'), findsOneWidget);
    expect(find.text('−31 T'), findsOneWidget);
    expect(find.textContaining('Neuer Titel: '), findsOneWidget);
    // Enough food is no news: only a shortage gets a line.
    expect(find.textContaining('Nahrung'), findsNothing);
    // The ship return and promotion are rows of the report, not repeated
    // as recap lines.
    expect(find.textContaining(tr('ev.recapOwn')), findsNothing);
  });

  testWidgets(
    'one dialog: own news first, then the other players, foreign family '
    'news named, the coronation inside it, no popup after',
    (tester) async {
      await start(tester, (s) {
        upkeeps(s);
        s.events.addAll([
          ev(s, 0, 'electionStarted', {'office': 'kaiser'}),
          ev(s, 2, 'newKurfuerst', {'name': 'Günther'}),
          ev(s, 3, 'wedding', {'a': 'Otto', 'b': 'Ida', 'bHouse': 4}),
          ev(s, 4, 'birth', {
            'parent': 'Ida',
            'partner': 'Otto',
            'child': 'Karl',
            'gender': 0,
          }),
          ev(s, 5, 'birth', {'parent': 'Eva', 'child': 'Max', 'gender': 1}),
          ev(s, 3, 'buildingBuilt', {'x': 1, 'y': 1}),
          ev(s, 1, 'townFounded', {'name': 'Neudorf'}),
          ev(s, 2, 'crowned', {'name': 'Günther', 'office': 'kaiser'}),
        ]);
      });
      expect(find.byType(TurnReportView), findsOneWidget);
      // Both logs are collapsed under a counted head (design 2026-12-04).
      final ownTile = find.text(tr('uxr.ownNews', {'n': 1}));
      // Slot 2 is the other human seat: its news gets a section of its own
      // (2026-12-06).
      final rivalTile = find.text(tr('uxr.playerNews', {'n': 1}));
      final worldTile = find.text(tr('uxr.worldNews', {'n': 4}));
      expect(ownTile, findsOneWidget);
      expect(rivalTile, findsOneWidget);
      expect(worldTile, findsOneWidget);
      expect(find.textContaining('gründet Neudorf'), findsNothing);
      await tester.tap(ownTile);
      await tester.tap(rivalTile);
      await tester.tap(worldTile);
      await tester.pumpAndSettle();
      final own = tester.getTopLeft(find.textContaining('gründet Neudorf'));
      final rival = tester.getTopLeft(
        find.textContaining('Günther (${realmName(2)}) wird Kurfürst'),
      );
      final world = tester.getTopLeft(worldTile);
      expect(own.dy, lessThan(rival.dy));
      expect(rival.dy, lessThan(world.dy));
      // Other houses' weddings and births name the people (2026-12-06).
      expect(find.text(tr('ev.recapOtherHouses')), findsOneWidget);
      expect(
        find.textContaining(
          'Otto von ${realmName(3)} heiratet Ida (${realmName(4)})',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '${realmName(4)}: Karl ist geboren, Sohn von Ida und Otto',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '${realmName(5)}: Max ist geboren, Tochter von Eva',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('baut'), findsNothing);
      // Design 2026-12-04: the drama heads the report instead of popping up
      // after it.
      final crowned = tester.getTopLeft(find.text('Ein neuer Kaiser\u00A0!'));
      expect(crowned.dy, lessThan(own.dy));

      await tester.tap(find.text(tr('uxr.toTurn')));
      await tester.pumpAndSettle();
      expect(find.text('Ein neuer Kaiser\u00A0!'), findsNothing);
    },
  );

  // Online test 2026-12-04: the peace of the player's own war is posted at
  // world level (slot 0) and landed under "Aus aller Welt".
  test('the end of the own war counts as own news', () {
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
    final peace = gc.GameEvent(
      year: state.year,
      slot: 0,
      type: 'peaceAgreed',
      visibility: gc.EventVisibility.public,
      participants: const [1, 2],
      payload: const {},
    );
    final sections = recapSections(state, [peace], 1);
    expect(sections.own, [peace]);
  });

  test('a refused proposal names both partners and their realms', () {
    final e = gc.GameEvent(
      year: 1001,
      slot: 2,
      type: 'marriageRejected',
      visibility: gc.EventVisibility.public,
      payload: {
        'proposerId': 1,
        'targetId': 2,
        'proposer': 'Otto',
        'proposerSlot': 1,
        'target': 'Ida',
        'targetSlot': 2,
        'reason': 'declined',
      },
    );
    expect(
      describeEvent(e),
      'Heiratsantrag von Otto (${realmName(1)}) an Ida (${realmName(2)}) '
      'abgelehnt',
    );
  });

  test('a wedding names the realm of the spouse or "bürgerlich"', () {
    gc.GameEvent wedding(Map<String, dynamic> p) => gc.GameEvent(
      year: 1001,
      slot: 1,
      type: 'wedding',
      visibility: gc.EventVisibility.public,
      payload: {'a': 'Otto', 'b': 'Ida', ...p},
    );
    expect(
      describeEvent(wedding({'bHouse': 2})),
      'Otto von ${realmName(1)} heiratet Ida (${realmName(2)})',
    );
    expect(
      describeEvent(
        wedding({'bHouse': 1, 'commoner': true, 'bCommoner': true}),
      ),
      'Otto von ${realmName(1)} heiratet Ida (bürgerlich)',
    );
    // An old event without the house stays as it was.
    expect(describeEvent(wedding({})), 'Otto von ${realmName(1)} heiratet Ida');
  });

  test('town news name the realm', () {
    final e = gc.GameEvent(
      year: 1001,
      slot: 3,
      type: 'townPromoted',
      visibility: gc.EventVisibility.public,
      payload: {'name': 'Neudorf', 'building': gc.Building.markt},
    );
    expect(
      describeEvent(e),
      'Dem Ort Neudorf (${realmName(3)}) wurde das Marktrecht verliehen',
    );
  });
}
