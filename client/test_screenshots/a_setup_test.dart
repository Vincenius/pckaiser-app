import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/setup_screen.dart';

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

    // Country dropdown.
    await tester.tap(find.byIcon(Icons.arrow_drop_down).first);
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Land wählen',
      note: 'Auswahl des Landes (Zufällig oder eines der Reiche)',
    );
    final pick = find.text(realmName(5));
    if (pick.evaluate().isNotEmpty) {
      await tester.tap(pick.last);
    } else {
      await tester.tapAt(const Offset(10, 10));
    }
    await settle(tester);

    await scrollTo(tester, find.text(tr('game.colorLabel')));
    await tester.drag(_scroll, const Offset(0, -200));
    await settle(tester);
    await shot(
      tester,
      'Neues Spiel › Farbe wählen',
      note: 'Wappenfarbe des Reichs: automatisch oder eine feste Farbe',
    );

    for (final name in ['Bernd', 'Clara']) {
      await scrollTo(tester, find.text(tr('setup.addPlayer')));
      await tapText(tester, tr('setup.addPlayer'));
      final n = find.byType(TextField).evaluate().length;
      // Founder name of the new card: second-last field (name, Dorf).
      await tester.enterText(find.byType(TextField).at(n - 2), name);
      await settle(tester);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await scrollTo(tester, find.text(tr('setup.playerN', {'n': 2})));
    await shot(
      tester,
      'Neues Spiel › Weitere Spieler',
      note: 'Hot-Seat: bis zu 16 Menschen an einem Gerät, jeder mit eigener Karte',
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
    await tester.tap(find.text(tr('setup.startGame')));
    await settle(tester, rounds: 10);
    await shot(
      tester,
      'Neues Spiel › Spielstand überschreiben?',
      note: 'Ein Spielstand mit diesem Namen existiert bereits',
    );
  });
}
