// Section 05: turn start, turn report, decisions.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';

import 'b_helpers.dart';
import 'shot.dart';

const sec = '05 Zugbeginn & Entscheidungen';
const me = 5;

gc.GameEvent ev(gc.GameState s, String type, int slot, Map<String, dynamic> p) =>
    gc.GameEvent(
      year: s.year,
      slot: slot,
      type: type,
      visibility: gc.EventVisibility.public,
      payload: p,
    );

/// Members of [slot]'s dynasty.
List<gc.Person> members(gc.GameState s, int slot) => [
  for (final id in s.dynasty(slot).memberIds)
    if (s.persons[id] != null) s.persons[id]!,
];

/// Some other AI realm with a living ruler.
int otherSlot(gc.GameState s, {int skip = 0}) {
  var seen = 0;
  for (final r in s.realms) {
    if (r.slot == me || r.isVacant) continue;
    if (s.dynasty(r.slot).status != gc.DynastyStatus.ai) continue;
    if (seen++ == skip) return r.slot;
  }
  return 1;
}

Future<void> pressLast(WidgetTester tester) => dismissDialogs(tester, max: 1);

/// Pumps the game on [state], begins the turn, dismisses the report and
/// captures the first decision dialog.
Future<void> decisionShot(
  WidgetTester tester,
  gc.GameState state,
  gc.PendingDecision decision,
  String title,
  String note,
) async {
  final s = state.copy();
  s.pendingDecisions
    ..clear()
    ..add(decision);
  await tester.pumpWidget(const SizedBox());
  await settle(tester, rounds: 1);
  await pumpGame(tester, s, startTurn: false);
  await tapIfShown(tester, tr('yourTurn'));
  await settle(tester, rounds: 4);
  await pressLast(tester); // turn report → Weiter
  await settle(tester, rounds: 4);
  await shot(tester, title, note: note);
}

void main() {
  final base = developedGame(slots: [me], turns: 32);
  final duo = developedGame(slots: [me, 9], turns: 40);

  btour('handoff', sec, (tester) async {
    await pumpGame(tester, duo.copy(), startTurn: false);
    await shot(
      tester,
      'Spieler wechseln (Hot-Seat)',
      note:
          'Mehrere Spieler an einem Gerät: der Bildschirm verdeckt den Zug des Vorgängers, bis der nächste übernimmt.',
    );
  });

  btour('single start', sec, (tester) async {
    await pumpGame(tester, base.copy(), startTurn: false);
    await shot(
      tester,
      'Zugbeginn (Einzelspieler)',
      note: 'Mit nur einem menschlichen Spieler: Startbildschirm mit Jahr und Reich.',
    );
  });

  btour('turn report', sec, (tester) async {
    final s = base.copy();
    final other = otherSlot(s);
    final third = otherSlot(s, skip: 1);
    final ruler = s.person(s.realm(other).rulerId);
    s.events.addAll([
      ev(s, 'crowned', other, {
        'name': ruler?.name ?? 'Otto',
        'office': 'kaiser',
        'votes': null,
      }),
      ev(s, 'assassination', third, {'victim': 'Graf Ulrich'}),
      ev(s, 'wedding', other, {'a': 'Heinrich', 'b': 'Mathilde'}),
      ev(s, 'peasantRevolt', me, {'men': 12, 'people': 40, 'taler': 150}),
    ]);
    await pumpGame(tester, s, startTurn: false);
    await tapIfShown(tester, tr('yourTurn'));
    await settle(tester, rounds: 6);
    await shot(
      tester,
      'Rundenbericht',
      note:
          'Bericht zum Zugbeginn: wichtige Ereignisse (hier Kaiserkrönung, Bauernaufstand), dann Steuern, Handel, Schatzkammer.',
    );
    // Scroll the report to its end.
    final scrollables = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Scrollable),
    );
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.first, const Offset(0, -2000));
      await settle(tester, rounds: 3);
      await shot(
        tester,
        'Rundenbericht (gescrollt)',
        note: 'Unterer Teil des Berichts: Bevölkerung, Beliebtheit, Züge und Neuigkeiten aus aller Welt.',
      );
    }
    await dismissDialogs(tester);
    await shot(tester, 'Karte nach dem Rundenbericht', note: 'Der Zug läuft: HUD oben, Menüleiste unten.');
  });

  btour('decisions', sec, (tester) async {
    final s = base;
    final mine = members(s, me);
    final ruler = s.person(s.realm(me).rulerId)!;
    final other = otherSlot(s);
    final otherRuler = s.person(s.realm(other).rulerId)!;
    final foreign = members(s, other);
    final third = otherSlot(s, skip: 1);
    final thirdRuler = s.person(s.realm(third).rulerId)!;
    final target = mine.firstWhere(
      (p) => p.spouseId == null && p.age >= 14,
      orElse: () => ruler,
    );
    final proposer = [
      ...foreign,
      ...members(s, third),
    ].firstWhere(
      (p) => p.spouseId == null && p.age >= 14 && p.gender != target.gender,
      orElse: () => otherRuler,
    );

    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd1',
        type: 'marriageConsent',
        decidingSlot: me,
        payload: {'proposerId': proposer.id, 'targetId': target.id},
      ),
      'Entscheidung › Heiratsantrag erhalten',
      'Ein anderes Reich hält um ein Mitglied der eigenen Dynastie an.',
    );

    final child = mine.lastWhere((p) => p.id != ruler.id, orElse: () => ruler);
    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd2',
        type: 'childName',
        decidingSlot: me,
        payload: {
          'childId': child.id,
          'suggestedName': child.name,
          'parent': ruler.name,
          'partner': null,
          'gender': child.gender,
        },
      ),
      'Entscheidung › Kind benennen',
      'Ein Kind wurde geboren: Namen vergeben (Vorschlag vorausgefüllt).',
    );

    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd3',
        type: 'heirChoice',
        decidingSlot: me,
        payload: {
          'deceasedName': 'Konrad',
          'candidateIds': [for (final p in mine.take(4)) p.id],
          'provisionalHeirId': mine.first.id,
          'slots': [me],
        },
      ),
      'Entscheidung › Erbe wählen',
      'Der Herrscher ist gestorben: einen Nachfolger aus der Dynastie bestimmen.',
    );

    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd4',
        type: 'electorVote',
        decidingSlot: me,
        payload: {
          'office': 'kaiser',
          'electorId': ruler.id,
          'finalistIds': [otherRuler.id, thirdRuler.id],
          'bribes': {'${otherRuler.id}': 300, '${thirdRuler.id}': 0},
        },
      ),
      'Entscheidung › Kaiserwahl (Stimme abgeben)',
      'Als Kurfürst eine Stimme abgeben; Bestechungsgelder der Kandidaten stehen dabei.',
    );

    final electors = [
      for (final r in s.realms)
        if (r.slot != me && !r.isVacant && r.rulerId != null) r.rulerId!,
    ].take(5).toList();
    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd5',
        type: 'electionBribe',
        decidingSlot: me,
        payload: {
          'office': 'kaiser',
          'finalistId': ruler.id,
          'electorIds': electors,
        },
      ),
      'Entscheidung › Kurfürsten bestechen',
      'Als Kandidat der Kaiserwahl Geld an Kurfürsten verteilen.',
    );

    for (final (i, option) in ['abdication', 'convertOrDie', 'forcedMarriage', 'stripSeat'].indexed) {
      final label = switch (option) {
        'abdication' => 'Abdankung erzwingen',
        'convertOrDie' => 'Bekehrung oder Tod',
        'forcedMarriage' => 'Zwangsheirat',
        _ => 'Kurfürstensitz entziehen',
      };
      await decisionShot(
        tester,
        s,
        gc.PendingDecision(
          id: 'c$i',
          type: 'coercion',
          decidingSlot: me,
          payload: {
            'option': option,
            'victorId': ruler.id,
            'capturedRulerId': otherRuler.id,
          },
        ),
        'Entscheidung › Gefangener Herrscher: $label',
        'Nach einem Sieg: Was geschieht mit dem gefangenen Herrscher?',
      );
    }

    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd6',
        type: 'convertOrDie',
        decidingSlot: me,
        payload: {'capturedRulerId': ruler.id, 'religion': 'islam'},
      ),
      'Entscheidung › Konvertieren oder sterben',
      'Der eigene Herrscher ist gefangen: der Sieger verlangt den Glaubenswechsel.',
    );

    final otherTroops = s.realm(other).troops;
    final troop = otherTroops.isNotEmpty
        ? otherTroops.first
        : gc.Troop(id: 999, name: 'Rote Lanze', men: 40, troopClass: 0, quality: 1, garrisonCounted: true, x: 0, y: 0);
    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd7',
        type: 'troopTransfer',
        decidingSlot: me,
        payload: {'sourceSlot': other, 'sourceTroop': troop.toJson()},
      ),
      'Entscheidung › Truppe geschenkt bekommen',
      'Ein anderes Reich überlässt eine Truppe; danach wird ihr Standort auf der Karte gewählt.',
    );
    await pressLast(tester);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'Entscheidung › Standort der geschenkten Truppe wählen',
      note: 'Kartenauswahl: Feld im eigenen Reich antippen. Auffällig: der Hinweistext passt auf 390 dp nicht in das Banner und läuft über den Rand (gelb-schwarz = Overflow-Markierung im Debug-Build).',
    );

    await decisionShot(
      tester,
      s,
      gc.PendingDecision(
        id: 'd8',
        type: 'relocateCapital',
        decidingSlot: me,
        payload: const {},
      ),
      'Entscheidung › Neuen Königssitz wählen',
      'Der Königssitz ging verloren: eine gold markierte Stadt/Burg als neuen Sitz antippen. Auch hier läuft der Hinweistext auf 390 dp über das Banner hinaus.',
    );
  });
}
