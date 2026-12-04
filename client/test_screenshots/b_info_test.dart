// Section 11: Info menu and its sub-sheets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';

import 'b_helpers.dart';
import 'shot.dart';

const sec = '11 Info';
const me = 5;

void main() {
  final base = developedGame(slots: [me], turns: 40);

  Future<void> openInfo(WidgetTester tester) async {
    await closeSheet(tester);
    await tapText(tester, tr('info'), last: true);
  }

  btour('info', sec, (tester) async {
    final s = base.copy();
    await startGame(tester, s);
    final realm = s.realm(me);

    await openInfo(tester);
    await shot(
      tester,
      'Info-Menü (Mein Reich)',
      note:
          'Kennzahlen des Reiches, dazu Ereignisse, Siedlungen, Dynastien, Chronik und App-Version.',
    );

    // Event feed + filters.
    await tapText(tester, tr('eventFeed'));
    await shot(
      tester,
      'Info › Ereignisse (Filter: Relevant)',
      note: 'Ereignis-Chronik der letzten Jahre, nach Jahr gruppiert.',
    );
    for (final (key, label) in [
      ('ev.filterMine', 'Mein Reich'),
      ('ev.filterWars', 'Kriege'),
      ('ev.filterDynasty', 'Dynastie'),
      ('ev.filterWorld', 'Welt'),
      ('ev.filterAll', 'Alle'),
    ]) {
      if (find.text(tr(key)).evaluate().isEmpty) continue;
      await tapText(tester, tr(key));
      await shot(
        tester,
        'Info › Ereignisse (Filter: $label)',
        note: 'Filterchips oben schränken die Ereignisliste ein.',
      );
    }

    await openInfo(tester);
    await tapText(tester, tr('menus.settlements', {'n': realm.towns.length}));
    await shot(
      tester,
      'Info › Siedlungen',
      note: 'Eigene Dörfer und Städte mit Größe, Einwohnern und Besatzung.',
    );

    await openInfo(tester);
    await tapText(tester, tr('chronicle'));
    await shot(
      tester,
      'Info › Chronik',
      note: 'Kaiser und Sultane der Geschichte – das Ziel: die Kaiserkrone.',
    );

    await openInfo(tester);
    await tapText(tester, tr('menus.dynasties'));
    await shot(
      tester,
      'Info › Dynastien (Rangliste)',
      note: 'Alle Reiche nach Größe; eigenes Reich markiert, fremde mit bekannten Spionage-Infos.',
    );
    // Own dynasty.
    final own = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.textContaining(realmName(me)),
    );
    if (own.evaluate().isNotEmpty) {
      await tester.ensureVisible(own.first);
      await tester.tap(own.first, warnIfMissed: false);
      await settle(tester, rounds: 4);
      await shot(
        tester,
        'Info › Dynastien › Eigene Dynastie',
        note: 'Mitglieder mit Alter, Ehe und Kindern; oben rechts der Stammbaum.',
      );
      final treeBtn = find.byTooltip(tr('menus.familyTree'));
      if (treeBtn.evaluate().isNotEmpty) {
        await tester.tap(treeBtn.first);
        await settle(tester, rounds: 6);
        await shot(
          tester,
          'Info › Dynastien › Stammbaum',
          note: 'Stammbaum der eigenen Dynastie (verschiebbar, zoombar). Auffällig: die Personenkarten laufen unten um 2 px über (rot-weiße Debug-Markierung, Text abgeschnitten).',
        );
      }
    }
    // A foreign dynasty.
    await openInfo(tester);
    await tapText(tester, tr('menus.dynasties'));
    int size(r) => (r.tileCount as List<int>).fold(0, (a, b) => a + b);
    final ranked = [
      for (final r in s.realms)
        if (r.slot != me && !r.isVacant) r,
    ]..sort((a, b) => size(b).compareTo(size(a)));
    final other = ranked.first;
    final foreign = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.textContaining(realmName(other.slot)),
    );
    if (foreign.evaluate().isNotEmpty) {
      await tester.ensureVisible(foreign.first);
      await tester.tap(foreign.first, warnIfMissed: false);
      await settle(tester, rounds: 4);
      await shot(
        tester,
        'Info › Dynastien › Fremde Dynastie',
        note: 'Die Dynastie eines anderen Reiches.',
      );
      final treeBtn = find.byTooltip(tr('menus.familyTree'));
      if (treeBtn.evaluate().isNotEmpty) {
        await tester.tap(treeBtn.first);
        await settle(tester, rounds: 6);
        await shot(
          tester,
          'Info › Dynastien › Stammbaum (fremd)',
          note: 'Stammbaum einer fremden Dynastie (gleicher 2-px-Überlauf der Karten).',
        );
      }
    }

    // HUD menu → Mein Reich is the same sheet; HUD menu → Zum Königssitz.
    await closeSheet(tester);
    await tester.tap(find.byIcon(Icons.menu).first);
    await settle(tester, rounds: 4);
    await tapText(tester, tr('game.menuMyRealm'));
    await shot(
      tester,
      'HUD-Menü › Mein Reich',
      note: 'Während eines Krieges der einzige Weg ins Info-Menü (die Menüleiste ist dann ausgeblendet).',
    );
  });
}
