import 'dart:io';

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';

/// Realm name and year must stay fully readable on a narrow phone. They
/// used to sit in the bottom status row next to the leave/undo/end-turn
/// controls, where the ellipsis ate them on every 360 dp screen (user
/// reports 2026-07-10 and -07-28). Since 2026-12-04 they share one HUD bar
/// with the vitals, laid out as a Wrap: the values move to a second line
/// rather than squeezing the name. Any RenderFlex overflow in the HUD
/// fails this test on its own: the pump throws.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('realm name and year are readable on a 360 dp screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);

    late LocalGameSession session;
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('pckaiser_hud_');
      session = await LocalGameSession.create(
        slotName: 'Test',
        setup: gc.GameSetup(
          humans: [
            // Slot 17 = "Mecklenburg", one of the longest realm names.
            gc.HumanPlayerSetup(
              founderName: 'Anna',
              gender: 1,
              countrySlot: 17,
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

    await tester.pumpWidget(
      MaterialApp(home: GameScreen.online(session: session)),
    );

    // Session future + MapGame asset loading: alternate real-async turns
    // with fake-clock pumps until the map is up.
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

    // Hot-seat handoff blocker → begin the turn, then dismiss whatever
    // recap/decision popups the turn start raises.
    // A single human skips the handoff screen (design review 05/02).
    if (find.text('Zug beginnen').evaluate().isNotEmpty) {
      await tester.tap(find.text('Zug beginnen'));
    }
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

    // Both must be present AND untruncated: a Text that ellipsizes still
    // matches find.text, so assert the painted glyphs fit the box.
    final anno = tr('game.anno', {'year': session.state.year});
    for (final label in ['Mecklenburg', anno]) {
      final finder = find.text(label);
      expect(finder, findsOneWidget, reason: '$label belongs in the HUD');
      final rendered = tester.renderObject<RenderParagraph>(finder);
      expect(
        rendered.didExceedMaxLines,
        isFalse,
        reason: '$label must not be cut off on a 360 dp screen',
      );
      expect(rendered.size.width, greaterThan(0));
    }

    // Name and vitals must not overlap: the treasury sits either to the
    // right of the name or on a line below it.
    final nameBox = tester.getRect(find.text('Mecklenburg'));
    final treasury = session.state.realm(17).treasury;
    final talerBox = tester.getRect(
      find.text(tr('game.talerAmount', {'n': treasury})),
    );
    expect(
      nameBox.right <= talerBox.left || nameBox.bottom <= talerBox.top,
      isTrue,
      reason: 'realm name must not run into the vitals',
    );

    // The vitals open "Mein Reich".
    await tester.tap(find.text(tr('game.talerAmount', {'n': treasury})));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('Mecklenburg'),
      findsWidgets,
      reason: 'the vitals open the realm dialog',
    );
  });
}
