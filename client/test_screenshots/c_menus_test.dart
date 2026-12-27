// Screenshot tour, fork C: the four action menus of the bottom bar
// (Handel, Militär, Spionage, Dynastie) with every sub-sheet and dialog.
import 'dart:math' as math;

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';

import 'shot.dart';

const int me = 5;

gc.GameState _apply(gc.GameState s, gc.PlayerAction a) {
  try {
    return gc.applyAction(s, a, gc.Rng(s.rngSeed)).state;
  } on gc.ActionException catch (e) {
    // ignore: avoid_print
    print('action ${a.runtimeType} failed: ${e.message}');
    return s;
  }
}

/// Like [playTurns], but the human answers every pending decision with
/// yes first (marriage offers accepted), so the house grows.
gc.GameState playYes(gc.GameState state, int turns) {
  for (var i = 0; i < turns && state.activeWar == null; i++) {
    for (final d in [...state.pendingDecisions]) {
      if (d.decidingSlot != me) continue;
      for (final choice in [
        {'accept': true},
        <String, dynamic>{},
      ]) {
        try {
          state = gc
              .applyAction(
                state,
                gc.ResolveDecision(slot: me, decisionId: d.id, choice: choice),
                gc.Rng(state.rngSeed),
              )
              .state;
          break;
        } on Object {
          // try the next shape
        }
      }
    }
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed));
    if (ended.state.activeWar != null) return ended.state;
    state = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
  }
  // The house may hold a second realm by now: hand the turn on to Sachsen.
  for (var i = 0; i < 6 && state.currentPlayer != me; i++) {
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed));
    state = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
  }
  // Inherited realms of the house play as computer realms here, so the
  // screenshots stay on Sachsen without seat choices or handoffs.
  for (final r in state.realms) {
    final d = state.dynasty(r.slot);
    if (r.slot != me && d.status == gc.DynastyStatus.human) {
      d.status = gc.DynastyStatus.ai;
      d.humanPlayer = null;
    }
  }
  state.pendingDecisions.clear();
  return state;
}

/// Mid-game (Anno 1020) with money, harvest, harbors, troops, a Kaiser
/// pot, a second seat-capable town and an intel report.
gc.GameState richState({int? mergeNeighbor, int? humanNeighbor}) {
  var s = playYes(freshGame(slots: [me]), 32);
  // ignore: avoid_print
  print('RICH year ${s.year} war ${s.activeWar != null} cur ${s.currentPlayer} '
      'humans ${[for (final r in s.realms) if (s.dynasty(r.slot).status == gc.DynastyStatus.human) r.slot]}');
  var r = s.realm(me);
  r.treasury = 40000;
  r.troopCapacity = math.max(r.troopCapacity, 900);
  r.popularity = math.max(r.popularity, 70);
  r.population = math.max(r.population, 1500);
  gc.GameState recruit(gc.GameState st, gc.PlayerAction a) {
    st.realm(me).recruitedThisTurn = 0;
    return _apply(st, a);
  }
  s = recruit(
    s,
    gc.RecruitTroops(
      slot: me,
      men: 60,
      troopClass: gc.TroopClass.infanterie,
      name: 'Leibgarde',
    ),
  );
  s = recruit(
    s,
    gc.RecruitTroops(
      slot: me,
      men: 40,
      troopClass: gc.TroopClass.kavallerie,
      name: 'Reiterei 1',
    ),
  );
  s = recruit(
    s,
    gc.RecruitTroops(
      slot: me,
      men: 30,
      troopClass: gc.TroopClass.infanterie,
      name: 'Infanterie 1',
    ),
  );
  s = _apply(s, gc.HireSoeldner(slot: me, men: 50, name: 'Söldner 1'));
  final target = s.map.realmNeighbors(me).first;
  s = _apply(
    s,
    gc.SpyMission(
      slot: me,
      targetSlot: target,
      agents: 10,
      spyKind: gc.SpyKind.economy,
    ),
  );
  r = s.realm(me);
  r.treasury = 40000;
  r.grainHarvest = 420;
  r.livestockHarvest = 260;
  r.soldGrainThisTurn = false;
  r.soldCattleThisTurn = false;
  r.tileCount[gc.Building.hafen] = math.max(r.tileCount[gc.Building.hafen], 2);
  r.recruitedThisTurn = 0;
  s.kaiserId = r.rulerId;
  s.kaiserPot = 2600;
  // A town besides the capital, so "Sitz verlegen" has a candidate.
  final map = s.map;
  for (var i = 0; i < map.owner.length; i++) {
    final x = i % map.width, y = i ~/ map.width;
    if (map.owner[i] == me &&
        !(x == r.capitalX && y == r.capitalY) &&
        map.building[i] != gc.Building.none &&
        map.building[i] != gc.Building.hafen) {
      map.building[i] = gc.Building.stadt;
      break;
    }
  }
  if (mergeNeighbor != null) {
    final d = s.dynasty(mergeNeighbor);
    d.status = gc.DynastyStatus.human;
    d.humanPlayer = s.dynasty(me).humanPlayer;
  }
  if (humanNeighbor != null) {
    final d = s.dynasty(humanNeighbor);
    d.status = gc.DynastyStatus.human;
    d.humanPlayer = (s.dynasty(me).humanPlayer ?? 0) + 7;
  }
  return s;
}

/// Pumps the game and starts the turn, closing the turn-start popups
/// with buttons INSIDE them only (never the screen's end-turn button).
Future<void> startGame(WidgetTester t, gc.GameState state) async {
  await pumpGame(t, state, startTurn: false);
  await tapIfShown(t, tr('yourTurn'));
  for (var i = 0; i < 30; i++) {
    await settle(t, rounds: 2);
    Finder within(Type popup) => find.descendant(
      of: find.byType(popup),
      matching: find.byWidgetPredicate(
        (w) => w is FilledButton || w is TextButton,
      ),
    );
    final buttons = [
      ...within(Dialog).evaluate(),
      ...within(AlertDialog).evaluate(),
      ...within(BottomSheet).evaluate(),
    ];
    if (buttons.isEmpty) break;
    final label = find
        .descendant(
          of: find.byWidget(buttons.last.widget),
          matching: find.byType(Text),
        )
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .join('/');
    if (label.contains(tr('endTurn'))) {
      // ignore: avoid_print
      print('START: popup with end-turn button left open; popping it');
      break;
    }
    await t.tap(find.byWidget(buttons.last.widget), warnIfMissed: false);
  }
  await popToRoot(t);
  await settle(t, rounds: 4);
}

/// Waits until the busy overlay (spinner outside dialogs) is gone.
Future<void> waitIdle(WidgetTester t) async {
  for (var i = 0; i < 60; i++) {
    final spinners = find.byType(CircularProgressIndicator).evaluate().length;
    final inDialogs = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(CircularProgressIndicator),
        )
        .evaluate()
        .length;
    if (spinners == inDialogs) break;
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 20));
  }
  await t.pump(const Duration(milliseconds: 300));
}

/// Waits for the suspense dialog (spinner) to appear.
Future<void> awaitSuspense(WidgetTester t) async {
  for (var i = 0;
      i < 40 &&
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(CircularProgressIndicator),
              )
              .evaluate()
              .isEmpty;
      i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 20));
  }
}

/// Lets the suspense beat run out and the answer fade in.
/// The action itself does real IO (auto-save), so real time must pass
/// too until the spinner has gone.
Future<void> revealSuspense(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 1000));
  final spinner = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(CircularProgressIndicator),
  );
  for (var i = 0; i < 60 && spinner.evaluate().isNotEmpty; i++) {
    await settle(t, rounds: 1);
  }
  await t.pump(const Duration(milliseconds: 400));
  await settle(t, rounds: 2);
}

Finder inSheet(Finder f) =>
    find.descendant(of: find.byType(BottomSheet), matching: f);

Future<void> tapIn(WidgetTester t, String text, {int rounds = 4}) async {
  final f = inSheet(find.text(text));
  final scroll = inSheet(find.byType(Scrollable));
  if (f.evaluate().isEmpty &&
      find.text(text).evaluate().isEmpty &&
      scroll.evaluate().isNotEmpty) {
    await t.scrollUntilVisible(f, 150, scrollable: scroll.first);
  }
  final target = f.evaluate().isNotEmpty ? f.first : find.text(text).first;
  await t.ensureVisible(target);
  await t.pump();
  await t.tap(target, warnIfMissed: false);
  await settle(t, rounds: rounds);
}

/// Taps the confirm (last FilledButton) of the open bottom sheet.
Future<void> sheetConfirm(WidgetTester t) async {
  await t.tap(inSheet(find.byType(FilledButton)).last, warnIfMissed: false);
  await settle(t, rounds: 4);
}

Future<void> dialogButton(WidgetTester t, String text) async {
  final f = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text(text),
  );
  await t.tap(f.last, warnIfMissed: false);
  await settle(t, rounds: 4);
}

MapGame mapGame(WidgetTester t) =>
    (find.byType(GameWidget<MapGame>).evaluate().first.widget
            as GameWidget<MapGame>)
        .game!;

/// Taps tile (x, y) on the map: centers it, then taps its screen spot
/// (the camera may be clamped at the map edge).
Future<void> tapTile(WidgetTester t, int x, int y) async {
  final game = mapGame(t);
  game.centerOnTile(x, y);
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  final vf = game.camera.viewfinder;
  final zoom = vf.zoom;
  final center = t.getCenter(find.byType(GameWidget<MapGame>));
  final at = Offset(
    center.dx + ((x + 0.5) * tileSize - vf.position.x) * zoom,
    center.dy + ((y + 0.5) * tileSize - vf.position.y) * zoom,
  );
  await t.tapAt(at);
  await settle(t, rounds: 3);
}

/// Leaves a map pick: the close button (tooltip "Abbrechen") of the
/// target bar, or the "Abbrechen" text of a confirm bar.
Future<void> cancelPick(WidgetTester t) async {
  final icon = find.byTooltip(tr('cancel'));
  final text = find.text(tr('cancel'));
  final target = icon.evaluate().isNotEmpty
      ? icon.first
      : text.evaluate().isNotEmpty
      ? text.first
      : null;
  if (target == null) return;
  await t.tap(target, warnIfMissed: false);
  await settle(t, rounds: 3);
}

Future<void> openBar(WidgetTester t, String key) async {
  await popToRoot(t);
  await tapText(t, tr(key));
}

/// Own tiles of [slot] other than the capital, without troops or ships.
List<(int, int)> ownFreeTiles(gc.GameState s, int slot) {
  final r = s.realm(slot);
  final map = s.map;
  return [
    for (var i = 0; i < map.owner.length; i++)
      if (map.owner[i] == slot)
        if ((i % map.width, i ~/ map.width) case (final x, final y)
            when !(x == r.capitalX && y == r.capitalY) &&
                !r.troops.any((t) => t.x == x && t.y == y) &&
                !r.ships.any((sh) => sh.x == x && sh.y == y))
          (x, y),
  ];
}

/// Like [tour], but layout overflows (real UI findings on 390 dp) are
/// logged instead of failing the run.
void ctour(String name, String sec, Future<void> Function(WidgetTester) body) =>
    tour(name, sec, (t) async {
      final original = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.exceptionAsString();
        if (text.contains('overflowed') ||
            text.contains('deactivated widget') ||
            text.contains('called during build')) {
          final where = RegExp(r'lib/[\w/]+\.dart:\d+')
              .firstMatch(details.toString())
              ?.group(0);
          final kind = text.contains('overflowed') ? 'OVERFLOW' : 'UI-ERROR';
          // ignore: avoid_print
          print('$kind [$section]: ${text.split('\n').first} at $where');
          return;
        }
        original?.call(details);
      };
      try {
        await body(t);
      } finally {
        FlutterError.onError = original;
      }
    });

void main() {
  // ---------------------------------------------------------------- Handel
  ctour('Handel', '07 Handel', (t) async {
    final probe = richState();
    final merge = probe.map.realmNeighbors(me).first;
    final state = richState(mergeNeighbor: merge);
    await startGame(t, state);
    final recipient = gc.transferableSlots(state, me).first;
    // Tiles go only to a bordering foreign realm.
    final neighbors = state.map.realmNeighbors(me);
    final tileRecipient = gc
        .transferableSlots(state, me)
        .firstWhere(neighbors.contains, orElse: () => recipient);

    await tapText(t, tr('commerce'));
    await shot(
      t,
      'Handel – Menü',
      note: 'Einnahmen, Markt, andere Reiche; ganz unten nach einer '
          'Trennlinie „Reich und Land abgeben“ (endgültig, in Zinnoberrot)',
    );

    await tapIn(t, tr('taxes'));
    await shot(
      t,
      'Handel › Steuern › Steuersatz',
      note: 'Schieberegler mit Vorschau von Einnahmen und Beliebtheit',
    );

    await openBar(t, 'commerce');
    await tapIn(t, tr('sellGrain'));
    await shot(t, 'Handel › Getreide verkaufen › Menge',
        note: 'Überschuss zum Marktpreis verkaufen');

    await openBar(t, 'commerce');
    await tapIn(t, tr('sellCattle'));
    await shot(t, 'Handel › Vieh verkaufen › Menge');

    await openBar(t, 'commerce');
    await tapIn(t, tr('investShips'));
    await shot(t, 'Handel › In Schiffe investieren › Betrag',
        note: 'Obergrenze hängt von der Zahl der Häfen ab');

    await openBar(t, 'commerce');
    await tapIn(t, tr('menus.sendMoney'));
    await shot(t, 'Handel › Geld senden › Empfänger wählen',
        note: 'Reichsauswahl: Wappen, Herrscher und Spieler; Suchfeld ab '
            '12 Reichen');
    await tapIn(t, realmName(recipient));
    await shot(t, 'Handel › Geld senden › Betrag',
        note: 'Startet bei 0, damit nichts aus Versehen verschenkt wird');
    // Pick a sum with "+" so the confirm is enabled.
    final plus = inSheet(find.byIcon(Icons.add));
    if (plus.evaluate().isNotEmpty) {
      for (var i = 0; i < 3; i++) {
        await t.tap(plus.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 50));
      }
    }
    await settle(t, rounds: 2);
    await sheetConfirm(t);
    await shot(t, 'Handel › Geld senden › Bestätigung',
        note: 'Nennt Betrag und Empfänger vor dem Senden');
    await dialogButton(t, tr('cancel'));

    await openBar(t, 'commerce');
    await tapIn(t, tr('menus.mergeWith', {'realm': realmName(merge)}));
    await shot(t, 'Handel › Reiche zusammenlegen › Bestätigung',
        note: 'Nur für eigene Nachbarreiche; endgültig');
    await dialogButton(t, tr('cancel'));

    await openBar(t, 'commerce');
    await tapIn(t, tr('menus.transferTiles'));
    await shot(t, 'Handel › Felder übertragen › Empfänger wählen',
        note: 'Reiche ohne gemeinsame Grenze sind gesperrt');
    await tapIn(t, realmName(tileRecipient));
    await shot(t, 'Handel › Felder übertragen › Felder auf der Karte wählen',
        note: 'Zielleiste oben; eigene Felder an der Grenze antippen');
    final tiles = ownFreeTiles(state, me)
        .where((p) => state.map.bordersSlot(p.$1, p.$2, tileRecipient));
    for (final (x, y) in tiles.take(2)) {
      await tapTile(t, x, y);
    }
    await shot(t, 'Handel › Felder übertragen › Felder ausgewählt',
        note: 'Auswahl weiß umrandet; die Leiste unten nennt die Zahl im '
            'Knopf');
    await cancelPick(t);

    // Sell the grain, then the menu shows the entry as used.
    await openBar(t, 'commerce');
    await tapIn(t, tr('sellGrain'));
    await sheetConfirm(t);
    await waitIdle(t);
    await shot(t, 'Handel › Getreide verkauft (Meldung)',
        note: 'Kurze Meldung unten links');
    await openBar(t, 'commerce');
    await shot(t, 'Handel – Menü nach dem Verkauf',
        note: 'Getreide verkaufen ist gesperrt, mit Grund (Schloss)');
    await popToRoot(t);
  });

  // --------------------------------------------------------------- Militär
  ctour('Militär', '08 Militär', (t) async {
    final probe = richState();
    final human = probe.map.realmNeighbors(me).first;
    final state = richState(humanNeighbor: human);
    await startGame(t, state);
    final realm = state.realm(me);

    await tapText(t, tr('military'));
    await shot(t, 'Militär – Menü',
        note: 'Rekrutieren (freie Quartiere), Söldner, Feldzug; darunter '
            'direkt die eigenen Truppen');

    await tapIn(t, tr('recruit'));
    await shot(t, 'Militär › Rekrutieren › Standort wählen',
        note: 'Königssitz oder ein eigenes Feld');
    await tapIn(t, tr('menus.pickTile'));
    await shot(t, 'Militär › Rekrutieren › Feld auf der Karte wählen',
        note: 'Zielleiste oben: Abbrechen links, Hilfe rechts');
    await cancelPick(t);

    await openBar(t, 'military');
    await tapIn(t, tr('recruit'));
    await tapIn(t, tr('menus.capital'));
    await shot(t, 'Militär › Rekrutieren › Infanterie',
        note: 'Name, Truppengattung, Anzahl; Kosten und Stärke live');
    await tapIn(t, troopClassName(gc.TroopClass.kavallerie), rounds: 2);
    await shot(t, 'Militär › Rekrutieren › Kavallerie',
        note: 'Aufpreis der Gattung fließt in die Kosten ein');
    await tapIn(t, troopClassName(gc.TroopClass.artillerie), rounds: 2);
    await shot(t, 'Militär › Rekrutieren › Artillerie');

    await openBar(t, 'military');
    await tapIn(t, tr('hireSoeldner'));
    await tapIn(t, tr('menus.capital'));
    await shot(t, 'Militär › Söldner anwerben › Anzahl',
        note: 'Söldner zählen nicht gegen die Garnison');

    await openBar(t, 'military');
    await tapIn(t, tr('declareWar'));
    await shot(t, 'Militär › Feldzug planen › Gegner wählen',
        note: 'Nachbarreiche oben, ferne Reiche eingeklappt');
    final farCount = [
      for (final r in state.realms)
        if (r.slot != me &&
            !r.isVacant &&
            r.rulerId != realm.rulerId &&
            gc.declareWarBlocker(state, realm, r.slot) != null)
          r.slot,
    ].length;
    final far = inSheet(find.text(tr('war.planFarRealms', {'n': farCount})));
    final open = <int>[
      for (final (slot, blocked) in [
        for (final r in state.realms)
          if (r.slot != me && !r.isVacant && r.rulerId != realm.rulerId)
            (r.slot, gc.declareWarBlocker(state, realm, r.slot)),
      ])
        if (blocked == null) slot,
    ];
    final aiTarget = open.firstWhere((s) => s != human, orElse: () => human);
    await tapIn(t, realmName(aiTarget), rounds: 2);
    await shot(t, 'Militär › Feldzug planen › Computergegner gewählt',
        note: 'Kriegserklärung wird aktiv');
    await tapIn(t, realmName(human), rounds: 2);
    await shot(t, 'Militär › Feldzug planen › Menschlicher Gegner',
        note: 'Bei einem Mitspieler: selbst führen, Computer oder später');
    await tapIn(t, tr('war.planCommandAi'), rounds: 2);
    await shot(t, 'Militär › Feldzug planen › Führung: Computer');
    if (far.evaluate().isNotEmpty) {
      await t.ensureVisible(far.first);
      await t.tap(far.first, warnIfMissed: false);
      await settle(t, rounds: 2);
      final farSlots = [
        for (final r in state.realms)
          if (r.slot != me &&
              !r.isVacant &&
              r.rulerId != realm.rulerId &&
              gc.declareWarBlocker(state, realm, r.slot) != null)
            r.slot,
      ];
      await t.scrollUntilVisible(
        inSheet(find.text(realmName(farSlots[math.min(4, farSlots.length - 1)]))),
        150,
        scrollable: inSheet(find.byType(Scrollable)).first,
      );
      await settle(t, rounds: 2);
      await shot(t, 'Militär › Feldzug planen › Ferne Reiche',
          note: 'Ausgegraut, mit Grund (keine gemeinsame Grenze)');
    }

    // Troop actions for every kind of unit.
    final troops = realm.troops;
    String rowTitle(gc.Troop tr0) =>
        tr('menus.troopTitle', {'name': tr0.name, 'men': tr0.men});
    final regular = troops.firstWhere((x) => x.garrisonCounted);
    final soeldner = troops.where((x) => !x.garrisonCounted).firstOrNull;

    await openBar(t, 'military');
    await tapIn(t, rowTitle(regular));
    await shot(t, 'Militär › Truppe › Aktionen',
        note: 'Verlegen, verstärken, ausbilden, umrüsten, vereinigen, '
            'übergeben, umbenennen; Auflösen ganz unten nach der Trennlinie');
    await tapIn(t, tr('menus.drillTroop'), rounds: 3);
    await waitIdle(t);
    await shot(t, 'Militär › Truppe › Nach dem Ausbilden',
        note: 'Blatt bleibt offen, Qualität steigt um 1');

    await tapIn(t, tr('menus.moveTroop'));
    await shot(t, 'Militär › Truppe › Verlegen – Ziel auf der Karte',
        note: 'Verlegen kostet keine Züge');
    await cancelPick(t);

    Future<void> troopSheet() async {
      await openBar(t, 'military');
      await tapIn(t, rowTitle(regular));
    }

    await troopSheet();
    await tapIn(t, tr('menus.transferTroop'));
    await shot(t, 'Militär › Truppe › Übergeben › Reich wählen');
    await tapIn(t, realmName(aiTarget));
    await shot(t, 'Militär › Truppe › Übergeben › Bestätigung');
    await dialogButton(t, tr('cancel'));

    await troopSheet();
    await tapIn(t, tr('menus.reinforceTroop'));
    await shot(t, 'Militär › Truppe › Verstärken › Anzahl');

    await troopSheet();
    await tapIn(t, tr('menus.retrainTroop'));
    await shot(t, 'Militär › Truppe › Umrüsten › Gattung wählen',
        note: 'Kosten und neue Stärke je Gattung');

    await troopSheet();
    await tapIn(t, tr('menus.renameTroop'));
    await shot(t, 'Militär › Truppe › Umbenennen');
    await dialogButton(t, tr('cancel'));

    await troopSheet();
    await tapIn(t, tr('menus.disbandTroop'));
    await shot(t, 'Militär › Truppe › Auflösen › Bestätigung');
    await dialogButton(t, tr('cancel'));

    if (soeldner != null) {
      await openBar(t, 'military');
      await tapIn(t, rowTitle(soeldner));
      await shot(t, 'Militär › Söldnertruppe › Aktionen',
          note: 'Söldner lassen sich weder ausbilden noch umrüsten');
    }
    await popToRoot(t);
  });

  ctour('Militär früh', '08 Militär', (t) async {
    // Year 1000: no troops yet, war still closed.
    await startGame(t, freshGame(slots: [me]));
    await tapText(t, tr('military'));
    await shot(t, 'Militär – Menü zu Spielbeginn',
        note: 'Noch keine Truppen; Krieg erst ab dem Kriegsjahr möglich');
    await popToRoot(t);
  });

  // -------------------------------------------------------------- Spionage
  ctour('Spionage', '09 Spionage', (t) async {
    final state = richState();
    await startGame(t, state);
    final target = state.map.realmNeighbors(me).last;

    await tapText(t, tr('espionage'));
    await shot(t, 'Spionage – Menü',
        note: 'Aufträge, Abwehr (Leibwache); darunter „Was du weißt“ als '
            'Wertetabelle');

    await tapIn(t, tr('menus.spyEconomy'));
    await shot(t, 'Spionage › Wirtschaftsspionage › Ziel wählen');
    await tapIn(t, realmName(target));
    await shot(t, 'Spionage › Wirtschaftsspionage › Anzahl Agenten',
        note: 'Startet bei 1 Agent');
    final plus = inSheet(find.byIcon(Icons.add));
    for (var i = 0; i < 9 && plus.evaluate().isNotEmpty; i++) {
      await t.tap(plus.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.tap(inSheet(find.byType(FilledButton)).last, warnIfMissed: false);
    await awaitSuspense(t);
    await shot(t, 'Spionage › Spione unterwegs',
        note: 'Kurze Spannungspause vor dem Ergebnis');
    await revealSuspense(t);
    await shot(t, 'Spionage › Wirtschaftsspionage › Ergebnis',
        note: 'Bericht mit unscharfen Werten (Erfolg) oder Misserfolg');
    await dismissPopups(t);

    await openBar(t, 'espionage');
    await tapIn(t, tr('menus.spyMilitary'));
    await tapIn(t, realmName(target));
    for (var i = 0; i < 9 && plus.evaluate().isNotEmpty; i++) {
      await t.tap(plus.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.tap(inSheet(find.byType(FilledButton)).last, warnIfMissed: false);
    await awaitSuspense(t);
    await revealSuspense(t);
    await shot(t, 'Spionage › Militärspionage › Ergebnis');
    await dismissPopups(t);

    await openBar(t, 'espionage');
    await tapIn(t, tr('menus.assassinate'));
    await shot(t, 'Spionage › Attentat › Ziel wählen');
    await tapIn(t, realmName(target));
    await shot(t, 'Spionage › Attentat › Anzahl Attentäter');
    await sheetConfirm(t);
    await shot(t, 'Spionage › Attentat › Bestätigung',
        note: 'Nennt Ziel, Attentäter und Kosten; endgültig (Zinnoberrot)');
    await dialogButton(t, tr('uxm.assassinConfirm'));
    await waitIdle(t);
    await shot(t, 'Spionage › Attentat › Auftrag erteilt (Meldung)',
        note: 'Das Ergebnis kommt erst in der Ereignisphase');

    await openBar(t, 'espionage');
    await tapIn(t, tr('menus.assassinate'));
    await t.scrollUntilVisible(
      inSheet(find.text(tr('menus.assassinAlready'))),
      150,
      scrollable: inSheet(find.byType(Scrollable)).first,
    );
    final pos = t
        .state<ScrollableState>(inSheet(find.byType(Scrollable)).first)
        .position;
    pos.jumpTo(math.max(0, pos.pixels - 120));
    await settle(t, rounds: 3);
    await shot(t, 'Spionage › Attentat › Ziel bereits gewählt',
        note: 'Ein Attentat pro Reich und Runde: Ziel gesperrt, mit Grund');

    await openBar(t, 'espionage');
    await tapIn(t, tr('guards'));
    await shot(t, 'Spionage › Leibwache › Anzahl',
        note: 'Anwerben kostet, Entlassen ist kostenlos');

    await openBar(t, 'espionage');
    await t.drag(
      inSheet(find.byType(ListView)).first,
      const Offset(0, -600),
      warnIfMissed: false,
    );
    await settle(t, rounds: 2);
    await shot(t, 'Spionage – Menü mit Spionageberichten',
        note: 'Was du über andere Reiche weißt');
    await popToRoot(t);
  });

  // -------------------------------------------------------------- Dynastie
  ctour('Dynastie', '10 Dynastie', (t) async {
    final state = richState();
    for (final id in state.dynasty(me).memberIds) {
      final p = state.persons[id];
      if (p == null) continue;
      // ignore: avoid_print
      print('MEMBER ${p.name} age ${p.age} spouse ${p.spouseId} '
          'male ${p.isMale}');
    }
    await startGame(t, state);

    await tapText(t, tr('misc'));
    await shot(t, 'Dynastie – Menü',
        note: 'Aktionen (Heirat, Kaiserschatz, Sitz, Religion); darunter '
            'Haus & Titel (Mitglieder, Stammbaum, Kurfürsten)');

    // The sheet's title is "Dynastie" too: the row is the last match.
    await t.tap(inSheet(find.text(tr('misc'))).last, warnIfMissed: false);
    await settle(t, rounds: 4);
    await shot(t, 'Dynastie › Mitglieder',
        note: 'Alter, Ehepartner und Kinder jedes lebenden Mitglieds; Chips '
            'für Erbe und heiratsfähig');

    await openBar(t, 'misc');
    await tapIn(t, tr('menus.familyTree'), rounds: 6);
    await shot(t, 'Dynastie › Stammbaum');

    await openBar(t, 'misc');
    final propose = inSheet(find.text(tr('proposeMarriage')));
    await tapIn(t, tr('proposeMarriage'));
    if (find.text(tr('menus.whoShallMarry')).evaluate().isNotEmpty) {
      await shot(t, 'Dynastie › Heirat vorschlagen › Wer soll heiraten?');
      final rows = inSheet(find.byType(ListTile));
      await t.tap(rows.first, warnIfMissed: false);
      await settle(t, rounds: 4);
      await shot(t, 'Dynastie › Heirat vorschlagen › Partner wählen',
          note: 'Nur Partner, die die Regeln zulassen');
      final cands = inSheet(find.byType(ListTile));
      if (cands.evaluate().isNotEmpty) {
        await t.tap(cands.first, warnIfMissed: false);
        await awaitSuspense(t);
        await shot(t, 'Dynastie › Heiratsantrag unterwegs');
        await revealSuspense(t);
        await shot(t, 'Dynastie › Heiratsantrag › Antwort',
            note: 'Angenommen (grün) oder abgelehnt (rot)');
        await dismissPopups(t);
      }
    } else {
      // ignore: avoid_print
      print('no proposer sheet; propose=${propose.evaluate().length}');
    }

    await openBar(t, 'misc');
    final religion = inSheet(find.textContaining(
      tr('menus.religionOption', {'religion': '§'}).split('§').first.trim(),
    ));
    if (religion.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        religion,
        150,
        scrollable: inSheet(find.byType(Scrollable)).first,
      );
    }
    await t.tap(religion.first, warnIfMissed: false);
    await settle(t, rounds: 4);
    await shot(t, 'Dynastie › Religion wechseln › Bestätigung',
        note: 'Kostet Taler und Beliebtheit');
    await dialogButton(t, tr('cancel'));

    await openBar(t, 'misc');
    await tapIn(t, tr('menus.plunderTreasury'));
    await shot(t, 'Dynastie › Staatskasse geplündert (Meldung)',
        note: 'Nur für Kaiser/Sultan: der Kronschatz wandert in die '
            'eigene Kasse');

    await openBar(t, 'misc');
    await tapIn(t, tr('menus.relocateSeat'), rounds: 6);
    await shot(t, 'Dynastie › Königssitz verlegen › Feld wählen',
        note: 'Mögliche Städte/Burgen/Paläste sind auf der Karte markiert');
    final r = state.realm(me);
    final map = state.map;
    for (var i = 0; i < map.owner.length; i++) {
      final x = i % map.width, y = i ~/ map.width;
      if (map.owner[i] == me &&
          gc.Building.isSeat(map.building[i]) &&
          !(x == r.capitalX && y == r.capitalY)) {
        await tapTile(t, x, y);
        await waitIdle(t);
        await shot(t, 'Dynastie › Königssitz verlegt',
            note: 'Neuer Sitz auf der Karte, 5000 T abgezogen');
        break;
      }
    }
    await popToRoot(t);
  });

  ctour('Dynastie bürgerlich', '10 Dynastie', (t) async {
    await startGame(t, richState());
    await tapText(t, tr('misc'));
    await tapIn(t, tr('menus.marryCommoner'));
    await shot(t, 'Dynastie › Bürgerlich heiraten › Wer soll heiraten?',
        note: 'Zählt nicht gegen die Heiratsanträge der Runde');
    await t.tap(inSheet(find.byType(ListTile)).first, warnIfMissed: false);
    await awaitSuspense(t);
    await revealSuspense(t);
    await shot(t, 'Dynastie › Bürgerlich heiraten › Antwort',
        note: 'Wird mit 25 % Wahrscheinlichkeit angenommen');
    await dismissPopups(t);
  });
}
