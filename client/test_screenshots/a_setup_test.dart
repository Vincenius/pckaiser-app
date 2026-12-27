import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/setup_screen.dart';
import 'package:pckaiser/widgets/realm_picker.dart';

import 'a_fakes.dart';
import 'shot.dart';

const s02 = '02 Neues Spiel';

Finder get _scroll => find.byType(Scrollable).first;

Future<void> scrollTo(WidgetTester tester, Finder target, {double dy = 250}) async {
  await tester.scrollUntilVisible(target, dy, scrollable: _scroll);
  await settle(tester, rounds: 3);
}

Future<void> pumpSetup(WidgetTester tester) async {
  await tester.pumpWidget(appA(SetupScreen(saves: saves)));
  await settle(tester, rounds: 6);
}

void main() {
  tour('setup basics', s02, (tester) async {
    await setUpDevice(tester, online: false);
    await pumpSetup(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Anna');
    await settle(tester);
    await tester.tap(find.text(tr('game.female')));
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel',
      note: 'Name des Spielstands und Spieler 1: Name, Geschlecht, Land, erstes Dorf',
    );

    // Realm sheet (replaced the dropdown).
    await tester.tap(find.byType(RealmField).first);
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Land wählen',
      note: 'Auswahl des Landes als Liste mit Wappen: Zufällig oder eines der Reiche',
    );
    await tester.tap(find.text(realmName(5)).last);
    await settle(tester);

    await scrollTo(tester, find.text(tr('game.colorLabel')));
    await tester.drag(_scroll, const Offset(0, -200));
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Farbe wählen',
      note: 'Wappenfarbe des Reichs: automatisch oder eine feste Farbe',
    );

    // Players 2+ are edited in a sheet and listed as compact rows.
    for (final (i, name) in ['Bernd', 'Clara'].indexed) {
      await scrollTo(tester, find.text(tr('uxl.addPlayerHotSeat')));
      await tapText(tester, tr('uxl.addPlayerHotSeat'));
      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.first, name);
      await settle(tester);
      if (i == 0) {
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(tester);
        await shot(
          tester,
          'Neues Spiel › Spieler bearbeiten',
          note: 'Ab Spieler 2: Name, Geschlecht, Land, Dorf und Farbe in einem Blatt',
        );
      }
      await tapText(tester, tr('uxl.done'), last: true);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await scrollTo(tester, find.text('Clara'));
    await shot(
      tester,
      'Neues Spiel › Weitere Spieler',
      note: 'Hot-Seat: bis zu 16 Menschen an einem Gerät; ab Spieler 2 als kompakte Zeile mit Ändern',
    );

    await scrollTo(tester, find.text(tr('setup.rulesetLabel')));
    await tester.drag(_scroll, const Offset(0, -300));
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Regelwerk',
      note: 'Modern (Standard) oder Klassisch (Originalregeln)',
    );
    await tapText(tester, tr('setup.rulesetClassic'));
    await shot(
      tester,
      'Neues Spiel › Regelwerk Klassisch',
      note: 'Klassisch gewählt: die unveränderten Regeln des Originals',
    );

    await scrollTo(tester, find.text(tr('setup.advancedOptions')));
    await tapText(tester, tr('setup.advancedOptions'));
    await scrollTo(tester, find.text(tr('setup.aiStrengthLabel')));
    await tester.drag(_scroll, const Offset(0, -150));
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Erweiterte Optionen',
      note: 'Kartengröße, Anzahl Reiche, Stärke der Computergegner',
    );
    await scrollTo(tester, find.text(tr('setup.mapSizeSmall')), dy: -250);
    await tapText(tester, tr('setup.mapSizeSmall'));
    await shot(
      tester,
      'Neues Spiel › Kartengröße Klein',
      note: 'Klein 48×28: 6–16 Reiche; Reichsanzahl passt sich an',
    );
  });

  tour('setup validation', s02, (tester) async {
    await setUpDevice(tester, online: false);
    await pumpSetup(tester);
    // Clear the founder name of player 1.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '');
    await settle(tester);
    await tester.tap(find.text(tr('setup.startGame')));
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Fehlender Name',
      note: 'Start ohne Herrschernamen: das Feld wird markiert',
    );
  });

  tour('setup overwrite', s02, (tester) async {
    await setUpDevice(tester, online: false);
    await tester.runAsync(
      () => saves.save('Sachsen gegen Bayern', freshGame(slots: [5, 9])),
    );
    await pumpSetup(tester);
    await tester.enterText(find.byType(TextField).first, 'Sachsen gegen Bayern');
    await tester.enterText(find.byType(TextField).at(1), 'Anna');
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    // The existence check reads the save folder (real I/O).
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settle(tester, rounds: 10);
    await shot(
      tester,
      'Neues Spiel › Spielstand existiert schon',
      note: 'Hinweis am Namensfeld; der Startknopf heißt dann „Überschreiben und starten“',
    );
  });
}
