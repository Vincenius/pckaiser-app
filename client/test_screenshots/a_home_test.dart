import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/app_version.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/release_notes.dart';
import 'package:pckaiser/screens/championship_screen.dart';
import 'package:pckaiser/screens/home_screen.dart';
import 'package:pckaiser/services/settings_service.dart';
import 'package:pckaiser/widgets/lobby_game_row.dart';
import 'package:pckaiser/widgets/whats_new_dialog.dart';

import 'a_fakes.dart';
import 'shot.dart';

const s01 = '01 Hauptmenü & Optionen';

void fillServer() {
  server
    ..down = false
    ..myMatches = [
      {'id': 'KRONE', 'status': 'active', 'your_turn': true},
      {
        'id': 'ADLER',
        'status': 'active',
        'your_turn': false,
        'awaited_name': 'Bernd',
        'turn_deadline': '2026-12-05T18:00:00Z',
      },
      {'id': 'BURGX', 'status': 'waiting', 'joined': 2, 'is_creator': true},
    ]
    ..publicMatches = []
    ..championship = {
      'year': 2027,
      'joined': 9,
      'seats': 16,
      'joined_by_me': false,
      'starts_at': '2027-11-01T17:00:00Z',
      'match_id': 'WMXXV',
      'settings': {'map_size': 'gross', 'turn_timeout_hours': 24},
    }
    ..championshipResults = [
      {
        'year': 2026,
        'finished_at': '2026-11-29T20:14:00Z',
        'ranking': [
          {'rank': 1, 'name': 'Kunigunde', 'slot': 12, 'reason': 'winner'},
          {'rank': 2, 'name': 'Anna', 'slot': 5, 'reason': 'survived', 'you': true},
          {'rank': 3, 'name': 'Friedrich', 'slot': 1, 'reason': 'survived'},
          {'rank': 4, 'name': 'Ottokar', 'slot': 22, 'reason': 'eliminated', 'year': 1031},
          {'rank': 5, 'name': 'Bernd', 'slot': 9, 'reason': 'left', 'year': 1024},
          {'rank': 6, 'name': 'Mechthild', 'slot': 17, 'reason': 'kicked', 'year': 1019},
          {'rank': 7, 'name': 'Rudolf', 'slot': 3, 'reason': 'eliminated', 'year': 1012},
        ],
      },
      {
        'year': 2025,
        'finished_at': '2025-11-22T21:40:00Z',
        'ranking': [
          {'rank': 1, 'name': 'Friedrich', 'slot': 1, 'reason': 'winner'},
          {'rank': 2, 'name': 'Kunigunde', 'slot': 12, 'reason': 'survived'},
          {'rank': 3, 'name': 'Anna', 'slot': 5, 'reason': 'survived', 'you': true},
        ],
      },
    ];
}

Future<void> writeSaves() async {
  await saves.save(
    'Sachsen gegen Bayern',
    playTurns(freshGame(slots: [5, 9]), 30),
    now: DateTime(2026, 12, 3, 21, 47),
  );
  await saves.save(
    'Einzelspiel Brandenburg',
    playTurns(freshGame(slots: [1], seed: 3), 8),
    now: DateTime(2026, 12, 1, 18, 2),
  );
  await saves.save(
    'Familienabend',
    freshGame(slots: [5, 9, 12, 17], seed: 11),
    now: DateTime(2026, 11, 28, 20, 15),
  );
  await writeFutureSave('Spiel vom Tablet');
}

Future<void> pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(appA(HomeScreen()));
  await settle(tester, rounds: 6);
  for (var i = 0; i < 100; i++) {
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    await settle(tester, rounds: 2);
  }
  await settle(tester, rounds: 4);
}

Future<void> scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await settle(tester, rounds: 3);
}

void main() {
  tour('home first launch', s01, (tester) async {
    await setUpDevice(tester, online: false);
    server.championship = null;
    await pumpHome(tester);
    await shot(
      tester,
      'Hauptmenü › Erster Start',
      note: 'Ohne Spielstände: Tutorial ist die Hauptaktion, kein Online-Profil',
    );
  });

  tour('home with saves', s01, (tester) async {
    await setUpDevice(tester);
    fillServer();
    await tester.runAsync(writeSaves);
    await pumpHome(tester);
    await shot(
      tester,
      'Hauptmenü',
      note: 'Weiterspielen-Karte (Online am Zug), WM-Banner (Anmeldephase), Online-Partien und Spielstände',
    );
    await scrollTo(tester, find.text(tr('about')));
    await shot(
      tester,
      'Hauptmenü › Gespeicherte Spiele',
      note: 'Spielstände mit Jahr, Spielern, Datum; ein Stand braucht ein App-Update',
    );
    await tester.tap(find.text(tr('saveNeedsUpdate')).first);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Hauptmenü › Spielstand neuerer Version',
      note: 'Dialog beim Antippen eines Spielstands aus einer neueren App-Version',
    );
    await tapText(tester, tr('uxl.close'), last: true);
    // Deleting sits in the row's ⋮ menu, behind a destructive confirm.
    final row = find.ancestor(
      of: find.text('Familienabend'),
      matching: find.byType(LobbyGameRow),
    );
    await tester.ensureVisible(row);
    await settle(tester);
    await tester.tap(
      find.descendant(of: row, matching: find.byTooltip(tr('uxl.moreActions'))),
    );
    await settle(tester);
    await shot(
      tester,
      'Hauptmenü › Spielstand-Menü',
      note: 'Löschen liegt im Drei-Punkte-Menü der Zeile, nicht neben der Tippfläche',
    );
    await tapText(tester, tr('delete'), last: true);
    await shot(
      tester,
      'Hauptmenü › Spielstand löschen',
      note: 'Sicherheitsabfrage vor dem Löschen eines Spielstands',
    );
    await tapText(tester, tr('cancel'));
  });

  tour('home server down', s01, (tester) async {
    await setUpDevice(tester);
    fillServer();
    server.down = true;
    await tester.runAsync(writeSaves);
    await pumpHome(tester);
    await shot(
      tester,
      'Hauptmenü › Server nicht erreichbar',
      note: 'Online-Partien konnten nicht geladen werden: Fehlerzeile mit Wiederholen',
    );
  });

  tour('whats new', s01, (tester) async {
    await setUpDevice(tester, online: false);
    server.championship = null;
    await pumpHome(tester);
    final ctx = tester.element(find.byType(HomeScreen));
    final note = releaseNotesFor(appVersion) ?? releaseNotes.first;
    showWhatsNewDialog(ctx, note);
    await settle(tester);
    await shot(
      tester,
      'Hauptmenü › Was ist neu',
      note: 'Erscheint einmal nach einem App-Update (Version ${note.version})',
    );
  });

  tour('options', s01, (tester) async {
    await setUpDevice(tester);
    fillServer();
    await pumpHome(tester);
    await scrollTo(tester, find.text(tr('options')));
    await tapText(tester, tr('options'));
    await shot(
      tester,
      'Hauptmenü › Optionen',
      note: 'Sprache (System/Deutsch/Englisch) und Benachrichtigungen',
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await settle(tester);
    await shot(
      tester,
      'Hauptmenü › Optionen › Benachrichtigungen',
      note: 'Abschaltbare Online-Benachrichtigungen',
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, 600));
    await settle(tester);
    await tapText(tester, tr('languageEnglish'));
    await settle(tester);
    await shot(
      tester,
      'Hauptmenü › Optionen › Sprache Englisch',
      note: 'Nach Umschalten auf Englisch: die ganze App wechselt sofort',
    );
    await popToRoot(tester);
    await tester.pumpWidget(appA(HomeScreen(key: UniqueKey())));
    await settle(tester, rounds: 10);
    await shot(
      tester,
      'Hauptmenü auf Englisch',
      note: 'Hauptmenü nach dem Sprachwechsel',
    );
    await tester.runAsync(
      () => SettingsService.instance!.setLanguageChoice('de'),
    );
    appLocale.value = 'de';
  });

  tour('about', s01, (tester) async {
    await setUpDevice(tester);
    fillServer();
    await tester.runAsync(writeSaves);
    await pumpHome(tester);
    await scrollTo(tester, find.text(tr('about')));
    await tapText(tester, tr('about'));
    await shot(
      tester,
      'Hauptmenü › Über',
      note: 'Beschreibung, Version und Credits',
    );
  });

  tour('championship hall of fame', s01, (tester) async {
    await setUpDevice(tester);
    fillServer();
    await pumpHome(tester);
    await scrollTo(tester, find.text(tr('championship.hallOfFame')));
    await tapText(tester, tr('championship.hallOfFame'), rounds: 10);
    await shot(
      tester,
      'Hauptmenü › Ruhmeshalle (Weltmeisterschaft)',
      note: 'Endstände aller Weltmeisterschaften; eigene Platzierung hervorgehoben',
    );
  });

  tour('championship empty', s01, (tester) async {
    await setUpDevice(tester, online: false);
    server
      ..championship = null
      ..championshipResults = [];
    await tester.pumpWidget(appA(const ChampionshipScreen()));
    await settle(tester, rounds: 10);
    await shot(
      tester,
      'Hauptmenü › Ruhmeshalle ohne Ergebnisse',
      note: 'Noch keine abgeschlossene Weltmeisterschaft / kein Server',
    );
  });
}
