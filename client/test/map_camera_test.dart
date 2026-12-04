import 'dart:io';

import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';

/// UX test 2026-12: the map keeps a readable, per-seat zoom across turns
/// and centers on the royal seat; the handoff screen is titled for a solo
/// player and hides the UI below it from screen readers; the HUD explains
/// its values on tap.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalGameSession> startSession(
    WidgetTester tester,
    List<int> humanSlots,
  ) async {
    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_camera_');
      session = await LocalGameSession.create(
        slotName: 'Test',
        setup: gc.GameSetup(
          humans: [
            for (final slot in humanSlots)
              gc.HumanPlayerSetup(
                founderName: 'P$slot',
                gender: 1,
                countrySlot: slot,
                dorfName: 'D$slot',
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
    return session;
  }

  Future<MapGame> pumpGame(
    WidgetTester tester,
    LocalGameSession session,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: GameScreen.online(session: session)),
    );
    MapGame? game;
    for (var i = 0; i < 600 && (game == null || !game.isLoaded); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      final widgets = find.byType(GameWidget<MapGame>).evaluate();
      if (widgets.isNotEmpty) {
        game = (widgets.first.widget as GameWidget<MapGame>).game;
      }
    }
    expect(game?.isLoaded, isTrue);
    return game!;
  }

  /// Taps "Zug beginnen" and dismisses the turn-start popups.
  Future<void> beginTurn(WidgetTester tester) async {
    await tester.tap(find.text(tr('yourTurn')));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final ok = find
          .byWidgetPredicate((w) => w is FilledButton || w is TextButton)
          .evaluate();
      if (find.byType(Dialog).evaluate().isEmpty &&
          find.byType(AlertDialog).evaluate().isEmpty &&
          find.byType(BottomSheet).evaluate().isEmpty) {
        break;
      }
      if (ok.isNotEmpty) {
        await tester.tap(find.byWidget(ok.last.widget), warnIfMissed: false);
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Ends the turn (confirming the unspent-moves warning) and waits for
  /// the next handoff screen.
  Future<void> endTurn(WidgetTester tester) async {
    await tester.tap(find.text(tr('endTurn')));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.text(tr('game.movesLeftQuestion')).evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(FilledButton, tr('endTurn')).last);
    }
    for (var i = 0;
        i < 60 && find.text(tr('yourTurn')).evaluate().isEmpty;
        i++) {
      // The auto-save writes real files: give it real async time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(tr('yourTurn')), findsOneWidget);
  }

  testWidgets('solo game: neutral handoff title, readable zoom, HUD help', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final session = await startSession(tester, [17]);
    final game = await pumpGame(tester, session);
    // The very first focus runs in onLoad, before the game is mounted: it
    // must still land on the royal seat (it silently stayed at the map
    // centre once).
    final seat = session.state.realm(17);
    expect(
      game.camera.viewfinder.position.x,
      closeTo((seat.capitalX + 0.5) * tileSize, tileSize * 6),
    );
    expect(
      game.camera.viewfinder.position.y,
      closeTo((seat.capitalY + 0.5) * tileSize, tileSize * 6),
    );

    // One human: nobody to pass the device to.
    expect(
      find.text(
        tr('game.annoRealm', {
          'year': session.state.year,
          'realm': realmName(17),
        }),
      ),
      findsOneWidget,
    );
    expect(find.text(tr('handoff')), findsNothing);
    // The blocker hides the game UI from screen readers too.
    expect(find.bySemanticsLabel(tr('endTurn')), findsNothing);

    await beginTurn(tester);
    expect(find.bySemanticsLabel(tr('endTurn')), findsWidgets);

    // A fresh seat starts at a zoom where a tile is >= 48 px wide.
    expect(game.zoom, closeTo(MapGame.readableZoom, 1e-9));
    expect(game.zoom * tileSize, greaterThanOrEqualTo(48));
    final seatView = game.camera.viewfinder.position.clone();

    // Zoom buttons.
    await tester.tap(find.byTooltip(tr('game.zoomIn')));
    await tester.pump();
    expect(game.zoom, closeTo(MapGame.readableZoom * 1.5, 1e-9));
    await tester.tap(find.byTooltip(tr('game.zoomOut')));
    await tester.pump();
    expect(game.zoom, closeTo(MapGame.readableZoom, 1e-9));
    await tester.tap(find.byTooltip(tr('game.wholeMap')));
    await tester.pump();
    expect(game.zoom, lessThan(MapGame.readableZoom));
    await tester.tap(find.byTooltip(tr('game.zoomIn')));
    await tester.pump();

    // The realm chip brings the view back to the royal seat (zoom kept).
    final zoomBefore = game.zoom;
    game.camera.viewfinder.zoom = MapGame.readableZoom;
    game.camera.viewfinder.position = Vector2.zero();
    await tester.tap(find.text(realmName(17)));
    await tester.pump();
    expect(game.camera.viewfinder.position.x, closeTo(seatView.x, 1e-6));
    expect(game.camera.viewfinder.position.y, closeTo(seatView.y, 1e-6));
    expect(zoomBefore, lessThan(MapGame.readableZoom));

    // Taler carry their unit; tapping the vitals explains them and still
    // leads to "Mein Reich".
    final treasury = session.state.realm(17).treasury;
    expect(find.text(tr('game.talerAmount', {'n': treasury})), findsOneWidget);
    await tester.tap(find.text('${session.state.year}'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(tr('game.hudYearInfo')), findsOneWidget);
    expect(find.text(tr('game.hudTreasuryInfo')), findsOneWidget);
    await tester.tap(find.text(tr('game.hudOpenInfo')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.textContaining(tr('menus.myRealm', {'realm': realmName(17)})),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('hot-seat: each seat gets its own zoom back', (tester) async {
    final session = await startSession(tester, [1, 17]);
    final game = await pumpGame(tester, session);
    expect(find.text(tr('handoff')), findsOneWidget);

    final first = session.state.currentPlayer;
    await beginTurn(tester);
    expect(game.focusedSlot, first);
    await tester.tap(find.byTooltip(tr('game.zoomIn')));
    await tester.pump();
    final firstZoom = game.zoom;

    await endTurn(tester);
    final second = session.state.currentPlayer;
    expect(second, isNot(first));
    await beginTurn(tester);
    expect(game.focusedSlot, second);
    expect(game.zoom, closeTo(MapGame.readableZoom, 1e-9));

    await endTurn(tester);
    expect(session.state.currentPlayer, first);
    await beginTurn(tester);
    expect(game.zoom, closeTo(firstZoom, 1e-9));
  });

  testWidgets('a reopened game keeps the zoom (online: every turn)', (
    tester,
  ) async {
    // Online every turn builds a new screen and controller; a resumed
    // local save does the same. The zoom must survive both.
    final session = await startSession(tester, [17]);
    var game = await pumpGame(tester, session);
    await beginTurn(tester);
    await tester.tap(find.byTooltip(tr('game.zoomOut')));
    await tester.pump();
    final zoom = game.zoom;
    expect(zoom, isNot(closeTo(MapGame.readableZoom, 1e-9)));

    await tester.pumpWidget(const SizedBox());
    game = await pumpGame(tester, session);
    expect(game.zoom, closeTo(zoom, 1e-9));
  });
}
