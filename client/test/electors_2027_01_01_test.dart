import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:material_ui/material_ui.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/theme/pk_theme.dart';
import 'package:pckaiser/widgets/campaign_sheet.dart';
import 'package:pckaiser/widgets/decisions.dart';
import 'package:pckaiser/widgets/event_feed.dart';
import 'package:pckaiser/widgets/menus.dart';

/// "Kaiser und Kurfürsten" in the Dynastie menu, the deposition dialogs and
/// the announcement of an election a year ahead.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_electors_');
    final before = appLocale.value;
    appLocale.value = 'de';
    addTearDown(() => appLocale.value = before);
  });
  tearDown(() => tmp.delete(recursive: true));

  /// Slot 1 is the player; electors are slots 1–5, slot 5 is Kaiser.
  Future<GameController> game(WidgetTester tester) async {
    late GameController c;
    await tester.runAsync(() async {
      c = GameController(
        await LocalGameSession.create(
          slotName: 'Test',
          setup: gc.GameSetup(
            humans: [
              gc.HumanPlayerSetup(
                founderName: 'Otto',
                gender: 0,
                countrySlot: 1,
                dorfName: 'A',
              ),
            ],
            reformationYear: 1050,
            ottomanYear: 1060,
            seed: 42,
          ),
          saves: SaveService(tmp),
        ),
      )..confirmHandoff();
    });
    final s = c.state;
    s.year = 1020;
    s.pendingDecisions.clear();
    s.kurfuerstenIds
      ..clear()
      ..addAll([for (var i = 1; i <= 5; i++) s.realm(i).rulerId!]);
    s.kaiserId = s.realm(5).rulerId;
    s.realm(5)
      ..popularity = 90
      ..treasury = 0;
    s.realm(1).treasury = 1000;
    return c;
  }

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext) show, {
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: pkTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => show(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(
    WidgetTester tester,
    GameController c, {
    double textScale = 1,
  }) async {
    await open(tester, (x) => showMiscMenu(x, c), textScale: textScale);
    final row = find.text(tr('uxm.electorsTitle'));
    await tester.scrollUntilVisible(row, 120);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('an elector demands the deposition and reads the result', (
    tester,
  ) async {
    final c = await game(tester);
    c.state.realm(5).popularity = 10;
    await openSheet(tester, c);
    expect(
      find.text(tr('uxm.electorSeats', {'n': 5, 'cap': 7}).toUpperCase()),
      findsOne,
    );
    await tester.tap(find.text(tr('uxm.demandDeposition')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('uxm.demandConfirmNoGifts')));
    // Saving takes several real file operations.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.state.kaiserId, isNull);
    expect(find.text(tr('ev.dramaDeposedOtherTitle')), findsOne);
  });

  testWidgets('cancelling the gifts demands nothing', (tester) async {
    final c = await game(tester);
    await openSheet(tester, c);
    await tester.tap(find.text(tr('uxm.demandDeposition')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('cancel')));
    await tester.pumpAndSettle();
    expect(c.state.lastDepositionYear, 0);
  });

  testWidgets('only electors see the demand; the pause names the year', (
    tester,
  ) async {
    final c = await game(tester);
    c.state.lastDepositionYear = 1018;
    await openSheet(tester, c);
    expect(find.textContaining('1023'), findsOne);
    c.state.kurfuerstenIds.removeAt(0);
    await tester.pumpWidget(const SizedBox());
    await openSheet(tester, c);
    expect(find.text(tr('uxm.demandDeposition')), findsNothing);
  });

  testWidgets('a finalist sees the rival and what counts, at 200 % text', (
    tester,
  ) async {
    final c = await game(tester);
    final s = c.state;
    s.kaiserId = null;
    s.activeElection = gc.ActiveElection(
      office: gc.Office.kaiser,
      finalistIds: [s.realm(1).rulerId!, s.realm(2).rulerId!],
      electorIds: List.of(s.kurfuerstenIds),
      votingYear: 1021,
    );
    await openSheet(tester, c, textScale: 2);
    expect(find.text(tr('uxm.negotiationYou')), findsOne);
    expect(tester.takeException(), isNull);
  });

  for (final (type, button) in const [
    ('depositionVote', 'dec.deposeVoteDepose'),
    ('depositionDefense', 'dec.bribeNone'),
  ]) {
    testWidgets('$type is asked and answered', (tester) async {
      final c = await game(tester);
      final s = c.state;
      final me = s.realm(1).rulerId!;
      final defending = type == 'depositionDefense';
      if (defending) s.kaiserId = me;
      final challenger = s.realm(2).rulerId!;
      s.depositionVote = gc.DepositionVote(
        kaiserId: s.kaiserId!,
        challengerId: challenger,
        electorIds: List.of(s.kurfuerstenIds),
        defended: !defending,
        votes: {challenger: true},
      );
      gc.advanceDeposition(s, gc.Rng(1), []);
      expect(s.pendingDecisions.single.type, type);
      await open(tester, (x) => promptDecisionsFor(x, c, 1));
      await tester.tap(find.text(tr(button)));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(c.state.pendingDecisions, isEmpty);
      expect(c.state.depositionVote, isNull);
    });
  }

  group('favourites', () {
    /// The player is Kaiser; the tribute of last year was 10,000 Taler.
    Future<GameController> kaiser(WidgetTester tester) async {
      final c = await game(tester);
      c.state
        ..kaiserId = c.state.realm(1).rulerId
        ..tributeLastYear = 10000;
      return c;
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets('the Kaiser grants a share, text at $scale', (tester) async {
        final c = await kaiser(tester);
        await openSheet(tester, c, textScale: scale);
        expect(find.text(tr('uxm.favouritesNone')), findsOne);
        final edit = find.text(tr('uxm.favouritesEdit'));
        await tester.ensureVisible(edit);
        await tester.pumpAndSettle();
        await tester.tap(edit);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final list = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ListView),
        );
        // At large text the sliders start below the visible part.
        Future<void> scrollTo(Finder target) async {
          for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
            await tester.drag(list, const Offset(0, -60));
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(target.first);
          await tester.pumpAndSettle();
        }

        await scrollTo(find.byType(Slider));
        await tester.tap(find.byType(Slider).first); // the middle: 50 %
        await tester.pumpAndSettle();
        expect(
          find.text(tr('uxm.favouritesKeepTaler', {'percent': 50, 'n': 5000})),
          findsOne,
        );
        // The next one stops at what is left.
        final second = find.byWidgetPredicate(
          (w) => w is Slider && w.value == 0,
        );
        await scrollTo(second);
        await tester.pumpAndSettle();
        final box = tester.getRect(second.first);
        await tester.tapAt(Offset(box.right - 30, box.center.dy));
        await tester.pumpAndSettle();
        expect(
          find.text(tr('uxm.favouritesKeepTaler', {'percent': 0, 'n': 0})),
          findsOne,
        );
        await tester.tap(find.text(tr('uxm.favouritesSave')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        expect(gc.decidedShares(c.state).values, [50, 50]);
        expect(c.canUndo, isTrue);
        await tester.pump(const Duration(seconds: 10));
      });
    }

    testWidgets('others read the shares but cannot change them', (
      tester,
    ) async {
      final c = await game(tester);
      c.state.favourites = gc.Favourites(
        kaiserId: c.state.kaiserId!,
        shares: {1: 15},
        nextShares: {1: 25},
        paid: {
          c.state.realm(1).rulerId!: {1020: 700},
        },
      );
      await openSheet(tester, c);
      expect(find.text(tr('uxm.favouritesEdit')), findsNothing);
      expect(
        find.text(
          tr('uxm.favouriteShareChange', {'before': 15, 'percent': 25}),
        ),
        findsOne,
      );
      expect(find.textContaining('700'), findsOne);
    });

    testWidgets('a challenger sees what an elector got', (tester) async {
      final c = await game(tester);
      c.state.favourites = gc.Favourites(
        kaiserId: c.state.kaiserId!,
        paid: {
          c.state.realm(2).rulerId!: {1020: 700},
        },
      );
      await openSheet(tester, c);
      await tester.ensureVisible(find.text(tr('uxm.demandDeposition')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('uxm.demandDeposition')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          tr('dec.favouriteTaler', {
            'years': gc.favouriteMemoryYears,
            'n': 700,
          }),
        ),
        findsOne,
      );
    });

    test('the news is big only for whom it concerns', () {
      gc.GameEvent set(Map<String, int> shares) => gc.GameEvent(
        year: 1020,
        slot: 5,
        type: 'favouritesSet',
        visibility: gc.EventVisibility.public,
        payload: {
          'name': 'Karl',
          'shares': shares,
          'before': {'1': 15, '2': 10},
        },
      );
      for (final locale in ['de', 'en']) {
        appLocale.value = locale;
        final text = describeEvent(set({'1': 15, '3': 20}));
        for (final part in ['Karl', '15', '20']) {
          expect(text, contains(part));
        }
        expect(text, isNot(contains('{')));
        expect(describeEvent(set({})), isNot(contains('{')));
      }
      final e = set({'1': 15, '3': 20});
      expect(
        [for (var s = 1; s <= 4; s++) isHeadlineFor(e, s)],
        [
          false, // unchanged
          true, // lost it
          true, // new
          false,
        ],
      );
    });
  });

  group('Landfrieden', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the Kaiser proclaims it, text at $scale', (tester) async {
        final c = await game(tester);
        c.state.kaiserId = c.state.realm(1).rulerId;
        await openSheet(tester, c, textScale: scale);
        final row = find.text(tr('uxm.landfriedenProclaim'));
        await tester.scrollUntilVisible(
          row,
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.textContaining('1027'), findsOne); // the next one
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(FilledButton).last);
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(c.state.landfrieden!.firstYear, 1021);
        expect(c.canUndo, isFalse);
        await tester.pump(const Duration(seconds: 10));
      });
    }

    gc.Landfrieden inForce(gc.GameState s, {Map<int, int>? outlaws}) =>
        s.landfrieden = gc.Landfrieden(
          kaiserId: s.kaiserId!,
          firstYear: 1019,
          lastYear: 1021,
          outlaws: outlaws,
        );

    testWidgets('everyone sees who is outlawed', (tester) async {
      final c = await game(tester);
      inForce(c.state, outlaws: {3: 1023});
      await openSheet(tester, c);
      await tester.scrollUntilVisible(
        find.text(tr('uxm.outlawUntil', {'year': 1023})),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(tr('uxm.landfriedenProclaim')), findsNothing);
    });

    for (final outlaw in [true, false]) {
      testWidgets('the Kaiser judges a breach: $outlaw', (tester) async {
        final c = await game(tester);
        final s = c.state..kaiserId = c.state.realm(1).rulerId;
        inForce(s);
        s.pendingDecisions.add(
          gc.PendingDecision(
            id: 'outlaw-2-1020',
            type: 'outlaw',
            decidingSlot: 1,
            payload: {'breakerSlot': 2, 'targetSlot': 3},
          ),
        );
        await open(tester, (x) => promptDecisionsFor(x, c, 1));
        await tester.tap(
          find.text(tr(outlaw ? 'dec.outlawYes' : 'dec.outlawNo')),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(gc.outlawedUntil(c.state, 2), outlaw ? 1023 : null);
        expect(c.state.pendingDecisions, isEmpty);
      });
    }

    testWidgets('the campaign sheet names the price before the war', (
      tester,
    ) async {
      final c = await game(tester);
      final s = c.state;
      // Any neighbour will do: slot 2 gets a tile next to slot 1.
      final map = s.map;
      for (var i = 0; i + 1 < map.owner.length; i++) {
        final x = i % map.width, y = i ~/ map.width;
        if (map.owner[i] == 1 &&
            x + 1 < map.width &&
            map.owner[i + 1] != 1 &&
            !map.isWaterAt(x + 1, y)) {
          map.owner[i + 1] = 2;
          break;
        }
      }
      s
          .realm(1)
          .troops
          .add(
            gc.Troop(
              name: 'T',
              men: 50,
              troopClass: 1,
              quality: 1,
              garrisonCounted: false,
              x: s.realm(1).capitalX,
              y: s.realm(1).capitalY,
            ),
          );
      Future<void> expectNote(String key, Map<String, Object?> params) async {
        await tester.pumpWidget(const SizedBox());
        await open(tester, (x) => showCampaignSheet(x, c));
        await tester.tap(find.text(realmName(2)).last);
        await tester.pumpAndSettle();
        final note = find.text(tr(key, params));
        await tester.scrollUntilVisible(
          note,
          80,
          scrollable: find.byType(Scrollable).last,
        );
        expect(note, findsOne);
      }

      await expectNote('menus.warPrice', {'pop': 5});
      inForce(s);
      await expectNote('menus.warBreaks', {'pop': 15});
      s.landfrieden!.outlaws[2] = 1023;
      await expectNote('menus.warPriceOutlaw', {'realm': realmName(2)});
    });

    test('every message is complete in both languages', () {
      for (final locale in ['de', 'en']) {
        appLocale.value = locale;
        for (final (type, payload) in <(String, Map<String, dynamic>)>[
          ('landfriedenProclaimed', {'name': 'K', 'from': 1021, 'until': 1023}),
          ('landfriedenEnded', {'name': 'K'}),
          (
            'landfriedenBroken',
            {'name': 'K', 'targetSlot': 2, 'byKaiser': false},
          ),
          (
            'landfriedenBroken',
            {'name': 'K', 'targetSlot': 2, 'byKaiser': true},
          ),
          ('outlawed', {'name': 'K', 'until': 1023}),
          ('breachPardoned', {'name': 'K'}),
        ]) {
          final text = describeEvent(
            gc.GameEvent(
              year: 1020,
              slot: 1,
              type: type,
              visibility: gc.EventVisibility.public,
              payload: payload,
            ),
          );
          expect(text, isNot(contains('{')), reason: type);
          expect(text, isNot(type));
        }
      }
    });
  });

  test('the announcement names both finalists and the year', () {
    final e = gc.GameEvent(
      year: 1020,
      slot: 0,
      type: 'electionStarted',
      visibility: gc.EventVisibility.public,
      payload: {
        'office': 'kaiser',
        'votingYear': 1021,
        'finalists': ['Otto', 'Karl'],
        'finalistSlots': [1, 2],
      },
    );
    for (final locale in ['de', 'en']) {
      appLocale.value = locale;
      final text = describeEvent(e);
      for (final part in ['1021', 'Otto', 'Karl']) {
        expect(text, contains(part));
      }
      expect(text, isNot(contains('{')));
    }
    expect(isHeadlineFor(e, 3), isTrue);
  });
}
