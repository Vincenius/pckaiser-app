// Screenshot tour helpers — NOT part of the test suite (lives outside
// test/). Renders the app on a phone-sized surface with the real bundled
// fonts and writes captioned PNGs.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/screens/game_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/theme/pk_theme.dart';

final String outDir =
    Platform.environment['SHOT_DIR'] ??
    '${Platform.environment['HOME']}/Desktop/PCKaiser Screenshots';

const Size phone = Size(390, 844);
const double dpr = 3;

final rootKey = GlobalKey();
final Map<String, int> _counters = {};
bool _fontsLoaded = false;

/// Current section (e.g. "07 Handel") — one folder per section, numbered
/// within the section.
String section = '00 Allgemein';

Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  Future<ByteData> file(String path) async =>
      ByteData.view((await File(path).readAsBytes()).buffer);
  final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
    );
  final body = FontLoader(pkBodyFont);
  for (final f in ['Regular', 'Italic', 'SemiBold', 'Bold']) {
    body.addFont(file('assets/fonts/SourceSans3-$f.ttf'));
  }
  final title = FontLoader(pkTitleFont)
    ..addFont(file('assets/fonts/GrenzeGotisch-SemiBold.ttf'));
  final roboto = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(
      file('$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-$f.ttf'),
    );
  }
  // Phones fall back to a system font for symbols the bundled fonts lack
  // (⚔ …); the test engine has no system fonts, so load one explicitly.
  final symbols = FontLoader('AppleSymbols')
    ..addFont(file('/System/Library/Fonts/Apple Symbols.ttf'));
  await Future.wait([
    icons.load(),
    body.load(),
    title.load(),
    roboto.load(),
    symbols.load(),
  ]);
}

void setupPhone(WidgetTester tester) {
  debugDisableShadows = false;
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = phone * dpr;
  addTearDown(tester.view.reset);
  appLocale.value = 'de';
}

/// A screenshot test: fonts, phone surface, section. Restores the
/// painting debug flag the framework checks after the body.
void tour(String name, String sectionName, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await tester.runAsync(loadFonts);
    setupPhone(tester);
    section = sectionName;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// The app shell used by every screenshot: real theme, de locale, no
/// debug banner, capturable root.
Widget app(Widget home) => capturable(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: shotTheme(),
    locale: const Locale('de'),
    supportedLocales: const [Locale('de'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ),
);

/// pkTheme plus the symbol-font fallback (see [loadFonts]).
ThemeData shotTheme() {
  final base = pkTheme();
  const fallback = ['AppleSymbols'];
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamilyFallback: fallback),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: fallback),
    listTileTheme: base.listTileTheme.copyWith(
      titleTextStyle: base.listTileTheme.titleTextStyle?.copyWith(
        fontFamilyFallback: fallback,
      ),
      subtitleTextStyle: base.listTileTheme.subtitleTextStyle?.copyWith(
        fontFamilyFallback: fallback,
      ),
    ),
  );
}

/// Taps through whatever dialogs / bottom sheets are open (taps the last
/// button of the top-most one) until none is left.
Future<void> dismissPopups(WidgetTester tester, {int max = 30}) async {
  for (var i = 0; i < max; i++) {
    await settle(tester, rounds: 3);
    Finder? popup;
    for (final type in [AlertDialog, Dialog, BottomSheet]) {
      final f = find.byType(type);
      if (f.evaluate().isNotEmpty) {
        popup = f.last;
        break;
      }
    }
    if (popup == null) return;
    // Only buttons INSIDE the popup — a fading dialog must never pass the
    // tap through to "Runde beenden" underneath.
    final buttons = find.descendant(
      of: popup,
      matching: find.byWidgetPredicate(
        (w) => w is FilledButton || w is TextButton,
      ),
    );
    final safe = buttons.evaluate().where(
      (e) => find
          .descendant(of: find.byWidget(e.widget), matching: find.text(tr('endTurn')))
          .evaluate()
          .isEmpty,
    );
    if (safe.isEmpty) return;
    await tester.tap(find.byWidget(safe.last.widget), warnIfMissed: false);
    await settle(tester, rounds: 4);
  }
}

/// Wraps [app] so the whole screen (incl. dialogs/overlays) can be captured.
Widget capturable(Widget app) => RepaintBoundary(key: rootKey, child: app);

/// Lets real async work (file IO, image decoding) and fake time advance.
Future<void> settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Waits until the Flame map has loaded its tiles.
Future<MapGame?> waitForMap(WidgetTester tester) async {
  MapGame? game;
  for (var i = 0; i < 600 && (game == null || !game.isLoaded); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    final widgets = find.byType(GameWidget<MapGame>).evaluate();
    if (widgets.isNotEmpty) {
      game = (widgets.first.widget as GameWidget<MapGame>).game;
    }
  }
  // A few frames so camera moves and sprites settle.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return game;
}

String _slug(String s) => s
    .replaceAll(RegExp(r'[›>/:\\?*"<>|]'), '-')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Captures the screen with [title] (and optional [note]) as a caption
/// bar on top and writes `<section>/<nnn> <title>.png`.
Future<void> shot(WidgetTester tester, String title, {String? note}) async {
  await tester.pump(const Duration(milliseconds: 50));
  final n = _counters[section] = (_counters[section] ?? 0) + 1;
  final number = n.toString().padLeft(2, '0');
  final boundary =
      rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final w = image.width.toDouble();

    ui.Paragraph para(String text, double size, Color color, {bool bold = false}) {
      final b =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                fontFamily: pkBodyFont,
                fontSize: size,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            )
            ..pushStyle(ui.TextStyle(color: color))
            ..addText(text);
      return b.build()..layout(ui.ParagraphConstraints(width: w - 2 * 16 * dpr));
    }

    final head = para('$number  ·  $title', 15 * dpr, Colors.white, bold: true);
    final sub = note == null
        ? null
        : para(note, 12 * dpr, const Color(0xFFD9CBB0));
    final pad = 12 * dpr;
    final capH =
        pad * 2 + head.height + (sub == null ? 0 : sub.height + 4 * dpr);
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(
      Rect.fromLTWH(0, 0, w, capH),
      Paint()..color = const Color(0xFF1E1A16),
    );
    c.drawRect(
      Rect.fromLTWH(0, capH - 2 * dpr, w, 2 * dpr),
      Paint()..color = const Color(0xFFC9A227),
    );
    c.drawParagraph(head, Offset(16 * dpr, pad));
    if (sub != null) {
      c.drawParagraph(sub, Offset(16 * dpr, pad + head.height + 4 * dpr));
    }
    c.drawImage(image, Offset(0, capH), Paint());
    final out = await rec.endRecording().toImage(
      image.width,
      (image.height + capH).round(),
    );
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('$outDir/$section');
    await dir.create(recursive: true);
    await File(
      '${dir.path}/$number ${_slug(title)}.png',
    ).writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Taps the first widget showing [text] and settles.
Future<void> tapText(
  WidgetTester tester,
  String text, {
  bool last = false,
  int rounds = 4,
}) async {
  final f = find.text(text);
  final target = last ? f.last : f.first;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target, warnIfMissed: false);
  await settle(tester, rounds: rounds);
}

/// Like [tapText], but only when [text] is on screen: a single-human game
/// starts its turn by itself, without the handoff screen.
Future<void> tapIfShown(
  WidgetTester tester,
  String text, {
  int rounds = 4,
}) async {
  if (find.text(text).evaluate().isEmpty) {
    await settle(tester, rounds: rounds);
    return;
  }
  await tapText(tester, text, rounds: rounds);
}

/// Pops every route above the first one.
Future<void> popToRoot(WidgetTester tester) async {
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  nav.popUntil((r) => r.isFirst);
  await settle(tester, rounds: 4);
}

// --- Game helpers -----------------------------------------------------

/// A fresh modern game: humans on [slots] (names Anna, Bernd, …), seed 7.
gc.GameState freshGame({
  List<int> slots = const [5],
  int seed = 7,
  gc.Ruleset ruleset = gc.Ruleset.modern,
}) {
  const names = ['Anna', 'Bernd', 'Clara', 'Dieter'];
  var state = gc.newGame(
    gc.GameSetup(
      humans: [
        for (final (i, slot) in slots.indexed)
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
      ruleset: ruleset,
    ),
  );
  state = gc.startGame(state, gc.Rng(state.rngSeed)).state;
  if (state.dynasty(state.currentPlayer).status != gc.DynastyStatus.human) {
    state = gc.advanceUntilHuman(state, gc.Rng(state.rngSeed)).state;
  }
  return state;
}

/// Plays [turns] human turns without actions (AI plays the rest). Stops
/// early when a war is running. Lets the world fill with events, troops,
/// marriages and chronicles.
gc.GameState playTurns(gc.GameState state, int turns) {
  for (var i = 0; i < turns && state.activeWar == null; i++) {
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed));
    if (ended.state.activeWar != null) return ended.state;
    state = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
  }
  return state;
}

/// Pumps a local hot-seat GameScreen on [state] and waits for the map.
/// With [startTurn] the handoff blocker is confirmed and every turn-start
/// popup dismissed, so the plain map with HUD and menu bar remains.
Future<LocalGameSession> pumpGame(
  WidgetTester tester,
  gc.GameState state, {
  bool startTurn = true,
}) async {
  late LocalGameSession session;
  await tester.runAsync(() async {
    final tmp = await Directory.systemTemp.createTemp('shots');
    session = LocalGameSession('Screenshot', state, SaveService(tmp));
  });
  await tester.pumpWidget(app(GameScreen.create(session: session)));
  await waitForMap(tester);
  if (startTurn) {
    await tapIfShown(tester, tr('yourTurn'));
    await dismissPopups(tester);
    await settle(tester, rounds: 4);
  }
  return session;
}
