// Fork B helpers for the screenshot tour (not part of the test suite).
import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/strings.dart';

import 'shot.dart';

/// A developed game: the human seats are played by the AI script for
/// [turns] turns (so the realm grows, marries, builds, recruits), then
/// handed back to the humans. Wars the stand-in AI would start are skipped.
gc.GameState developedGame({
  List<int> slots = const [5],
  int turns = 30,
  int seed = 7,
}) {
  var state = freshGame(slots: slots, seed: seed);
  // Marry every human founder to a commoner so the dynasty grows without
  // inheriting a foreign realm.
  for (final slot in slots) {
    final founder = state.realm(slot).rulerId!;
    state = gc.applyAction(
      state,
      gc.MarryCommoner(slot: slot, personId: founder),
      gc.Rng(state.rngSeed),
    ).state;
  }
  for (var i = 0; i < turns; i++) {
    final slot = state.currentPlayer;
    final d = state.dynasty(slot);
    if (d.status == gc.DynastyStatus.human && state.activeWar == null) {
      final trial = state.copy();
      trial.dynasty(slot).status = gc.DynastyStatus.ai;
      final played = gc.runAiTurn(trial, slot, gc.Rng(trial.rngSeed)).state;
      played.dynasty(slot).status = gc.DynastyStatus.human;
      if (played.activeWar == null) state = played;
    }
    // Keep the human dynasties alive for the tour: no old-age deaths.
    for (final slot in slots) {
      for (final id in state.dynasty(slot).memberIds) {
        final p = state.persons[id];
        if (p != null && p.age > 38) p.age = 38;
      }
      final r = state.realm(slot);
      if (r.treasury < 1500) r.treasury = 1500;
      if (r.popularity < 65) r.popularity = 65;
    }
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed));
    if (ended.state.activeWar != null) {
      break;
    }
    var next = gc.advanceUntilHuman(
      ended.state,
      gc.Rng(ended.state.rngSeed),
    ).state;
    // Stopped on a human decision outside the human's turn (heir choice
    // …): take the default and play on to the human seat.
    for (var k = 0;
        k < 5 &&
            next.activeWar == null &&
            next.dynasty(next.currentPlayer).status != gc.DynastyStatus.human;
        k++) {
      next.pendingDecisions.clear();
      next = gc.advanceUntilHuman(next, gc.Rng(next.rngSeed)).state;
    }
    if (next.activeWar != null) {
      break;
    }
    if (next.events.any((e) => e.type == 'humansDefeated')) {
      break;
    }
    if (slots.any((s) => next.dynasty(s).status != gc.DynastyStatus.human)) {
      break;
    }
    // Keep one realm per human: stop before an inheritance hands a human
    // a second realm (its turns would interleave with the tour).
    if (next.realms.any(
      (r) =>
          !r.isVacant &&
          !slots.contains(r.slot) &&
          next.dynasty(r.slot).status == gc.DynastyStatus.human,
    )) {
      break;
    }
    // Births of human children wait for a name — accept the suggestion.
    next.pendingDecisions.removeWhere((d) => d.type == 'childName');
    state = next;
  }
  // Drop leftover decisions; the tour injects its own. End on the first
  // human's home realm (a human may rule inherited realms too).
  state.pendingDecisions.clear();
  for (var k = 0; k < 4 && state.currentPlayer != slots.first; k++) {
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed)).state;
    ended.pendingDecisions.clear();
    final next = gc.advanceUntilHuman(ended, gc.Rng(ended.rngSeed)).state;
    if (next.activeWar != null) break;
    next.pendingDecisions.clear();
    state = next;
  }
  for (final slot in slots) {
    final r = state.realm(slot);
    r.treasury = 3480 + slot * 7;
    r.popularity = 72;
  }
  return state;
}

MapGame mapGame(WidgetTester tester) =>
    (find.byType(GameWidget<MapGame>).evaluate().first.widget
            as GameWidget<MapGame>)
        .game!;

/// Captures the top-most popup, then taps the button labelled [press]
/// (or the last button).
Future<void> shotAndPress(
  WidgetTester tester,
  String title, {
  String? note,
  String? press,
}) async {
  await shot(tester, title, note: note);
  if (press != null && find.text(press).evaluate().isNotEmpty) {
    await tapText(tester, press, last: true);
    return;
  }
  final buttons = find
      .byWidgetPredicate((w) => w is FilledButton || w is TextButton)
      .evaluate();
  if (buttons.isNotEmpty) {
    await tester.tap(find.byWidget(buttons.last.widget), warnIfMissed: false);
    await settle(tester, rounds: 4);
  }
}

/// First tile (x, y) matching [test], scanning the map.
(int, int)? findTile(gc.GameState s, bool Function(int x, int y) test) {
  final m = s.map;
  for (var y = 0; y < m.height; y++) {
    for (var x = 0; x < m.width; x++) {
      if (test(x, y)) return (x, y);
    }
  }
  return null;
}

/// Tile of [slot] closest to its capital matching [test].
(int, int)? nearCapital(
  gc.GameState s,
  int slot,
  bool Function(int x, int y) test,
) {
  final r = s.realm(slot);
  (int, int)? best;
  var bestD = 1 << 30;
  final m = s.map;
  for (var y = 0; y < m.height; y++) {
    for (var x = 0; x < m.width; x++) {
      if (!test(x, y)) continue;
      final d = (x - r.capitalX).abs() + (y - r.capitalY).abs();
      if (d < bestD) {
        bestD = d;
        best = (x, y);
      }
    }
  }
  return best;
}

Future<void> tapTile(WidgetTester tester, int x, int y) async {
  mapGame(tester).onTileTap!(x, y);
  await settle(tester, rounds: 4);
}

Future<void> closeSheet(WidgetTester tester) async {
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  nav.popUntil((r) => r.isFirst);
  await settle(tester, rounds: 3);
}

/// Like [tour], but layout overflows (yellow/black stripes) are recorded
/// instead of failing the run — they are app findings, shown as-is.
final List<String> overflowFindings = [];

void btour(
  String name,
  String sectionName,
  Future<void> Function(WidgetTester) body,
) {
  tour(name, sectionName, (tester) async {
    final old = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (text.contains('overflowed')) {
        final where = details.informationCollector
                ?.call()
                .map((n) => n.toString())
                .firstWhere(
                  (l) => l.contains('lib/'),
                  orElse: () => '',
                ) ??
            '';
        // ignore: avoid_print
        print('OVERFLOW in $name [$section]: $text ${where.replaceAll('\n', ' ')}');
        return;
      }
      old?.call(details);
    };
    try {
      await body(tester);
    } finally {
      FlutterError.onError = old;
    }
  });
}

/// Dismisses dialogs by tapping a button INSIDE the top-most dialog (the
/// shared helper may hit "Runde beenden" behind a button-less dialog).
Future<void> dismissDialogs(WidgetTester tester, {int max = 20}) async {
  for (var i = 0; i < max; i++) {
    await settle(tester, rounds: 2);
    final dialogs = find.byWidgetPredicate(
      (w) => w is Dialog || w is AlertDialog || w is SimpleDialog,
    );
    if (dialogs.evaluate().isEmpty) return;
    final top = dialogs.last;
    final inside = find.descendant(
      of: top,
      matching: find.byWidgetPredicate(
        (w) =>
            w is FilledButton ||
            w is TextButton ||
            w is SimpleDialogOption ||
            w is ElevatedButton ||
            w is OutlinedButton,
      ),
    );
    if (inside.evaluate().isEmpty) {
      // ignore: avoid_print
      print('dialog without buttons: ${top.evaluate().first.widget}');
      return;
    }
    await tester.tap(inside.last, warnIfMissed: false);
    // Let the closing animation finish: a second tap on a fading dialog
    // falls through to the button underneath ("Runde beenden").
    await settle(tester, rounds: 6);
  }
}

/// Opens "Mein Reich" (the Info sheet) by tapping the HUD values.
Future<void> openMyRealm(WidgetTester tester) async {
  final hud = find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.hint == tr('game.hudOpenRealm'),
  );
  await tester.tap(hud.first, warnIfMissed: false);
  await settle(tester, rounds: 4);
}

/// Pumps the game and begins the turn, dismissing the turn-start popups.
Future<void> startGame(WidgetTester tester, gc.GameState s) async {
  await tester.pumpWidget(const SizedBox());
  await settle(tester, rounds: 1);
  await pumpGame(tester, s, startTurn: false);
  await tapIfShown(tester, tr('yourTurn'));
  await dismissDialogs(tester);
  await settle(tester, rounds: 4);
}
