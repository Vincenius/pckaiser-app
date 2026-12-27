import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';

import 'd_helpers.dart';
import 'shot.dart';

const sec = '13 Spielende & Krisen';

gc.GameState? _hotSeat;
gc.GameState? _solo;

gc.GameState _clone(gc.GameState s) => gc.GameState.fromJson(
  jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
);

/// Anna (Sachsen) and Bernd (Flandern), Anno 1010.
gc.GameState hotSeat() => _clone(_hotSeat ??= grownGame([5, 9]));

/// Anna alone against the computer, Anno 1010.
gc.GameState solo() => _clone(_solo ??= grownGame([5]));

/// Ends the turn through the dock, answering the "moves left" question.
Future<void> endTurn(WidgetTester tester, {int rounds = 30}) async {
  await tapText(tester, tr('endTurn'));
  await settle(tester, rounds: 6);
  if (popupOpen()) {
    await tapText(tester, tr('endTurn'), last: true);
  }
  await settle(tester, rounds: rounds);
}

/// Shoots every popup in turn until none is left.
Future<void> shotPopups(WidgetTester tester, String title) async {
  for (var i = 1; i <= 8; i++) {
    await settle(tester, rounds: 6);
    if (!popupOpen()) return;
    final name = dialogTitle();
    final label = name == null ? '$title ($i)' : '$title › $name';
    await shot(tester, label);
    await scrollDialog(tester, label);
    await closePopups(tester, max: 1);
  }
}

/// Scrolls a long dialog to its end and shoots the rest.
Future<void> scrollDialog(WidgetTester tester, String label) async {
  final dialog = find.byType(Dialog).evaluate().isNotEmpty
      ? find.byType(Dialog).last
      : find.byType(AlertDialog).last;
  final scroll = find.descendant(of: dialog, matching: find.byType(Scrollable));
  if (scroll.evaluate().isEmpty) return;
  final pos = tester.state<ScrollableState>(scroll.first).position;
  if (pos.maxScrollExtent < 40) return;
  pos.jumpTo(pos.maxScrollExtent);
  await settle(tester, rounds: 4);
  await shot(tester, '$label (weiter unten)');
}

String? dialogTitle() {
  final alerts = find.byType(AlertDialog).evaluate();
  if (alerts.isNotEmpty) {
    final t = (alerts.last.widget as AlertDialog).title;
    if (t is Text) return t.data;
  }
  final texts = find
      .descendant(of: find.byType(Dialog).last, matching: find.byType(Text))
      .evaluate();
  for (final e in texts) {
    final d = (e.widget as Text).data;
    if (d != null && d.trim().isNotEmpty) return d.trim();
  }
  return null;
}

void main() {
  tour('Warnungen in der Runde', sec, (tester) async {
    var state = hotSeat();
    state.realm(5).popularity = 12;
    await openGame(tester, state);
    await beginTurn(tester);
    await shot(
      tester,
      'Warnung › Aufstand droht',
      note:
          'Beliebtheit 12 (unter 20): Warnzeile über dem Dock, rotes Herz '
          'oben. Endet die Runde so, ist das Reich verloren.',
    );

    state = hotSeat();
    state.realm(5).treasury = -2500;
    await openGame(tester, state);
    await beginTurn(tester);
    await shot(
      tester,
      'Warnung › Schulden',
      note: 'Kasse im Minus: Warnzeile über dem Dock.',
    );

    state = hotSeat();
    // War devastation: every grain and livestock field lies waste.
    final map = state.map;
    for (var i = 0; i < map.owner.length; i++) {
      if (map.owner[i] == 5 &&
          (map.building[i] == gc.Building.kornfeld ||
              map.building[i] == gc.Building.weide)) {
        map.devastatedUntil[i] = state.year + 2;
      }
    }
    await openGame(tester, state);
    await beginTurn(tester);
    await shot(
      tester,
      'Warnung › Hunger',
      note:
          'Felder verwüstet, das Volk hungert: die Warnzeile nennt, wie viele '
          'Kornfelder fehlen.',
    );

    state = hotSeat();
    await openGame(tester, state);
    await beginTurn(tester);
    await tapText(tester, tr('endTurn'));
    await settle(tester, rounds: 6);
    await shot(
      tester,
      'Runde beenden › Noch Züge übrig',
      note: 'Rückfrage, wenn noch Aktionen frei sind.',
    );
  });

  tour('Jahresbericht mit Krisen', sec, (tester) async {
    final state = hotSeat();
    final realm = state.realm(5);
    realm.treasury = -24000;
    final events = <gc.GameEvent>[
      gc.GameEvent(
        year: state.year,
        slot: 0,
        type: 'disease',
        visibility: gc.EventVisibility.public,
        payload: {'name': 'Pest'},
      ),
      gc.GameEvent(
        year: state.year,
        slot: 0,
        type: 'earthquake',
        visibility: gc.EventVisibility.public,
        payload: {
          'x': realm.capitalX,
          'y': realm.capitalY,
          'affectedSlots': [5],
        },
      ),
      gc.GameEvent(
        year: state.year,
        slot: 5,
        type: 'debtWarning',
        visibility: gc.EventVisibility.owner,
        payload: {'debt': 24000, 'turnsLeft': 2},
      ),
    ];
    // The ruler dies of the plague: real succession through the engine.
    final ruler = state.person(realm.rulerId)!;
    events.add(
      gc.GameEvent(
        year: state.year,
        slot: 5,
        type: 'personDied',
        visibility: gc.EventVisibility.public,
        payload: {'name': ruler.name, 'age': ruler.age, 'cause': 'Pest'},
      ),
    );
    // A grown son, so the realm passes on instead of the house dying out.
    final son = gc.Person(
      id: state.nextPersonId++,
      name: 'Konrad',
      age: 19,
      dynasty: 5,
      gender: 0,
    );
    state.persons[son.id] = son;
    state.dynasty(5).memberIds.add(son.id);
    ruler.childrenIds.add(son.id);
    final died = <gc.GameEvent>[];
    gc.handleDeath(state, ruler, gc.Rng(5), died);
    state.events.addAll([...events, ...died]);
    await openGame(tester, state);
    await shot(tester, 'Jahresbericht › Übergabe');
    await tapIfShown(tester, tr('yourTurn'));
    await shotPopups(tester, 'Jahresbericht');
    await shot(
      tester,
      'Nach Pest und Thronfolge',
      note: 'Neuer Herrscher, Kasse tief im Minus (Warnzeile).',
    );
  });

  tour('Aufstand beim Mitspieler', sec, (tester) async {
    final state = hotSeat();
    state.realm(5).popularity = 8;
    await openGame(tester, state);
    await beginTurn(tester);
    await shot(
      tester,
      'Aufstand › Anna mit Beliebtheit 8',
      note: 'Anna beendet die Runde trotz Warnung.',
    );
    await endTurn(tester);
    await shot(tester, 'Aufstand › Gerät an Bernd');
    await tapIfShown(tester, tr('yourTurn'));
    await shotPopups(tester, 'Aufstand › Bernds Bericht');
    await shot(
      tester,
      'Aufstand › Sachsen beim Computer',
      note: 'Annas Reich hat eine neue Dynastie, Bernd spielt allein weiter.',
    );
  });

  tour('Niederlage durch Aufstand', sec, (tester) async {
    final state = solo();
    state.realm(5).popularity = 8;
    await openGame(tester, state);
    await beginTurn(tester);
    await endTurn(tester, rounds: 60);
    await closePopups(tester);
    await shot(
      tester,
      'Niederlage › Aufstand',
      note: 'Echter Spielablauf: Runde mit Beliebtheit unter 20 beendet.',
    );
  });

  tour('Niederlage durch Bankrott', sec, (tester) async {
    final state = solo();
    final realm = state.realm(5);
    realm.treasury = -250000;
    realm.debtTurns = gc.bankruptcyGraceTurns - 1;
    await openGame(tester, state);
    await beginTurn(tester);
    await shot(
      tester,
      'Bankrott › Letzte Runde vor der Pfändung',
      note: '250.000 Taler Schulden, die Schonfrist läuft ab.',
    );
    await endTurn(tester, rounds: 60);
    await closePopups(tester);
    await shot(
      tester,
      'Niederlage › Bankrott',
      note: 'Echter Spielablauf: Gläubiger pfänden das Reich.',
    );
  });

  tour('Spielende-Bildschirme', sec, (tester) async {
    Future<void> end(
      String title,
      String type, {
      int slot = 0,
      String? reason,
      String? note,
    }) async {
      final state = solo();
      state.events.add(
        gc.GameEvent(
          year: state.year,
          slot: slot,
          type: type,
          visibility: gc.EventVisibility.public,
          payload: {if (reason != null) 'reason': reason},
        ),
      );
      await openGame(tester, state);
      await settle(tester, rounds: 6);
      await shot(tester, title, note: note);
    }

    await end(
      'Sieg',
      'gameWon',
      slot: 5,
      note: 'Alleinherrscher oder bestes Reich am Spielende.',
    );
    await end('Unentschieden', 'gameDraw');
    for (final (reason, label) in const [
      ('rulerCaptured', 'Herrscher gefangen'),
      ('realmOverrun', 'Reich überrannt'),
      ('dynastyExtinct', 'Dynastie ausgestorben'),
      ('islamicSuccessionCrisis', 'Nachfolgekrise'),
      ('realmInherited', 'Reich an fremdes Haus vererbt'),
    ]) {
      await end(
        'Niederlage › $label',
        'humansDefeated',
        reason: reason,
      );
    }
  });
}
