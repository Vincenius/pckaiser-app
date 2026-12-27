import 'dart:async';
import 'dart:io';

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/game/war_annex.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/game_session.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/decisions.dart' show formatWarStartTime;
import 'package:pckaiser/widgets/war_attack_confirm.dart';
import 'package:pckaiser/widgets/war_command_dialog.dart';
import 'package:pckaiser/widgets/war_panel.dart';
import 'package:pckaiser/widgets/war_start_picker.dart';

/// An online duel seat (Berta, slot 2) at the war round; records what the
/// screen sends instead of playing it.
class _Seat implements LiveGameSession {
  _Seat(this.master);

  final gc.GameState master;
  final sent = <gc.PlayerAction>[];

  @override
  gc.GameState get state => gc.visibleStateFor(master, 2);
  @override
  bool get isOnline => true;
  @override
  bool get canUndo => false;
  @override
  int? get turnTimeoutHours => 24;
  @override
  DateTime? get turnDeadline => null;
  @override
  int get yourSlot => 2;
  @override
  String? get awaitedName => 'Anna';
  @override
  bool get awaitingRemote => false;
  @override
  Future<bool> waitForChange({required bool Function() accept}) =>
      Completer<bool>().future;
  @override
  Future<gc.ActionResult> apply(gc.PlayerAction action) async {
    sent.add(action);
    return gc.ActionResult(state, const []);
  }

  @override
  void restore(gc.GameState snapshot) {}
  @override
  Future<List<gc.GameEvent>> endWarRound(int slot) async => const [];
  @override
  Future<List<gc.GameEvent>> endTurnAndAdvance() async => const [];
  @override
  Future<void> resumeAfterWar() async {}
  @override
  Future<void> save() async {}
}

/// Design review 2026-12-04, package E (war): the short war panel with
/// the attack preview (M04), the land claim (M06), the war start grid
/// (M10) and "Wer führt dein Heer?".
void main() {
  late Directory tmp;

  setUp(() async {
    appLocale.value = 'de';
    tmp = await Directory.systemTemp.createTemp('pckaiser_ux_war_');
  });

  tearDown(() async {
    appLocale.value = 'de';
    await tmp.delete(recursive: true);
  });

  Future<GameController> game(WidgetTester tester) async {
    late LocalGameSession session;
    await tester.runAsync(() async {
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
    final controller = GameController(session);
    addTearDown(controller.dispose);
    return controller;
  }

  gc.Troop troop(String name, int x, int y, {int id = 0}) => gc.Troop(
    name: name,
    men: 500,
    troopClass: gc.TroopClass.infanterie,
    quality: gc.TroopQuality.regular,
    garrisonCounted: false,
    x: x,
    y: y,
    id: id,
  );

  /// A running war round of human realm 1 against the computer realm 2:
  /// one own army on the royal seat, one enemy army somewhere on its land.
  (int, int) roundsWar(gc.GameState state) {
    final own = state.realm(1);
    final enemy = state.realm(2);
    own.troops.add(troop('Heerhaufen', own.capitalX, own.capitalY, id: 91));
    enemy.troops.add(troop('Feind', enemy.capitalX, enemy.capitalY, id: 92));
    state.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      actingSlot: 1,
      movesLeft: {
        1: [5],
        2: [5],
      },
    );
    return (enemy.capitalX, enemy.capitalY);
  }

  Future<void> pumpPanel(
    WidgetTester tester,
    GameController controller, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => WarPanel(controller: controller),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('war panel (M04)', () {
    testWidgets('the troop card appears only with a selected troop and '
        'writes the values out', (tester) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      await pumpPanel(tester, controller);

      expect(find.text(tr('war.selectUnitHint')), findsOneWidget);
      expect(
        find.textContaining(tr('uxw.troopStrength', {'n': ''})),
        findsNothing,
      );
      // "Runde beenden" is one wide primary button.
      final end = tester.getSize(find.byKey(const ValueKey('war-end-round')));
      expect(end.width, greaterThan(390 * 0.4));

      controller.selectWarUnit(0);
      await tester.pump();
      final strength = gc.troopStrength(controller.state.realm(1).troops[0]);
      expect(
        find.textContaining(tr('uxw.troopStrength', {'n': strength.round()})),
        findsOneWidget,
      );
      expect(find.byIcon(warStrengthIcon), findsOneWidget);
      // No symbol glyph the bundled fonts lack.
      expect(find.textContaining('⚔'), findsNothing);
      expect(find.textContaining('⊠'), findsNothing);
    });

    testWidgets('plunder explains why it is blocked', (tester) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      await pumpPanel(tester, controller);
      await tester.tap(find.text(tr('war.plunderAction')));
      await tester.pump();
      expect(find.text(tr('war.plunderNeedUnit')), findsWidgets);
    });

    testWidgets('peace reads "Angeboten" and a second tap withdraws', (
      tester,
    ) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      await pumpPanel(tester, controller);
      await tester.runAsync(() async {
        await tester.tap(find.text(tr('war.peaceAction')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(controller.state.activeWar!.wantsPeace(1), isTrue);
      expect(find.text(tr('uxw.peaceOffered')), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text(tr('uxw.peaceOffered')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(controller.state.activeWar!.wantsPeace(1), isFalse);
      expect(find.text(tr('war.peaceAction')), findsOneWidget);
    });

    testWidgets('hints are one chip with a counter, the full text behind '
        'it', (tester) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      final state = controller.state;
      state.realm(1).troops.clear();
      state.activeWar!.peaceWishedLastRound.add(2);
      await pumpPanel(tester, controller);
      expect(find.text('+1'), findsOneWidget);
      expect(find.text(tr('war.trooplessBanner')), findsNothing);
      await tester.tap(find.text('+1'));
      await tester.pumpAndSettle();
      expect(find.text(tr('war.trooplessBanner')), findsOneWidget);
    });

    testWidgets('the attack preview attacks on the button and clears with '
        'the selection', (tester) async {
      final controller = await game(tester);
      final (ex, ey) = roundsWar(controller.state);
      controller.selectWarUnit(0);
      await pumpPanel(tester, controller, textScale: 2);
      var attacks = 0;
      final preview = WarAttackPreview.of(controller);
      preview.show(
        WarAttackTarget(
          slot: 1,
          unitIndex: 0,
          unitId: 91,
          x: ex,
          y: ey,
          attack: () async => attacks++,
        ),
      );
      await tester.pump();
      final err = tester.takeException();
      if (err is FlutterError) debugPrint(err.toStringDeep());
      expect(err, isNull, reason: 'no overflow at 2.0');
      expect(
        find.text(attackPreviewLines(controller.visibleState, 1, ex, ey).first),
        findsOneWidget,
      );
      expect(find.text(tr('uxw.attackStrengthUnknown')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('war-attack')));
      await tester.tap(find.byKey(const ValueKey('war-attack')));
      await tester.pump();
      expect(attacks, 1);
      expect(preview.value, isNull);

      preview.show(
        WarAttackTarget(
          slot: 1,
          unitIndex: 0,
          unitId: 91,
          x: ex,
          y: ey,
          attack: () async => attacks++,
        ),
      );
      controller.selectWarUnit(null);
      expect(preview.value, isNull, reason: 'another selection drops it');
    });

    testWidgets('no overflow at 390 dp and text scale 2', (tester) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      controller.state.activeWar!.peaceWishedLastRound.add(2);
      controller.selectWarUnit(0);
      await pumpPanel(tester, controller, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('war bar', () {
    testWidgets('the round clock names its unit and turns vermilion in the '
        'last minute', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pkTheme(),
          home: Scaffold(
            body: Column(
              children: [
                WarClock(
                  until: DateTime.now().add(
                    const Duration(seconds: 30, milliseconds: 500),
                  ),
                ),
                WarClock(
                  until: DateTime.now().add(
                    const Duration(minutes: 9, seconds: 28, milliseconds: 500),
                  ),
                ),
                WarClock(
                  until: DateTime.now().add(
                    const Duration(hours: 2, minutes: 5, seconds: 30),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('0:30 min'), findsOneWidget);
      expect(find.text('9:28 min'), findsOneWidget);
      expect(find.text('2:05 h'), findsOneWidget);
      final pk = PkColors.standard;
      expect(
        tester.widget<Text>(find.text('0:30 min')).style?.color,
        pk.zinnober,
      );
      expect(
        tester.widget<Text>(find.text('9:28 min')).style?.color,
        pk.leinen,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the war goal is a chip; a tap shows the goal and rules', (
      tester,
    ) async {
      final controller = await game(tester);
      roundsWar(controller.state);
      await tester.pumpWidget(
        MaterialApp(
          theme: pkTheme(),
          home: Scaffold(
            body: WarBar(controller: controller, leading: const SizedBox()),
          ),
        ),
      );
      expect(find.text(tr('uxw.goalModern')), findsOneWidget);
      expect(find.text(tr('uxw.goalHeld', {'held': 0})), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-goal')));
      await tester.pumpAndSettle();
      expect(find.text(tr('war.objectiveBanner')), findsOneWidget);
      expect(find.byType(WarLegend), findsOneWidget);
    });
  });

  group('land claim (M06)', () {
    /// Hands realm 2 a tile [t] on realm 1's border and a tile [u] behind
    /// it that touches only [t], then opens realm 1's victory claim.
    ({int t, int u}) claimSetup(gc.GameState state, int claim) {
      final map = state.map;
      bool free(int x, int y) =>
          map.inBounds(x, y) &&
          map.ownerAt(x, y) == gc.World.niemand &&
          !map.isWaterAt(x, y);
      bool touches(int x, int y, int slot) =>
          map.neighborsOf(x, y).any((n) => map.ownerAt(n.$1, n.$2) == slot);
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          if (!free(x, y) || !touches(x, y, 1) || touches(x, y, 2)) continue;
          for (final (ux, uy) in map.neighborsOf(x, y)) {
            if (!free(ux, uy) || touches(ux, uy, 1) || touches(ux, uy, 2)) {
              continue;
            }
            map.owner[map.index(x, y)] = 2;
            map.owner[map.index(ux, uy)] = 2;
            state.activeWar = gc.ActiveWar(
              attackerSlot: 1,
              defenderSlot: 2,
              phase: gc.WarPhase.settlement,
              winnerSlot: 1,
              remainingClaim: claim,
              actingSlot: 1,
            );
            return (t: map.index(x, y), u: map.index(ux, uy));
          }
        }
      }
      fail('no border pair');
    }

    testWidgets('three tile states and a reason for every refusal', (
      tester,
    ) async {
      final controller = await game(tester);
      final state = controller.state;
      final (:t, :u) = claimSetup(state, 150);
      final w = state.map.width;

      final empty = AnnexView.of(state, const {});
      expect(empty.selectable, contains(t));
      expect(empty.selectable, isNot(contains(u)));
      expect(
        AnnexView.tapBlocker(state, const {}, u % w, u ~/ w),
        tr('uxw.annexNotBordering'),
      );
      final capital = state.realm(1);
      expect(
        AnnexView.tapBlocker(
          state,
          const {},
          capital.capitalX,
          capital.capitalY,
        ),
        tr('uxw.annexNotLoser', {'realm': realmName(2)}),
      );

      // Taking t leaves 50 T: u now borders the claim but costs 100 T.
      expect(warSettlementTap(controller, t % w, t ~/ w), isNull);
      expect(controller.settlementSelection, {t});
      final picked = AnnexView.of(state, {t});
      expect(picked.planned, {t});
      expect(picked.rest, 50);
      expect(
        warSettlementTap(controller, u % w, u ~/ w),
        tr('uxw.annexTooExpensive', {'cost': 100, 'free': 50}),
      );

      // Deselecting is a tap too.
      expect(warSettlementTap(controller, t % w, t ~/ w), isNull);
      expect(controller.settlementSelection, isEmpty);
    });

    testWidgets('the panel pre-fills the selection, names the count and '
        'finishes in one tap', (tester) async {
      final controller = await game(tester);
      final state = controller.state;
      final (:t, :u) = claimSetup(state, 300);
      await pumpPanel(tester, controller, textScale: 2);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(controller.settlementSelection, containsAll([t, u]));
      final count = AnnexView.of(
        state,
        controller.settlementSelection,
      ).plan.length;
      expect(find.text(tr('uxw.annexN', {'n': count})), findsOneWidget);
      expect(
        find.text(
          tr('uxw.claimProgress', {'value': count * 100, 'claim': 300}),
        ),
        findsOneWidget,
      );

      // Nothing chosen: everything in Taler.
      controller.clearSettlementSelection();
      await tester.pump();
      expect(find.text(tr('uxw.takeAllTaler')), findsOneWidget);
      await tester.tap(find.text(tr('uxw.autoSelect')));
      await tester.pump();
      expect(controller.settlementSelection, containsAll([t, u]));

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('war-claim-finish')));
      });
      // Annex, finish, the resumed turn, then the treaty report.
      final report = find.text(tr('war.peaceTreatyTitle'));
      for (var i = 0; i < 200 && report.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(report, findsOneWidget);
      expect(controller.state.activeWar, isNull);
      expect(controller.state.map.owner[t], 1);
      expect(controller.state.map.owner[u], 1);
      // The treaty report opened; no stale claim buttons behind it.
      expect(find.text(tr('uxw.autoSelect')), findsNothing);
    });
  });

  group('war start (M10)', () {
    Future<List<int>?> openSheet(
      WidgetTester tester, {
      required List<int> offered,
      Set<int> opponent = const {},
      double textScale = 1,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      List<int>? result;
      var done = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: pkTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showWarStartSheet(
                      context,
                      offered: offered,
                      opponent: opponent,
                      opponentAnswered: true,
                    );
                    done = true;
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      addTearDown(() => expect(done || result == null, isTrue));
      return result;
    }

    testWidgets('take the proposals in one tap; the result comes first', (
      tester,
    ) async {
      final offered = warStartHours(24);
      final day = offered.where(
        (ms) => DateTime.fromMillisecondsSinceEpoch(ms).hour >= 8,
      );
      final a = day.elementAt(2);
      final b = day.elementAt(4);
      await openSheet(tester, offered: offered, opponent: {a, b});
      expect(tester.takeException(), isNull);
      expect(find.text(tr('uxw.startEarliestCommon')), findsOneWidget);
      expect(find.text(tr('uxw.startNone')), findsOneWidget);
      // The opponent's hour is announced, not only colored.
      expect(
        find.bySemanticsLabel(RegExp(tr('uxw.semProposed'))),
        findsNWidgets(2),
      );

      await tester.tap(find.byKey(const ValueKey('war-start-take')));
      await tester.pump();
      expect(find.text(formatWarStartTime(a)), findsOneWidget);
      expect(find.text(tr('uxw.startConfirmN', {'n': 2})), findsOneWidget);
    });

    int nightHour(List<int> offered) => offered
        .skip(1)
        .firstWhere((ms) => DateTime.fromMillisecondsSinceEpoch(ms).hour < 6);

    testWidgets('night hours fold away', (tester) async {
      final offered = warStartHours(24);
      final night = nightHour(offered);
      await openSheet(tester, offered: offered);
      expect(find.byKey(ValueKey('war-start-$night')), findsNothing);
      final show = find.text(tr('uxw.startNightShow'));
      await tester.ensureVisible(show);
      await tester.pumpAndSettle();
      await tester.tap(show);
      await tester.pump();
      expect(find.byKey(ValueKey('war-start-$night')), findsOneWidget);
    });

    testWidgets('night hours show when the opponent proposed one', (
      tester,
    ) async {
      final offered = warStartHours(24);
      final night = nightHour(offered);
      await openSheet(tester, offered: offered, opponent: {night});
      expect(find.byKey(ValueKey('war-start-$night')), findsOneWidget);
    });

    testWidgets('no overflow at 390 dp and text scale 2', (tester) async {
      final offered = warStartHours(24);
      await openSheet(
        tester,
        offered: offered,
        opponent: {offered[3]},
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(tr('uxw.reminder')), findsOneWidget);
    });
  });

  testWidgets('"Wer führt dein Heer?" names each consequence', (tester) async {
    WarCommand? answer;
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await askWarCommand(
                context,
                declaration: tr('dec.warPlanEnemyDeclared', {'realm': 'X'}),
                canMobilize: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(tr('uxw.commandTitle')), findsOneWidget);
    for (final key in [
      'uxw.commandMeBody',
      'uxw.commandAiBodyPlan',
      'uxw.commandLaterBody',
    ]) {
      expect(find.text(tr(key)), findsOneWidget);
    }
    await tester.tap(find.text(tr('uxw.commandAi')));
    await tester.pumpAndSettle();
    expect(answer, WarCommand.computer);
  });

  testWidgets('an enemy army is attacked in two taps, a tap elsewhere '
      'drops the preview', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final state = gc
        .startGame(
          gc.newGame(
            gc.GameSetup(
              humans: [
                for (final (i, name) in ['Anna', 'Berta'].indexed)
                  gc.HumanPlayerSetup(
                    founderName: name,
                    gender: 1,
                    countrySlot: i + 1,
                    dorfName: name,
                  ),
              ],
              reformationYear: 1020,
              ottomanYear: 1040,
              seed: 7,
            ),
          ),
          gc.Rng(7),
        )
        .state;
    state.pendingDecisions.clear();
    final map = state.map;
    final y = state.realm(2).capitalY.clamp(1, map.height - 2);
    for (var x = 2; x < 14; x++) {
      final i = map.index(x, y);
      map.terrain[i] = gc.Terrain.ebene;
      map.owner[i] = x < 8 ? 1 : 2;
      map.building[i] = gc.Building.none;
    }
    for (final (slot, x) in [(1, 3), (2, 12)]) {
      state.realm(slot).troops
        ..clear()
        ..add(troop('Heer$slot', x, y, id: slot));
    }
    state.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      actingSlot: 2,
      movesLeft: {
        1: [4],
        2: [4],
      },
    )..actedSlots.add(1);
    state.recapBaselines[2] = state.prunedEventCount + state.events.length;
    state.rebuildTroopMarkers();
    final seat = _Seat(state);
    await tester.pumpWidget(
      MaterialApp(home: GameScreen.online(session: seat)),
    );
    late MapGame map0;
    for (var i = 0; i < 600; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      final widgets = find.byType(GameWidget<MapGame>).evaluate();
      if (widgets.isEmpty) continue;
      map0 = (widgets.first.widget as GameWidget<MapGame>).game!;
      if (map0.isLoaded) break;
    }
    expect(map0.isLoaded, isTrue);
    Future<void> tap(int x, int y) async {
      await tester.runAsync(() async {
        map0.onTileTap!(x, y);
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pump();
    }

    await tap(12, y); // select the own army
    await tap(3, y); // first tap on the enemy: preview only
    expect(map0.attackTargetTile?.call(), (3, y));
    expect(seat.sent, isEmpty);
    expect(find.text(tr('uxw.attackTapAgain')), findsOneWidget);

    await tap(6, y); // elsewhere: the preview goes, nothing marches
    expect(map0.attackTargetTile?.call(), isNull);
    expect(seat.sent, isEmpty);

    await tap(3, y);
    await tap(3, y); // second tap on the same army attacks
    expect(seat.sent.whereType<gc.WarMarch>(), hasLength(1));
    final march = seat.sent.whereType<gc.WarMarch>().single;
    expect((march.x, march.y), (3, y));
    expect(map0.attackTargetTile?.call(), isNull);
  });
}
