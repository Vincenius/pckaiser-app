import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/l10n/tile_labels.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/war_panel.dart';
import 'package:pckaiser/widgets/war_report.dart';

/// War reports from the online test 2026-12-04: repeated refusals of a
/// standing peace wish read like a glitch, the round-bound peace wish was
/// never explained, and battles were only named by coordinates.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  gc.GameSetup setup() => gc.GameSetup(
    humans: [
      gc.HumanPlayerSetup(
        founderName: 'Anna',
        gender: 1,
        countrySlot: 1,
        dorfName: 'Grinz',
      ),
    ],
    reformationYear: 1020,
    ottomanYear: 1040,
    seed: 7,
  );

  gc.GameEvent event(String type, int slot, Map<String, dynamic> payload) =>
      gc.GameEvent(
        year: 1000,
        slot: slot,
        type: type,
        visibility: gc.EventVisibility.public,
        payload: payload,
      );

  /// An owned field (grain field or pasture) of [slot] — no town on it.
  (int, int) fieldTile(gc.GameState state, int slot) {
    final map = state.map;
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final b = map.buildingAt(x, y);
        if (map.ownerAt(x, y) == slot &&
            (b == gc.Building.kornfeld || b == gc.Building.weide)) {
          return (x, y);
        }
      }
    }
    throw StateError('no field');
  }

  Future<void> showReport(
    WidgetTester tester,
    gc.GameState state,
    List<gc.GameEvent> events,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showWarReport(context, events, viewerSlot: 1, state: state),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('place names', () {
    final state = gc.newGame(setup());
    final town = state.realm(1).towns.first;

    test('a town tile is named after the town', () {
      expect(tilePlace(state, town.x, town.y), town.name);
      expect(tileTitleOf(state, town.x, town.y), startsWith('${town.name} ('));
    });

    test('other tiles name field type and owner', () {
      final (x, y) = fieldTile(state, 1);
      expect(
        tilePlace(state, x, y),
        '${buildingName(state.map.buildingAt(x, y))} von ${realmName(1)}',
      );
      expect(tileCoords(x, y), '(${x + 1}, ${y + 1})');
    });
  });

  testWidgets('repeated refusals collapse into one counted line', (
    tester,
  ) async {
    final state = gc.newGame(setup());
    await showReport(tester, state, [
      event('peaceDeclined', 2, {'to': 1}),
      event('peaceDeclined', 2, {'to': 1}),
    ]);
    expect(find.text('Frieden abgelehnt (2×)'), findsOneWidget);
    expect(find.text('Frieden abgelehnt'), findsNothing);
    expect(find.textContaining('in 2 Runden'), findsOneWidget);
  });

  testWidgets('a single refusal keeps the plain line', (tester) async {
    final state = gc.newGame(setup());
    await showReport(tester, state, [
      event('peaceDeclined', 2, {'to': 1}),
    ]);
    expect(find.text('Frieden abgelehnt'), findsOneWidget);
  });

  testWidgets('battles and raids name the place, coordinates come last', (
    tester,
  ) async {
    final state = gc.newGame(setup());
    final town = state.realm(1).towns.first;
    final (ex, ey) = fieldTile(state, 1);
    Map<String, dynamic> battle(int x, int y) => {
      'attackerUnit': 'A',
      'defenderUnit': 'B',
      'attackerLosses': 10,
      'defenderLosses': 20,
      'defenderSlot': 1,
      'attackerWon': true,
      'x': x,
      'y': y,
    };
    await showReport(tester, state, [
      event('battle', 2, battle(town.x, town.y)),
      event('battle', 2, battle(ex, ey)),
      event('plunder', 2, {
        'x': ex,
        'y': ey,
        'building': state.map.buildingAt(ex, ey),
        'victim': 1,
        'loot': 0,
        'killed': 0,
      }),
      event('enemyMoved', 2, {
        'unit': 'B',
        'fromX': ex,
        'fromY': ey,
        'x': town.x,
        'y': town.y,
      }),
    ]);
    final fieldPlace =
        '${buildingName(state.map.buildingAt(ex, ey))} von ${realmName(1)}';
    expect(
      find.textContaining('Schlacht bei ${town.name}', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Schlacht: $fieldPlace', findRichText: true),
      findsOneWidget,
    );
    // The coordinates trail the title instead of replacing the place.
    expect(
      find.textContaining(
        'Schlacht: $fieldPlace  ${tileCoords(ex, ey)}',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text('${realmName(2)} plündert, findet aber nichts.'),
      findsOneWidget,
    );
    expect(
      find.text('„B" rückt vor: $fieldPlace → ${town.name}.'),
      findsOneWidget,
    );
  });

  group('the war panel says the peace wish is per round', () {
    Future<GameController> roundsController(WidgetTester tester) async {
      late LocalGameSession session;
      late Directory tmp;
      await tester.runAsync(() async {
        tmp = await Directory.systemTemp.createTemp('pckaiser_warreport_');
        session = await LocalGameSession.create(
          slotName: 'Test',
          setup: setup(),
          saves: SaveService(tmp),
        );
      });
      addTearDown(() => tmp.delete(recursive: true));
      // A human enemy who has not wished for peace: only the own wish
      // drives the banner.
      session.state.dynasty(2).status = gc.DynastyStatus.human;
      session.state.activeWar = gc.ActiveWar(
        attackerSlot: 1,
        defenderSlot: 2,
        attackerWantsPeace: true,
        actingSlot: 1,
      );
      return GameController(session);
    }

    Future<void> pumpPanel(WidgetTester tester, GameController c) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1200);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: WarPanel(controller: c),
            ),
          ),
        ),
      );
    }

    testWidgets('a normal wish counts for this round only', (tester) async {
      final controller = await roundsController(tester);
      controller.state
          .realm(1)
          .troops
          .add(
            gc.Troop(
              name: 'Heerhaufen',
              men: 500,
              troopClass: gc.TroopClass.infanterie,
              quality: gc.TroopQuality.regular,
              garrisonCounted: false,
              x: 3,
              y: 3,
            ),
          );
      await pumpPanel(tester, controller);
      // A hint chip (design 2026-12-04); its full text one tap away.
      await tester.tap(find.text(tr('uxw.hintPeaceRound')));
      await tester.pumpAndSettle();
      expect(find.text(tr('war.peaceWishSentBanner')), findsOneWidget);
      expect(tr('war.peaceWishSentBanner'), contains('nur für diese Runde'));
      expect(tr('war.peaceTooltip'), contains('nur für diese Runde'));
      expect(tr('war.peaceTooltipClassic'), contains('nur für diese Runde'));
    });

    testWidgets('a troopless side\'s wish stands', (tester) async {
      final controller = await roundsController(tester);
      controller.state.realm(1).troops.clear();
      controller.state.activeWar!.trooplessPeace[1] = true;
      await pumpPanel(tester, controller);
      await tester.tap(find.text(tr('uxw.hintPeaceStanding')));
      await tester.pumpAndSettle();
      expect(find.text(tr('war.peaceWishStandingBanner')), findsOneWidget);
      expect(find.text(tr('war.peaceWishSentBanner')), findsNothing);
    });
  });
}
