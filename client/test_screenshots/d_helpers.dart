// Fork D helpers: state builders for war / crisis screenshots.
import 'dart:io';

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/services.dart';
import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';
import 'package:pckaiser/widgets/war_panel.dart';

import 'shot.dart';

/// Connects [slot] with its nearest realm by claiming the free land on
/// the straight path between both royal seats (first half to [slot],
/// second half to the other). Returns the neighbour's slot.
int makeNeighbors(gc.GameState state, int slot, {int? target}) {
  final me = state.realm(slot);
  final candidates = [
    for (final r in state.realms)
      if (r.slot != slot && !r.isVacant && (target == null || r.slot == target))
        r,
  ]..sort(
      (a, b) => _dist(a, me).compareTo(_dist(b, me)),
    );
  for (final other in candidates) {
    final copy = state.map.owner.toList();
    final counts = [me.tileCount.toList(), other.tileCount.toList()];
    final path = _path(me.capitalX, me.capitalY, other.capitalX, other.capitalY);
    final free = [
      for (final (x, y) in path)
        if (state.map.ownerAt(x, y) == gc.World.niemand &&
            !state.map.isWaterAt(x, y))
          (x, y),
    ];
    for (final (i, (x, y)) in free.indexed) {
      final owner = i < free.length / 2 ? slot : other.slot;
      state.map.owner[state.map.index(x, y)] = owner;
      state.realm(owner).tileCount[gc.Building.none]++;
    }
    if (state.map.realmNeighbors(slot).contains(other.slot)) return other.slot;
    // Undo and try the next one.
    state.map.owner.setAll(0, copy);
    me.tileCount.setAll(0, counts[0]);
    other.tileCount.setAll(0, counts[1]);
  }
  throw StateError('no neighbour reachable');
}

int _dist(gc.Realm a, gc.Realm b) =>
    (a.capitalX - b.capitalX).abs() + (a.capitalY - b.capitalY).abs();

List<(int, int)> _path(int x0, int y0, int x1, int y1) {
  final out = <(int, int)>[];
  var x = x0, y = y0;
  while (x != x1 || y != y1) {
    final dx = x1 - x, dy = y1 - y;
    if (dx.abs() >= dy.abs()) {
      x += dx.sign;
    } else {
      y += dy.sign;
    }
    out.add((x, y));
  }
  return out;
}

/// The own tile of [slot] closest to [other]'s royal seat.
(int, int) borderTile(gc.GameState state, int slot, int other) {
  final target = state.realm(other);
  (int, int)? best;
  var bestD = 1 << 30;
  final map = state.map;
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      if (map.ownerAt(x, y) != slot) continue;
      final d = (x - target.capitalX).abs() + (y - target.capitalY).abs();
      if (d < bestD) {
        bestD = d;
        best = (x, y);
      }
    }
  }
  return best!;
}

gc.Troop troop(
  String name,
  int men,
  int cls,
  (int, int) at, {
  int quality = gc.TroopQuality.regular,
}) => gc.Troop(
  name: name,
  men: men,
  troopClass: cls,
  quality: quality,
  garrisonCounted: false,
  x: at.$1,
  y: at.$2,
);

/// Gives [slot] three units at its border with [enemy], and [enemy] a
/// defending unit at its own border tile.
void armUp(gc.GameState state, int slot, int enemy, {int enemyMen = 60}) {
  final mine = borderTile(state, slot, enemy);
  final theirs = borderTile(state, enemy, slot);
  final own = state.realm(slot);
  own.treasury = 4000;
  own.troops.addAll([
    troop('1. Fußvolk', 120, gc.TroopClass.infanterie, mine),
    troop('Reiterei', 80, gc.TroopClass.kavallerie, mine),
    troop('Kanonen', 40, gc.TroopClass.artillerie, (own.capitalX, own.capitalY)),
  ]);
  state.realm(enemy).troops.addAll([
    troop('Landwehr', enemyMen, gc.TroopClass.infanterie, theirs),
  ]);
}

/// A modern game where the AI script also plays the human seats (status
/// flipped for their turns) until [untilYear]: realms grow, build and
/// recruit like in a real game, so borders and armies exist.
gc.GameState grownGame(
  List<int> humans, {
  int untilYear = 1010,
  int seed = 7,
  gc.MapSize mapSize = gc.MapSize.mittel,
}) {
  const names = ['Anna', 'Bernd', 'Clara', 'Dieter'];
  var state = gc.newGame(
    gc.GameSetup(
      humans: [
        for (final (i, slot) in humans.indexed)
          gc.HumanPlayerSetup(
            founderName: names[i],
            gender: i.isEven ? 1 : 0,
            countrySlot: slot,
            dorfName: '${names[i]}dorf',
          ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: seed,
      mapSize: mapSize,
      realmCount: mapSize.defaultRealmCount,
    ),
  );
  state = gc.startGame(state, gc.Rng(state.rngSeed)).state;
  state = gc.advanceUntilHuman(state, gc.Rng(state.rngSeed)).state;
  var guard = 0;
  while (state.year < untilYear && guard++ < 200) {
    final slot = state.currentPlayer;
    state.dynasty(slot).status = gc.DynastyStatus.ai;
    final acted = gc.runAiTurn(state, slot, gc.Rng(state.rngSeed)).state;
    acted.dynasty(slot).status = gc.DynastyStatus.human;
    if (acted.activeWar != null) {
      state.dynasty(slot).status = gc.DynastyStatus.human;
      break;
    }
    final ended = gc.completeTurn(acted, gc.Rng(acted.rngSeed));
    if (ended.state.activeWar != null) {
      state = ended.state;
      break;
    }
    state = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
    if (state.activeWar != null) break;
  }
  return state;
}

/// Taps the handoff button and works through every turn-start popup,
/// waiting for each to be gone before the next tap (no tap falls through
/// to the map).
Future<void> beginTurn(WidgetTester tester) async {
  await tapIfShown(tester, tr('yourTurn'));
  await closePopups(tester);
}

bool popupOpen() =>
    find.byType(Dialog).evaluate().isNotEmpty ||
    find.byType(AlertDialog).evaluate().isNotEmpty;

/// Closes dialogs by tapping their last button, one at a time. The turn
/// report answers its open decisions first (primary button of the first
/// card) — its footer only scrolls while one is open; the war command
/// card ("Wer führt dein Heer?") is answered with "Ich führe selbst".
Future<void> closePopups(WidgetTester tester, {int max = 20}) async {
  for (var i = 0; i < max; i++) {
    await settle(tester, rounds: 6);
    if (!popupOpen()) return;
    if (await answerPopup(tester)) continue;
    final dialog = find.byType(Dialog).evaluate().isNotEmpty
        ? find.byType(Dialog).last
        : find.byType(AlertDialog).last;
    final buttons = find.descendant(
      of: dialog,
      matching: find.byWidgetPredicate(
        (w) => w is FilledButton || w is TextButton || w is OutlinedButton,
      ),
    );
    if (buttons.evaluate().isEmpty) return;
    await tester.tap(buttons.last, warnIfMissed: false);
    await settle(tester, rounds: 6);
  }
}

/// Answers a popup that has no plain "close" button: an open decision in
/// the turn report (its first primary button) or the war command card.
/// Returns whether it tapped something.
Future<bool> answerPopup(WidgetTester tester) async {
  Finder? target;
  final command = find.byKey(const ValueKey('war-command-me'));
  if (command.evaluate().isNotEmpty) {
    target = command;
  } else if (find
      .byKey(const ValueKey('report-footer-open'))
      .evaluate()
      .isNotEmpty) {
    final yes = find.descendant(
      of: find.byType(Dialog).last,
      matching: find.byType(FilledButton),
    );
    if (yes.evaluate().isNotEmpty) target = yes.first;
  }
  if (target == null) return false;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target, warnIfMissed: false);
  await settle(tester, rounds: 6);
  return true;
}

MapGame mapGame(WidgetTester tester) =>
    (find.byType(GameWidget<MapGame>).evaluate().first.widget
            as GameWidget<MapGame>)
        .game!;

/// Points the camera at tile [x],[y] with [zoom].
Future<void> look(WidgetTester tester, int x, int y, {double zoom = 1.0}) async {
  final g = mapGame(tester);
  g.camera.viewfinder.zoom = zoom;
  g.centerOnTile(x, y);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

GameController warController(WidgetTester tester) =>
    tester.widget<WarPanel>(find.byType(WarPanel)).controller;

/// Pumps the game screen on [state] without starting the turn.
Future<LocalGameSession> openGame(WidgetTester tester, gc.GameState state) async {
  await tester.runAsync(loadSymbolFallback);
  // A fresh tree: a second game in the same test must not reuse the old
  // GameScreen state.
  await tester.pumpWidget(const SizedBox());
  late LocalGameSession session;
  await tester.runAsync(() async {
    final tmp = await Directory.systemTemp.createTemp('shots');
    session = LocalGameSession('Screenshot', state, SaveService(tmp));
  });
  await tester.pumpWidget(
    app(withSymbols(GameScreen.create(session: session))),
  );
  await waitForMap(tester);
  return session;
}

/// Taps map tile [x],[y] through the real Flame tap path.
Future<void> tapTile(WidgetTester tester, int x, int y, {int rounds = 8}) async {
  final g = mapGame(tester);
  final p = g.camera.localToGlobal(
    Vector2((x + 0.5) * tileSize, (y + 0.5) * tileSize),
  );
  final rect = tester.getRect(find.byType(GameWidget<MapGame>));
  await tester.tapAt(rect.topLeft + Offset(p.x, p.y));
  await settle(tester, rounds: rounds);
}

/// Nearest tile of [slot] to [x],[y] matching [test].
(int, int)? nearestTile(
  gc.GameState state,
  int slot,
  int x,
  int y,
  bool Function(int x, int y) test,
) {
  (int, int)? best;
  var bestD = 1 << 30;
  final map = state.map;
  for (var ty = 0; ty < map.height; ty++) {
    for (var tx = 0; tx < map.width; tx++) {
      if (map.ownerAt(tx, ty) != slot || !test(tx, ty)) continue;
      final d = (tx - x).abs() + (ty - y).abs();
      if (d < bestD) {
        bestD = d;
        best = (tx, ty);
      }
    }
  }
  return best;
}

bool _symbolsLoaded = false;

/// Fallback for symbols the bundled fonts lack (⚔, ✓ …) — a phone gets
/// them from its system fonts.
Future<void> loadSymbolFallback() async {
  if (_symbolsLoaded) return;
  _symbolsLoaded = true;
  Future<ByteData> bytes(String path) =>
      File(path).readAsBytes().then((b) => ByteData.view(b.buffer));
  await (FontLoader('AppleSymbols')
        ..addFont(bytes('/System/Library/Fonts/Apple Symbols.ttf')))
      .load();
  await (FontLoader('AppleColorEmoji')
        ..addFont(bytes('/System/Library/Fonts/Apple Color Emoji.ttc')))
      .load();
}

const symbolFallback = ['AppleSymbols', 'AppleColorEmoji'];

TextStyle? _fb(TextStyle? s) =>
    s?.copyWith(fontFamilyFallback: symbolFallback);

ButtonStyle? _fbButton(ButtonStyle? b) {
  final t = b?.textStyle;
  if (b == null || t == null) return b;
  return b.copyWith(
    textStyle: WidgetStateProperty.resolveWith((states) => _fb(t.resolve(states))),
  );
}

/// The theme with the symbol fonts as fallback on every text style the
/// app's theme sets (text themes and component themes).
ThemeData symbolTheme(ThemeData t) => t.copyWith(
  textTheme: t.textTheme.apply(fontFamilyFallback: symbolFallback),
  primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: symbolFallback),
  chipTheme: t.chipTheme.copyWith(
    labelStyle: _fb(t.chipTheme.labelStyle),
    secondaryLabelStyle: _fb(t.chipTheme.secondaryLabelStyle),
  ),
  dialogTheme: t.dialogTheme.copyWith(
    titleTextStyle: _fb(t.dialogTheme.titleTextStyle),
    contentTextStyle: _fb(t.dialogTheme.contentTextStyle),
  ),
  listTileTheme: t.listTileTheme.copyWith(
    titleTextStyle: _fb(t.listTileTheme.titleTextStyle),
    subtitleTextStyle: _fb(t.listTileTheme.subtitleTextStyle),
  ),
  filledButtonTheme: FilledButtonThemeData(style: _fbButton(t.filledButtonTheme.style)),
  textButtonTheme: TextButtonThemeData(style: _fbButton(t.textButtonTheme.style)),
  outlinedButtonTheme: OutlinedButtonThemeData(style: _fbButton(t.outlinedButtonTheme.style)),
  elevatedButtonTheme: ElevatedButtonThemeData(style: _fbButton(t.elevatedButtonTheme.style)),
  tooltipTheme: t.tooltipTheme.copyWith(textStyle: _fb(t.tooltipTheme.textStyle)),
  snackBarTheme: t.snackBarTheme.copyWith(contentTextStyle: _fb(t.snackBarTheme.contentTextStyle)),
);

/// [home] with a theme whose text styles fall back to the symbol fonts.
Widget withSymbols(Widget home) => Builder(
  builder: (context) => Theme(
    data: symbolTheme(Theme.of(context)),
    child: DefaultTextStyle.merge(
      style: const TextStyle(fontFamilyFallback: symbolFallback),
      child: home,
    ),
  ),
);


/// Clears the war selection, then taps the own army on [x],[y].
Future<void> selectAt(WidgetTester tester, int x, int y) async {
  warController(tester).selectWarUnit(null);
  await settle(tester, rounds: 2);
  await tapTile(tester, x, y);
}
