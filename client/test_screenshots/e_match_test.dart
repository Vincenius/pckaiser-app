import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/widgets/message_button.dart';

import 'e_common.dart';
import 'shot.dart';

const sec = '14 Online-Partie';

Future<void> back(WidgetTester tester) async {
  await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
  await settle(tester, rounds: 2);
}

/// Anna (slot 5, me), Bernd (1), Clara (9), Dieter (14): Bernd plays.
FakeServer fourSeats({int years = 3}) {
  final state = onlineGame([5, 1, 9, 14], years: years);
  return FakeServer(state, [
    Seat('p1', 'Anna', [5]),
    Seat('p2', 'Bernd', [1]),
    Seat('p3', 'Clara', [9]),
    Seat('p4', 'Dieter', [14]),
  ], me: 'p1');
}

Future<void> open(WidgetTester tester, FakeServer server) async {
  await tester.pumpWidget(app(matchScreen(server)));
  await settle(tester, rounds: 6);
  await closeDialogs(tester);
}

void main() {
  tour('match: waiting for another player', sec, (tester) async {
    final server = fourSeats();
    await open(tester, server);
    final awaited = server.seatOf(server.awaitedSlot())!.name;
    await shot(
      tester,
      'Partie-Übersicht › Warten auf Mitspieler',
      note:
          '$awaited (${realmName(server.awaitedSlot())}) ist am Zug. '
          'Zugreihenfolge, Restzeit des Zuges und Annas Reich.',
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Partie-Übersicht › Mein Reich & Neuigkeiten',
      note: 'Weiter unten: eigene Werte und Ereignisse seit dem letzten Zug.',
    );
    // Leave confirmation: leaving sits in the "more actions" menu.
    await tester.tap(find.byTooltip(tr('uxl.moreActions')));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Partie-Übersicht › Weitere Aktionen',
      note:
          'Menü ⋮ oben rechts: Raumcode kopieren, Benachrichtigungen und – '
          'rot abgesetzt – Partie verlassen.',
    );
    await tapText(tester, tr('online.leaveGame'), last: true);
    await shot(
      tester,
      'Partie-Übersicht › Partie verlassen?',
      note: 'Abfrage beim Verlassen einer laufenden Partie.',
    );
    await tapText(tester, tr('cancel'));
    // Map viewer while waiting.
    await tapText(tester, tr('online.viewRealmAndMap'));
    await waitForAnyMap(tester);
    await shot(
      tester,
      'Partie-Übersicht › Karte ansehen (nicht am Zug)',
      note: 'Nur-Lese-Karte, während ein anderer Spieler zieht.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: your turn', sec, (tester) async {
    final server = fourSeats();
    server.me = 'p2'; // Bernd is awaited.
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Du bist am Zug',
      note: 'Bernd ist an der Reihe: unten „Zug spielen“.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: update required', sec, (tester) async {
    final server = fourSeats()
      ..me = 'p2'
      ..updateRequired = true;
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Update erforderlich',
      note:
          'Der Server läuft mit einer neueren App-Version: vor dem nächsten '
          'Zug muss die App aktualisiert werden.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: offline', sec, (tester) async {
    final server = fourSeats()
      ..error = ApiError(
        0,
        tr('online.errOffline'),
        failure: ApiFailure.offline,
      );
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Keine Verbindung',
      note: 'Server nicht erreichbar, bevor die Partie geladen war.',
    );
    await tester.pumpWidget(const SizedBox());

    final online = fourSeats();
    await open(tester, online);
    online.error = ApiError(0, tr('online.errTimeout'),
        failure: ApiFailure.timeout);
    await tester.tap(find.byIcon(Icons.refresh));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Partie-Übersicht › Verbindungsfehler beim Aktualisieren',
      note: 'Die letzte Ansicht bleibt stehen, oben der Fehler mit „Erneut“.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: idle player can be replaced', sec, (tester) async {
    final server = fourSeats();
    server.seats[1].idle = 3;
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Untätigen Spieler ersetzen',
      note:
          'Bernd hat 3 Züge verpasst: die Gastgeberin kann ihn durch den '
          'Computer ersetzen.',
    );
    await tapText(tester, tr('online.kick'));
    await shot(
      tester,
      'Partie-Übersicht › Spieler ersetzen?',
      note: 'Bestätigung vor dem Ersetzen.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: eliminated seat', sec, (tester) async {
    final server = fourSeats();
    server.seats[0].slots = [];
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Ausgeschieden',
      note: 'Annas Reich ist verloren: zuschauen oder die Partie verlassen.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: finished', sec, (tester) async {
    final server = fourSeats()
      ..status = 'finished'
      ..winner = 'p1';
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Partie gewonnen',
      note: 'Beendete Partie, Anna hat gewonnen.',
    );
    server.winner = 'p3';
    await tester.tap(find.byIcon(Icons.refresh));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Partie-Übersicht › Partie beendet',
      note: 'Beendete Partie, eine Mitspielerin hat gewonnen.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: many players, list shortened', sec, (tester) async {
    final state = onlineGame([5, 1, 3, 9, 14, 20, 24, 28], years: 1);
    final server = FakeServer(state, [
      Seat('p1', 'Anna', [5]),
      Seat('p2', 'Bernd', [1]),
      Seat('p3', 'Clara', [3]),
      Seat('p4', 'Dieter', [9]),
      Seat('p5', 'Emil', [14]),
      Seat('p6', 'Frida', [20]),
      Seat('p7', 'Gustav', [24]),
      Seat('p8', 'Hanna', [28]),
    ], me: 'p1');
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › 8 Spieler (gekürzt)',
      note: 'Lange Spielerlisten zeigen zuerst nur die wichtigen Zeilen.',
    );
    final all = find.text(tr('online.allPlayers', {'n': 8}));
    if (all.evaluate().isNotEmpty) {
      await tester.ensureVisible(all);
      await tester.tap(all);
      await settle(tester, rounds: 3);
      await shot(
        tester,
        'Partie-Übersicht › Alle Spieler',
        note: 'Ausgeklappte Zugreihenfolge mit allen Reichen.',
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: lost royal seat', sec, (tester) async {
    final server = fourSeats();
    // Anna's royal seat fell: she has to choose a new one among two
    // Städte.
    final state = server.master;
    final map = state.map;
    final realm = state.realm(5);
    var added = 0;
    for (var r = 1; r < 6 && added < 2; r++) {
      for (var dy = -r; dy <= r && added < 2; dy++) {
        for (var dx = -r; dx <= r && added < 2; dx++) {
          final x = realm.capitalX + dx, y = realm.capitalY + dy;
          if (x < 0 || y < 0 || x >= map.width || y >= map.height) continue;
          final i = map.index(x, y);
          if (map.owner[i] != 5 || map.isWaterAt(x, y)) continue;
          if (x == realm.capitalX && y == realm.capitalY) continue;
          map.building[i] = gc.Building.stadt;
          added++;
        }
      }
    }
    map.owner[map.index(realm.capitalX, realm.capitalY)] = gc.World.niemand;
    gc.ensureRealmSeat(state, 5, gc.Rng(1), []);
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Neuen Königssitz wählen',
      note: 'Nach dem Verlust des Königssitzes muss ein neuer gewählt werden.',
    );
    if (find.text(tr('online.chooseSeat')).evaluate().isNotEmpty) {
      await tapText(tester, tr('online.chooseSeat'));
      await waitForAnyMap(tester);
      await shot(
        tester,
        'Partie-Übersicht › Königssitz auf der Karte wählen',
        note: 'Die Karte hebt die möglichen Felder hervor.',
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  tour('match: war running between others', sec, (tester) async {
    final server = fourSeats();
    server.master.activeWar = gc.ActiveWar(attackerSlot: 1, defenderSlot: 9)
      ..actingSlot = 1;
    await open(tester, server);
    await shot(
      tester,
      'Partie-Übersicht › Krieg zwischen Mitspielern',
      note: 'Bernd (Angreifer) und Clara führen Krieg; Anna sieht den Stand.',
    );
    await tester.pumpWidget(const SizedBox());
  });

  tour('online turn, messages, hand back', sec, (tester) async {
    final server = fourSeats()..me = 'p2'; // Bernd's turn.
    server.deadline = DateTime.now().toUtc().add(
      const Duration(hours: 6, minutes: 12),
    );
    await open(tester, server);
    await tapText(tester, tr('online.playTurn'));
    await waitForAnyMap(tester);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Online-Zug › Zugbeginn mit Rundenbericht',
      note: 'Nach „Zug spielen“ öffnet sich direkt der Jahresbericht.',
    );
    await closeDialogs(tester);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Online-Zug › Karte mit Nachrichten-Knopf',
      note:
          'Bernds Online-Zug: unten links der Briefumschlag mit 2 '
          'ungelesenen Nachrichten, kein Rückgängig-Knopf.',
    );

    // Messages.
    await tester.tap(find.byType(MessageButton).first);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Nachrichten › Posteingang',
      note: 'Gruppenchat „An alle“ oben, darunter die Mitspieler in Zugreihenfolge.',
    );
    await tester.tap(find.textContaining('Anna (').first);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Nachrichten › Unterhaltung mit Chat-Regeln',
      note:
          'Privates Gespräch zwischen Bernd und Anna. Bis zur Bestätigung '
          'stehen die Chat-Regeln über dem Eingabefeld; wer sendet, stimmt '
          'ihnen zu.',
    );
    await tester.enterText(find.byType(TextField), 'Die Taler sind unterwegs!');
    await tester.tap(find.byIcon(Icons.send));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Nachrichten › Nachricht gesendet',
      note: 'Die eigene Nachricht erscheint rechts, der Regelhinweis ist weg.',
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Nachrichten › Menü: Melden / Blockieren',
      note: 'Spieler melden oder blockieren.',
    );
    await tapText(tester, tr('messages.reportPlayer'), last: true);
    await shot(
      tester,
      'Nachrichten › Spieler melden',
      note: 'Meldung mit Grund und optionalem Kommentar.',
    );
    await tapText(tester, tr('cancel'), last: true);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settle(tester, rounds: 3);
    await tapText(tester, tr('messages.block'), last: true);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Nachrichten › Spieler blockiert',
      note: 'Blockiert: keine Nachrichten mehr, „Aufheben“ jederzeit möglich.',
    );
    await back(tester);
    await settle(tester, rounds: 3);
    await tester.tap(find.text(tr('messages.groupTitle', {'n': 4})));
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Nachrichten › Gruppenchat „An alle“',
      note: 'Nachrichten an alle Mitspieler, mit Absender und Reich.',
    );
    await tester.longPress(find.textContaining('Wer greift').last);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Nachrichten › Gruppennachricht melden',
      note: 'Langes Drücken: Absenderin melden oder ausblenden.',
    );
    await back(tester);
    for (var i = 0; i < 4; i++) {
      if (find.byIcon(Icons.menu).evaluate().isNotEmpty) break;
      await back(tester);
      await settle(tester, rounds: 4);
    }
    await settle(tester, rounds: 3);

    // Leave the game (online wording).
    await tester.tap(find.byIcon(Icons.menu).first);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Online-Zug › Spielmenü',
      note: 'Menü oben links: Zum Königssitz, Mein Reich, Spiel verlassen.',
    );
    await tapText(tester, tr('game.leaveGame'), last: true);
    await shot(
      tester,
      'Online-Zug › Spiel verlassen?',
      note: 'Online: der Zug bleibt offen und kann später fortgesetzt werden.',
    );
    await tapText(tester, tr('cancel'), last: true);

    // End the turn: unused moves question, then back to the lobby.
    await tapText(tester, tr('endTurn'), last: true);
    await shot(
      tester,
      'Online-Zug › Runde beenden mit freien Zügen',
      note: 'Warnung: es sind noch Bauzüge übrig.',
    );
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(tr('endTurn')),
    );
    await tester.tap(confirm);
    for (var i = 0; i < 20; i++) {
      await settle(tester, rounds: 2);
      if (find.byType(MessageButton).evaluate().length == 1 &&
          find.text(tr('online.matchTitle')).evaluate().isNotEmpty) {
        break;
      }
    }
    await closeDialogs(tester);
    await shot(
      tester,
      'Online-Zug › Zurück in der Partie-Übersicht',
      note: 'Nach dem Zug geht es zurück zur Übersicht; jetzt ist Anna dran.',
    );
    await tester.pumpWidget(const SizedBox());
  });
}
