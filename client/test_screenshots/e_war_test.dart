import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/widgets/war_panel.dart';

import 'e_common.dart';
import 'shot.dart';

const sec = '15 Online-Krieg gegen Spieler';

/// Anna (p1, Brandenburg, slot 1) and Bernd (p2, slot 2) share a strip of
/// open land with one army each; Anna's year turn is running.
late int stripY;

/// Taps the last button of the top-most dialog only.
Future<void> closeOne(WidgetTester tester) async {
  final buttons = find.descendant(
    of: find.byType(Dialog).last,
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );
  await tester.tap(buttons.last, warnIfMissed: false);
  await settle(tester, rounds: 4);
}

FakeServer duel() {
  final state = onlineGame([1, 2]);
  state.currentPlayer = 1;
  final map = state.map;
  final y = stripY = state.realm(2).capitalY.clamp(1, map.height - 2);
  for (var x = 2; x < 14; x++) {
    final i = map.index(x, y);
    map.terrain[i] = gc.Terrain.ebene;
    map.owner[i] = x < 8 ? 1 : 2;
    map.building[i] = gc.Building.none;
  }
  for (final (slot, x, men, name) in [
    (1, 5, 160, 'Brandenburger Garde'),
    (2, 10, 120, 'Bernds Heer'),
  ]) {
    state.realm(slot).troops
      ..clear()
      ..add(
        gc.Troop(
          name: name,
          men: men,
          troopClass: gc.TroopClass.infanterie,
          quality: gc.TroopQuality.regular,
          garrisonCounted: false,
          x: x,
          y: y,
          id: slot,
        ),
      );
  }
  state.rebuildTroopMarkers();
  return FakeServer(state, [
    Seat('p1', 'Anna', [1]),
    Seat('p2', 'Bernd', [2]),
  ], me: 'p1')
    ..settings['war_round_timeout'] = 600;
}

Future<void> openMatch(WidgetTester tester, FakeServer server) async {
  await tester.pumpWidget(app(matchScreen(server)));
  await settle(tester, rounds: 6);
  await closeDialogs(tester);
}

Future<void> play(WidgetTester tester) async {
  await tapText(tester, tr('online.playTurn'));
  await waitForAnyMap(tester);
  await settle(tester, rounds: 4);
}

/// Pumps until [done] or the rounds run out (real + fake time).
Future<void> until(
  WidgetTester tester,
  bool Function() done, {
  int rounds = 40,
}) async {
  for (var i = 0; i < rounds && !done(); i++) {
    await settle(tester, rounds: 2);
  }
}

/// The hour tiles of the war start grid ("Jetzt" first).
Finder startTiles() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      RegExp(r'^war-start-\d+$').hasMatch((w.key! as ValueKey<String>).value),
);

Finder inPanel(Finder f) =>
    find.descendant(of: find.byType(WarPanel), matching: f);

void main() {
  tour('online war between two people', sec, (tester) async {
    final server = duel();

    // --- Anna declares war on Bernd -----------------------------------
    await openMatch(tester, server);
    await play(tester);
    await closeDialogs(tester);
    await tapText(tester, tr('military'));
    await shot(
      tester,
      'Kriegserklärung › Militär-Menü',
      note: 'Anna (Brandenburg) ist am Zug und öffnet das Militär-Menü.',
    );
    await tapText(tester, tr('declareWar'), last: true);
    await shot(
      tester,
      'Kriegserklärung › Ziel wählen',
      note: 'Feldzug-Blatt: Nachbarreiche mit gemeinsamer Grenze.',
    );
    await tapText(tester, realmName(2), last: true);
    await shot(
      tester,
      'Kriegserklärung › Gegen einen Menschen',
      note:
          'Bernd ist ein Mensch: Anna wählt, ob sie selbst oder der '
          'Computer führt, und schlägt Startzeiten vor.',
    );
    final tiles = startTiles();
    if (tiles.evaluate().length > 1) {
      await tester.ensureVisible(tiles.at(1));
      await tester.tap(tiles.at(0));
      await settle(tester, rounds: 2);
      await tester.tap(tiles.at(1));
      await settle(tester, rounds: 2);
      await shot(
        tester,
        'Kriegserklärung › Startzeiten vorgeschlagen',
        note:
            '„Jetzt“ und eine Stunde morgen als möglicher Kriegsbeginn '
            'gewählt (messingfarben).',
      );
    }
    await tester.tap(find.byKey(const ValueKey('declare-war')));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Kriegserklärung › Krieg erklärt',
      note: 'Hinweis zur Startzeit; Bernd muss jetzt antworten.',
    );
    await until(
      tester,
      () => find.text(tr('online.matchTitle')).evaluate().isNotEmpty,
    );
    await closeDialogs(tester);
    await shot(
      tester,
      'Kriegsvorbereitung › Übersicht (Angreiferin)',
      note:
          'Zurück in der Übersicht: Krieg in Vorbereitung, Bernd entscheidet '
          'noch. Annas Jahreszug geht nach dem Krieg weiter.',
    );
    await tester.pumpWidget(const SizedBox());

    // --- Bernd answers ----------------------------------------------------
    server.me = 'p2';
    await openMatch(tester, server);
    await shot(
      tester,
      'Kriegsvorbereitung › Übersicht (Verteidiger)',
      note: 'Bernd sieht die Kriegserklärung und ist am Zug.',
    );
    await play(tester);
    await shot(
      tester,
      'Kriegsvorbereitung › Kriegserklärung erhalten',
      note:
          '„Wer führt dein Heer?“: Bernd führt selbst, lässt den Computer '
          'führen oder macht erst mobil.',
    );
    // "Wer führt dein Heer?": "Ich führe".
    await tester.tap(find.byKey(const ValueKey('war-command-me')));
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Kriegsvorbereitung › Startzeit wählen',
      note:
          'Annas Vorschläge sind blau umrandet; Bernd wählt eine passende '
          'Stunde.',
    );
    // Bernd takes "Jetzt", one of Anna's proposals: the war starts now.
    await tester.tap(startTiles().first);
    await settle(tester, rounds: 2);
    await shot(
      tester,
      'Kriegsvorbereitung › Gemeinsame Startzeit',
      note:
          '„Jetzt“ passt beiden: oben steht der früheste gemeinsame Termin, '
          'zu dem der Server den Krieg startet.',
    );
    await tester.tap(find.byKey(const ValueKey('war-start-confirm')));
    await settle(tester, rounds: 4);
    await closeDialogs(tester);
    // The server's sweep fires the agreed (already due) start.
    if (server.master.activeWar?.phase == gc.WarPhase.preparation) {
      final started = server.master.copy();
      final events = <gc.GameEvent>[];
      gc.resolveWarPreparation(
        started,
        gc.Rng(started.rngSeed),
        events,
        force: true,
      );
      started.events.addAll(events);
      server.master = started;
    }
    await until(
      tester,
      () => server.master.activeWar?.phase == gc.WarPhase.rounds,
      rounds: 10,
    );
    await settle(tester, rounds: 6);
    // After the time choice Bernd is back in the overview: the running war
    // is watched live from there.
    if (find.byIcon(Icons.refresh).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.refresh).first);
      await settle(tester, rounds: 4);
    }
    if (find.text(tr('online.watchWar')).evaluate().isNotEmpty) {
      await shot(
        tester,
        'Krieg › Übersicht: Krieg hat begonnen',
        note:
            'Der Krieg läuft, Anna zieht zuerst. Unten „Krieg live ansehen“ '
            'öffnet die Karte.',
      );
      await tapText(tester, tr('online.watchWar'));
      await waitForAnyMap(tester);
      await closeDialogs(tester);
    }
    await settle(tester, rounds: 30); // toast fades
    await shot(
      tester,
      'Krieg › Gegner ist am Zug',
      note:
          'Bernd schaut zu: oben Angreifer, Runde und Rundenuhr, unten '
          '„Anna (Brandenburg) zieht …“. Befehle sind gesperrt.',
    );

    // --- Anna marches; Bernd watches it live ---------------------------
    server.deadline = DateTime.now().toUtc().add(
      const Duration(minutes: 9, seconds: 30),
    );
    void annaMoves(gc.GameState s) {
      final t = s.realm(1).troops.first;
      gc.applyActionInPlace(
        s,
        gc.WarMarch(slot: 1, unitIndex: 0, x: t.x + 2, y: t.y),
        gc.Rng(3),
      );
      s.events.add(
        gc.GameEvent(
          year: s.year,
          slot: 1,
          type: 'plunder',
          visibility: gc.EventVisibility.public,
          payload: {
            'x': t.x,
            'y': t.y,
            'building': gc.Building.none,
            'victim': 2,
            'loot': 30,
            'killed': 12,
          },
        ),
      );
    }

    final next = server.master.copy();
    annaMoves(next);
    server.master = next;
    final map = await waitForAnyMap(tester);
    for (var i = 0; i < 60 && !(map?.replaying ?? true); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 350));
    await shot(
      tester,
      'Krieg › Gegnerzug live auf der Karte',
      note: 'Annas Heer marschiert auf Bernds Land, Bernd sieht den Zug als Animation.',
    );
    await settle(tester, rounds: 10);

    // Anna ends her round: the round comes to Bernd.
    final ended = server.master.copy();
    gc.endWarRoundFor(ended, 1, gc.Rng(4), ended.events, askTroopless: true);
    server.master = ended;
    await until(
      tester,
      () => find.byType(Dialog).evaluate().isNotEmpty,
      rounds: 20,
    );
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Krieg › „Krieg!“ – Hinweis für den Verteidiger',
      note: 'Bei seiner ersten eigenen Runde erklärt das Spiel Bernd die Kriegsregeln.',
    );
    await closeOne(tester);
    await until(
      tester,
      () => find.byType(Dialog).evaluate().isNotEmpty,
      rounds: 6,
    );
    if (find.byType(Dialog).evaluate().isNotEmpty) {
      await shot(
        tester,
        'Krieg › Bericht über den Gegnerzug',
        note: 'Was Anna in ihrer Runde getan hat: Märsche und Plünderungen.',
      );
    }
    await closeDialogs(tester);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Krieg › Eigene Runde',
      note:
          'Bernd ist dran: Rundenuhr läuft. Einheit wählen, marschieren, '
          'plündern, Frieden anbieten oder Runde beenden.',
    );
    final troops = inPanel(find.text(tr('war.troopsAction')));
    if (troops.evaluate().isNotEmpty) {
      await tester.tap(troops.first);
      await settle(tester, rounds: 3);
      await shot(
        tester,
        'Krieg › Truppenliste',
        note: 'Alle Einheiten beider Seiten mit Stärke und Zugpunkten.',
      );
      await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await settle(tester, rounds: 3);
    }

    // Select Bernd's army, march next to Anna and attack.
    final y = stripY;
    final anna = server.master.realm(1).troops.first;
    final bernd = server.master.realm(2).troops.first;
    map!.onTileTap?.call(bernd.x, bernd.y);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Krieg › Einheit ausgewählt',
      note: 'Bernds Heer ist gewählt: erreichbare Felder und Zugpunkte werden angezeigt.',
    );
    map.onTileTap?.call(anna.x + 1, y);
    await settle(tester, rounds: 12);
    await closeDialogs(tester);
    await shot(
      tester,
      'Krieg › Heer marschiert',
      note: 'Bernds Heer ist bis vor Annas Garde marschiert.',
    );
    final moved = server.master.realm(2).troops.first;
    map.onTileTap?.call(moved.x, moved.y);
    await settle(tester, rounds: 4);
    map.onTileTap?.call(anna.x, anna.y);
    await settle(tester, rounds: 6);
    final attack = find.byKey(const ValueKey('war-attack'));
    if (attack.evaluate().isNotEmpty) {
      await shot(
        tester,
        'Krieg › Angriff: Vorschau',
        note:
            'Erstes Antippen des Gegners zeigt in der Kriegsleiste das Ziel '
            'und – mit Spionage-Wissen – seine Stärke; erneut antippen oder '
            '„Angreifen“ startet die Schlacht.',
      );
      await tester.tap(attack);
      await settle(tester, rounds: 12);
      if (find.byType(Dialog).evaluate().isNotEmpty) {
        await shot(
          tester,
          'Krieg › Schlachtbericht',
          note: 'Ergebnis der Schlacht mit den Verlusten beider Seiten.',
        );
        await closeDialogs(tester);
      }
    }
    await settle(tester, rounds: 8);
    await shot(
      tester,
      'Krieg › Nach der Schlacht',
      note: 'Die Karte nach Bernds Angriff.',
    );
    final peace = inPanel(find.text(tr('war.peaceAction')));
    if (peace.evaluate().isNotEmpty) {
      await tester.tap(peace.first);
      await settle(tester, rounds: 3);
      await shot(
        tester,
        'Krieg › Frieden angeboten',
        note: 'Bernd wünscht Frieden; Anna sieht das in ihrer nächsten Runde.',
      );
    }
    final endRound = inPanel(find.text(tr('war.endRound')));
    if (endRound.evaluate().isNotEmpty) {
      await tester.tap(endRound.first);
      await until(
        tester,
        () => find.byType(Dialog).evaluate().isNotEmpty,
        rounds: 10,
      );
      if (find.byType(Dialog).evaluate().isNotEmpty) {
        await shot(
          tester,
          'Krieg › Rundenbericht',
          note: 'Nach „Runde beenden“: was in Bernds Runde geschah.',
        );
      }
      await closeDialogs(tester);
    }
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Krieg › Warten auf die Gegnerin',
      note: 'Die Runde ist an Anna übergeben; Bernd wartet.',
    );

    // --- Connection lost -----------------------------------------------
    server.error = ApiError(0, tr('online.errOffline'),
        failure: ApiFailure.offline);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Krieg › Verbindung verloren',
      note: 'Ohne Verbindung meldet die Leiste den Neuaufbau.',
    );
    server.error = null;
    await settle(tester, rounds: 30);

    // --- Peace: the war ends in Anna's half ------------------------------
    final peaceState = server.master.copy();
    peaceState.events.add(
      gc.GameEvent(
        year: peaceState.year,
        slot: 0,
        type: 'peaceAgreed',
        visibility: gc.EventVisibility.public,
        participants: [1, 2],
        payload: {'summary': peaceState.activeWar!.summary()},
      ),
    );
    peaceState.activeWar = null;
    peaceState.currentPlayer = 1;
    server.master = peaceState;
    await until(
      tester,
      () => find.byType(AlertDialog).evaluate().isNotEmpty,
      rounds: 20,
    );
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Krieg › Friedensschluss mit Bilanz',
      note: 'Der Krieg ist vorbei: Verluste, Beute und eroberte Felder beider Seiten.',
    );
    await closeDialogs(tester);
    await until(
      tester,
      () => find.text(tr('online.matchTitle')).evaluate().isNotEmpty,
    );
    await closeDialogs(tester);
    await shot(
      tester,
      'Krieg › Zurück in der Übersicht',
      note: 'Nach dem Krieg spielt Anna ihren unterbrochenen Jahreszug weiter.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  /// [duel] with a running war in which Anna (1) attacks Bernd (2).
  FakeServer warOn({required String me, required int acting}) {
    final server = duel()..me = me;
    server.deadline = DateTime.now().toUtc().add(
      const Duration(minutes: 7, seconds: 45),
    );
    server.master.activeWar = gc.ActiveWar(
      attackerSlot: 1,
      defenderSlot: 2,
      actingSlot: acting,
      round: 3,
      movesLeft: {
        1: [4],
        2: [4],
      },
    )..actedSlots.add(acting == 1 ? 2 : 1);
    return server;
  }

  tour('online war: watch button in the overview', sec, (tester) async {
    final server = warOn(me: 'p2', acting: 1);
    await openMatch(tester, server);
    await shot(
      tester,
      'Krieg › Übersicht während des Kriegs',
      note:
          'Bernd ist nicht dran: unten „Krieg ansehen“ öffnet die Karte, '
          'die bei seiner Runde von selbst freigibt.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  tour('online war: enemy wished peace', sec, (tester) async {
    final server = warOn(me: 'p2', acting: 2);
    server.master.activeWar!.peaceWishedLastRound.add(1);
    server.master.activeWar!.attackerWantsPeace = true;
    server.master.recapBaselines[2] =
        server.master.prunedEventCount + server.master.events.length;
    await openMatch(tester, server);
    await play(tester);
    await closeDialogs(tester);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Krieg › Gegnerin bietet Frieden an',
      note:
          'Anna hat letzte Runde Frieden gewünscht. Wünscht Bernd ihn auch, '
          'endet der Krieg.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  tour('online war: computer commands', sec, (tester) async {
    final server = warOn(me: 'p2', acting: 1);
    server.master.activeWar!.autoSlots.add(2);
    server.master.recapBaselines[2] =
        server.master.prunedEventCount + server.master.events.length;
    await openMatch(tester, server);
    await tapText(tester, tr('online.watchWar'));
    await waitForAnyMap(tester);
    await closeDialogs(tester);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Krieg › Computer führt für mich',
      note: 'Bernd hat das Kommando dem Computer übergeben; er kann es zurückholen.',
    );
    server.master.activeWar!.noShowSlots.add(2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    await openMatch(tester, server);
    await tapText(tester, tr('online.watchWar'));
    await waitForAnyMap(tester);
    await closeDialogs(tester);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Krieg › Kriegsbeginn verpasst',
      note: 'Bernd war zum Kriegsbeginn nicht da: der Computer führt seine Truppen.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  tour('online war: settlement', sec, (tester) async {
    final server = warOn(me: 'p1', acting: 1);
    server.master.activeWar!
      ..phase = gc.WarPhase.settlement
      ..winnerSlot = 1
      ..remainingClaim = 4;
    server.master.recapBaselines[1] =
        server.master.prunedEventCount + server.master.events.length;
    await openMatch(tester, server);
    await shot(
      tester,
      'Siegerland › Übersicht der Siegerin',
      note: 'Anna hat gewonnen und darf Land von Bernd nehmen.',
    );
    await play(tester);
    await closeDialogs(tester);
    final map = await waitForAnyMap(tester);
    map!.focusOnTile(8, stripY);
    await settle(tester, rounds: 30);
    await shot(
      tester,
      'Siegerland › Felder wählen',
      note: 'Anna darf 4 Felder von Hessen nehmen; die Karte zeigt die Grenze.',
    );
    map.onTileTap?.call(8, stripY);
    await settle(tester, rounds: 4);
    map.onTileTap?.call(9, stripY);
    await settle(tester, rounds: 8);
    await closeDialogs(tester);
    await shot(
      tester,
      'Siegerland › Felder ausgewählt',
      note:
          'Zwei Felder markiert, „Annektieren“ übernimmt die erlaubten. '
          'Was vom Anspruch übrig bleibt, gibt es mit „Fertig“ in Talern.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));

    server.me = 'p2';
    await openMatch(tester, server);
    final watch = find.text(tr('online.watchWar'));
    if (watch.evaluate().isNotEmpty) {
      await tapText(tester, tr('online.watchWar'));
      await waitForAnyMap(tester);
      await closeDialogs(tester);
      await settle(tester, rounds: 30);
      await shot(
        tester,
        'Siegerland › Verlierer schaut zu',
        note: 'Bernd sieht, wie Anna sich ihre Felder nimmt.',
      );
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
