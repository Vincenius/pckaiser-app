import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/tile_sheet.dart';

/// The tap-tile build sheet: it may only offer what the engine accepts
/// (Hafen anchoring), never lets a nameless Dorf through silently, and
/// lists unaffordable builds greyed out with the reason.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameController> controllerFor(WidgetTester tester) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_tilesheet_');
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
    return GameController(session);
  }

  /// First tile matching [test], scanning the map row by row.
  (int, int) findTile(gc.WorldMap map, bool Function(int x, int y) test) {
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (test(x, y)) return (x, y);
      }
    }
    fail('no matching tile');
  }

  /// Free Ebene tile bordering realm 1 — the claim-on-build menu.
  (int, int) freePlain(GameController c) {
    final map = c.state.map;
    return findTile(
      map,
      (x, y) =>
          map.ownerAt(x, y) == gc.World.niemand &&
          map.terrainAt(x, y) == gc.Terrain.ebene &&
          map.bordersSlot(x, y, 1),
    );
  }

  Future<void> openSheet(
    WidgetTester tester,
    GameController c,
    (int, int) tile, {
    MapGame? mapGame,
  }) async {
    // Tall enough that the bottom sheet builds every option row.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // A fresh app per call drops a sheet left open by the last one.
        key: UniqueKey(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showTileActionSheet(
                context,
                c,
                tile.$1,
                tile.$2,
                mapGame: mapGame,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  ListTile tileOf(WidgetTester tester, String title) => tester.widget<ListTile>(
    find.ancestor(of: find.text(title), matching: find.byType(ListTile)),
  );

  testWidgets('Hafen only on water next to own land (B1)', (tester) async {
    final c = await controllerFor(tester);
    c.currentRealm.treasury = 5000;
    final map = c.state.map;
    final lonely = findTile(
      map,
      (x, y) =>
          map.isWaterAt(x, y) &&
          map.ownerAt(x, y) == gc.World.niemand &&
          !map.bordersSlot(x, y, 1),
    );
    await openSheet(tester, c, lonely);
    expect(find.text('Hafen'), findsNothing);
    expect(find.text('Ein Hafen muss an dein Land grenzen'), findsOneWidget);
    expect(find.text('Wasser'), findsOneWidget);

    // Make a coast of our own: a free land tile beside free water.
    final coast = findTile(
      map,
      (x, y) =>
          map.isWaterAt(x, y) &&
          map.ownerAt(x, y) == gc.World.niemand &&
          map
              .neighborsOf(x, y)
              .any(
                (n) =>
                    !map.isWaterAt(n.$1, n.$2) &&
                    map.ownerAt(n.$1, n.$2) == gc.World.niemand,
              ),
    );
    final land = map
        .neighborsOf(coast.$1, coast.$2)
        .firstWhere(
          (n) =>
              !map.isWaterAt(n.$1, n.$2) &&
              map.ownerAt(n.$1, n.$2) == gc.World.niemand,
        );
    map.owner[map.index(land.$1, land.$2)] = 1;
    await openSheet(tester, c, coast);
    expect(find.text('Hafen'), findsOneWidget);
    expect(tileOf(tester, 'Hafen').enabled, isTrue);

    // ... and the own land tile points to the water tile for its Hafen.
    await openSheet(tester, c, land);
    expect(
      find.text('Einen Hafen baust du auf dem Wasserfeld daneben'),
      findsOneWidget,
    );
  });

  testWidgets('Dorf name is suggested and OK needs a name (B2)', (
    tester,
  ) async {
    final c = await controllerFor(tester);
    c.currentRealm.treasury = 5000;
    await openSheet(tester, c, freePlain(c));
    await tester.tap(find.text('Dorf'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    final suggestion = field.controller!.text;
    expect(suggestion, isNotEmpty);
    expect(gc.cityNames, contains(suggestion));
    final taken = {
      for (final r in c.state.realms)
        for (final t in r.towns) t.name,
    };
    expect(taken, isNot(contains(suggestion)));

    FilledButton ok() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Dorf gründen'),
    );
    expect(ok().onPressed, isNotNull);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(ok().onPressed, isNull);
  });

  testWidgets('unaffordable builds stay listed, greyed out with the reason', (
    tester,
  ) async {
    final c = await controllerFor(tester);
    final kornfeld = gc.Building.cost[gc.Building.kornfeld]!;
    final weide = gc.Building.cost[gc.Building.weide]!;
    c.currentRealm.treasury = kornfeld;
    final tile = freePlain(c);
    final mapGame = MapGame(initial: c.visibleState);
    await openSheet(tester, c, tile, mapGame: mapGame);

    expect(find.text('Freies Feld (Ebene)'), findsOneWidget);
    expect(mapGame.highlightTiles, {
      c.state.map.index(tile.$1, tile.$2),
    }, reason: 'tile marked while open');
    expect(tileOf(tester, 'Kornfeld').enabled, isTrue);
    expect(tileOf(tester, 'Weide').enabled, isFalse);
    expect(
      find.textContaining('Es fehlen ${weide - kornfeld} T'),
      findsOneWidget,
    );
    // Every build names its price and its Zug.
    expect(find.text('$kornfeld T'), findsOneWidget);
    expect(find.text('1 Zug'), findsWidgets);
    expect(tileOf(tester, 'Palast').enabled, isFalse);
    // Affordable options show no explanation, only blockers get a line.
    expect(find.textContaining('Nahrung'), findsNothing);

    // Closing the sheet removes the mark again.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(mapGame.highlightTiles, isEmpty);

    c.currentRealm.movementPoints = 0;
    await openSheet(tester, c, tile);
    expect(tileOf(tester, 'Kornfeld').enabled, isFalse);
    expect(find.textContaining('Keine Züge mehr'), findsWidgets);
  });

  testWidgets('a Berg-only box names the missing Taler at the Weide price', (
    tester,
  ) async {
    final c = await controllerFor(tester);
    final map = c.state.map;
    // A free border tile turned to Berg: only a Weide fits on it.
    final tile = freePlain(c);
    map.terrain[map.index(tile.$1, tile.$2)] = gc.Terrain.berg;
    final weide = gc.Building.cost[gc.Building.weide]!;
    // Enough for a Kornfeld, not for the Weide.
    c.currentRealm
      ..movementPoints = 5
      ..treasury = weide - 1;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFieldBatchSheet(context, c, {
                map.index(tile.$1, tile.$2),
              }),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Du hast nicht genügend Taler\u00A0!'), findsOneWidget);
  });
}
