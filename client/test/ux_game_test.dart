import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/tutorial/tutorial_steps.dart';
import 'package:pckaiser/widgets/game_end_view.dart';
import 'package:pckaiser/widgets/target_mode_bar.dart';

/// Map screen pieces of the design review (2026-12-04): build mode, the
/// target-mode bar and the end certificate.
void main() {
  late Directory tmp;
  late SaveService saves;

  setUp(() async {
    appLocale.value = 'de';
    tmp = await Directory.systemTemp.createTemp('pckaiser_ux_game_');
    saves = SaveService(tmp);
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  Future<GameController> game() async {
    final session = await LocalGameSession.create(
      slotName: 'ux',
      setup: tutorialSetup(),
      saves: saves,
      persist: false,
    );
    return GameController(session)..confirmHandoff();
  }

  List<(int, int)> claimable(GameState state, int slot) {
    final map = state.map;
    final result = <(int, int)>[];
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) {
          continue;
        }
        for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
          if (map.inBounds(x + dx, y + dy) &&
              map.ownerAt(x + dx, y + dy) == slot) {
            result.add((x, y));
            break;
          }
        }
      }
    }
    return result;
  }

  test('a field built from the sheet offers build mode for more', () async {
    final c = await game();
    final slot = c.currentSlot;
    final tiles = claimable(c.state, slot);
    final (x, y) = tiles.first;
    await c.applyUndoable(
      Build(slot: slot, x: x, y: y, building: Building.weide),
    );
    expect(c.buildOffer, Building.weide);
    expect(c.buildMode, isNull);

    c.startBuildMode();
    expect(c.buildMode, Building.weide);
    expect(c.buildOffer, isNull);

    final before = c.currentRealm.movementPoints;
    final next = claimable(c.state, slot).first;
    await c.buildHere(next.$1, next.$2);
    expect(c.currentRealm.movementPoints, before - 1);
    expect(c.canUndo, isTrue, reason: 'build mode builds stay undoable');

    c.endBuildMode();
    expect(c.buildMode, isNull);
  });

  test('a non-field action clears the offer', () async {
    final c = await game();
    final slot = c.currentSlot;
    final (x, y) = claimable(c.state, slot).first;
    await c.applyUndoable(
      Build(slot: slot, x: x, y: y, building: Building.weide),
    );
    expect(c.buildOffer, isNotNull);
    await c.applyUndoable(SetTaxRate(slot: slot, rate: 90));
    expect(c.buildOffer, isNull);
  });

  testWidgets('a draw is titled as a draw, never "Sieg!"', (tester) async {
    final c = await tester.runAsync(game);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: Scaffold(
          body: GameEndView(
            kind: GameEndKind.draw,
            body: tr('game.drawBody'),
            state: c!.state,
            slot: 1,
            onMainMenu: () {},
            onNewGame: () {},
            onChronicle: () {},
          ),
        ),
      ),
    );
    expect(find.text(tr('ux.drawTitle')), findsOneWidget);
    expect(find.text(tr('gameOver')), findsNothing);
    expect(find.text(tr('newGame')), findsOneWidget);
  });

  testWidgets('the target bar keeps cancel reachable with a long hint', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 400);
    addTearDown(tester.view.reset);
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: TargetModeBar(
              instruction: 'Zielfeld für „Leibgarde“ antippen ' * 6,
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close));
    expect(cancelled, isTrue);
  });

  testWidgets('a mandatory pick has no cancel', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: const Scaffold(body: TargetModeBar(instruction: 'Pick')),
      ),
    );
    expect(find.byIcon(Icons.close), findsNothing);
  });
}
