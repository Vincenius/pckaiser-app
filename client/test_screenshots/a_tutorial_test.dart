import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/home_screen.dart';
import 'package:pckaiser/tutorial/tutorial_steps.dart';

import 'a_fakes.dart';
import 'shot.dart';

const s03 = '03 Tutorial';

void main() {
  tour('tutorial', s03, (tester) async {
    await setUpDevice(tester, online: false);
    server.championship = null;
    await tester.pumpWidget(appA(HomeScreen()));
    await settle(tester, rounds: 10);
    await tapText(tester, tr('tutorial'), rounds: 6);
    await waitForMap(tester);
    await settle(tester, rounds: 6);

    final steps = tutorialSteps;
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      await shot(
        tester,
        'Tutorial › Schritt ${i + 1}: ${step.title}',
        note: step.task == null
            ? 'Erklärkarte über der Karte, weiter mit „${tr('tut.next')}“'
            : 'Mit Aufgabe: erst erledigen (oder „${tr('tut.skip')}“), dann geht es weiter',
      );
      if (i == 1) {
        // Minimized chip and the quit question, once.
        await tester.tap(find.byTooltip(tr('tut.minimize')));
        await settle(tester);
        await shot(
          tester,
          'Tutorial › Minimiert',
          note: 'Die Karte ist frei; Antippen holt die Erklärung zurück',
        );
        await tapText(tester, tr('tut.chip', {'step': 2, 'total': steps.length}));
        await tester.tap(find.byTooltip(tr('tut.quitTooltip')));
        await settle(tester);
        await shot(
          tester,
          'Tutorial › Beenden?',
          note: 'Abbrechen führt zurück ins Hauptmenü; das Übungsspiel wird nicht gespeichert',
        );
        await tapText(tester, tr('cancel'));
      }
      if (i == steps.length - 1) break;
      await tapText(tester, step.task == null ? tr('tut.next') : tr('tut.skip'));
    }
  });
}
