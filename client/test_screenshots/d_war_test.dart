import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';

import 'd_helpers.dart';
import 'shot.dart';

const sec = '12 Krieg (lokal)';

void main() {
  tour('Krieg gegen KI', sec, (tester) async {
    await tester.runAsync(loadSymbolFallback);
    final state = grownGame([5, 9]);
    final enemy = state.map
        .realmNeighbors(5)
        .firstWhere((s) => state.dynasty(s).status != gc.DynastyStatus.human);
    final border = borderTile(state, 5, enemy);
    final own = state.realm(5);
    own.treasury = 3000;
    own.troops.addAll([
      troop('Grenzwacht', 140, gc.TroopClass.infanterie, border),
      troop('Reiterei', 90, gc.TroopClass.kavallerie, border),
    ]);
    await openGame(tester, state);
    await beginTurn(tester);
    await look(tester, border.$1, border.$2);
    await shot(
      tester,
      'Vor dem Krieg › Truppen an der Grenze',
      note: 'Sachsen hat Truppen an der Grenze zu ${realmName(enemy)} zusammengezogen',
    );
    await tapText(tester, tr('military'));
    await shot(tester, 'Militär-Menü › Krieg erklären');
    await tapText(tester, tr('declareWar'));
    await shot(
      tester,
      'Feldzug planen › Ziel wählen',
      note: 'Nachbarn oben, Reiche ohne gemeinsame Grenze eingeklappt',
    );
    await tapText(tester, realmName(enemy));
    await shot(tester, 'Feldzug planen › Ziel gewählt');
    await tester.tap(find.byKey(const ValueKey('declare-war')));
    await settle(tester, rounds: 10);
    await closePopups(tester);
    await shot(tester, 'Krieg › Runde 1 › Kriegsleiste und Befehle');
    final cap = (state.realm(enemy).capitalX, state.realm(enemy).capitalY);
    await look(tester, border.$1, border.$2 - 1, zoom: 1.3);
    // Units at the border: index of Grenzwacht.
    await selectAt(tester, border.$1, border.$2);
    await shot(
      tester,
      'Krieg › Truppe ausgewählt',
      note: 'Antippen wählt eine Armee; die Leiste zeigt Stärke und Züge',
    );
    await tapText(tester, tr('war.troopsAction'));
    await shot(tester, 'Krieg › Truppenübersicht', note: 'Eigene und gesichtete feindliche Armeen');
    await popToRoot(tester);

    // March next to the enemy seat.
    final front = (cap.$1, cap.$2 + 1);
    await tapTile(tester, front.$1, front.$2, rounds: 12);
    await closePopups(tester);
    await shot(tester, 'Krieg › Marsch vor den Königssitz',
        note: 'Die Armee zieht Feld für Feld auf das gewählte Ziel zu');

    // Plunder with the cavalry.
    final c2 = warController(tester);
    final loot = nearestTile(c2.state, enemy, front.$1, front.$2, (x, y) =>
        c2.state.map.buildingAt(x, y) != gc.Building.none &&
        (x, y) != cap &&
        !c2.state.realm(enemy).troops.any((t) => t.x == x && t.y == y) &&
        !c2.state.realm(5).troops.any((t) => t.x == x && t.y == y));
    debugPrint('loot $loot');
    await selectAt(tester, border.$1, border.$2);
    if (loot != null) {
      await tapTile(tester, loot.$1, loot.$2, rounds: 12);
      await closePopups(tester);
      await shot(tester, 'Krieg › Reiterei auf Feindesland',
          note: 'Bereit zum Plündern');
      await tapText(tester, tr('war.plunderAction'), rounds: 10);
      await shot(tester, 'Krieg › Plünderungsbericht');
      await closePopups(tester);
    }

    // Attack the seat.
    await selectAt(tester, front.$1, front.$2);
    await tapTile(tester, cap.$1, cap.$2);
    await shot(tester, 'Krieg › Angriffsvorschau',
        note: 'Erster Tipp zeigt, was über den Gegner bekannt ist; '
            'ein zweiter Tipp auf dasselbe Feld greift an');
    await attack(tester, cap);
    await shot(tester, 'Krieg › Schlachtbericht');
    await closePopups(tester);
    await shot(tester, 'Krieg › Königssitz besetzt',
        note: 'Wer den Sitz eine volle Runde hält, gewinnt');

    await tapText(tester, tr('war.peaceAction'));
    await shot(tester, 'Krieg › Frieden angeboten',
        note: 'Die Aktion zeigt „Angeboten“; erneut tippen zieht das Angebot zurück');
    await tapText(tester, tr('uxw.peaceOffered'));

    await tapText(tester, tr('war.endRound'), rounds: 30);
    await shot(tester, 'Krieg › Rundenbericht');
    await closePopups(tester);
    await settle(tester, rounds: 10);
    await look(tester, front.$1, front.$2, zoom: 1.3);
    await shot(tester, 'Krieg › Runde 2');

    // Round 2: storm the seat again.
    await selectAt(tester, front.$1, front.$2);
    await tapTile(tester, cap.$1, cap.$2);
    await attack(tester, cap);
    await shot(tester, 'Krieg › Schlacht um den Königssitz');
    await closePopups(tester);
    await shot(tester, 'Krieg › Königssitz erobert',
        note: 'Banner: Halte den Sitz bis zum Rundenende');

    await tapText(tester, tr('war.endRound'), rounds: 4);
    await shot(tester, 'Krieg › Runde beenden › Züge des Gegners',
        note: 'Die Bewegungen des Gegners werden auf der Karte abgespielt');
    await settle(tester, rounds: 30);
    await shotPopups(tester, 'Kriegsende');
    await settle(tester, rounds: 6);
    await shot(tester, 'Nach dem Krieg › Pommern erobert',
        note: 'Königssitz gehalten: das ganze Land fällt an Sachsen');
    await tapText(tester, tr('endTurn'), rounds: 8);
    await shotPopups(tester, 'Zug beenden');
    await settle(tester, rounds: 10);
    await shot(tester, 'Nach dem Krieg › Gerät an Bernd');
    await tapIfShown(tester, tr('yourTurn'), rounds: 8);
    await shotPopups(tester, 'Nach dem Krieg › Jahresbericht Bernd');
  });

  tour('Siegerfrieden', sec, (tester) async {
    final state = grownGame([5, 9]);
    final enemy = state.map
        .realmNeighbors(5)
        .firstWhere((s) => state.dynasty(s).status != gc.DynastyStatus.human);
    final border = borderTile(state, 5, enemy);
    state.realm(5).troops.add(
      troop('Grenzwacht', 140, gc.TroopClass.infanterie, border),
    );
    final war = gc.startWar(state, 5, enemy, gc.Rng(1));
    war.phase = gc.WarPhase.settlement;
    war.winnerSlot = 5;
    war.remainingClaim = 300;
    war.actingSlot = 5;
    await openGame(tester, state);
    await beginTurn(tester);
    await look(tester, border.$1, border.$2 - 1, zoom: 1.0);
    await shot(tester, 'Siegerfrieden › Land einfordern',
        note: 'Nach dem Sieg nach Punkten: die Felder bis zur Forderung '
            'sind schon vorgewählt, die Auswahl bleibt änderbar');
    final c = warController(tester);
    c.clearSettlementSelection();
    await settle(tester, rounds: 2);
    final cs = c.state;
    final picks = <(int, int)>[];
    for (final dy in [-1, -2]) {
      for (final dx in [0, -1, 1, -2, 2]) {
        if (picks.length >= 3) break;
        final x = border.$1 + dx, y = border.$2 + dy;
        if (cs.map.inBounds(x, y) && cs.map.ownerAt(x, y) == enemy) {
          picks.add((x, y));
        }
      }
    }
    for (final t in picks) {
      await tapTile(tester, t.$1, t.$2, rounds: 3);
    }
    await shot(tester, 'Siegerfrieden › Felder ausgewählt',
        note: 'Eigene Auswahl: Antippen oder Ziehen markiert Felder; der '
            'Balken zeigt ihren Wert, ein Rest wird in Talern bezahlt');
    await tester.tap(find.byKey(const ValueKey('war-claim-finish')));
    await settle(tester, rounds: 10);
    await shotPopups(tester, 'Siegerfrieden › Friedensvertrag');
    await shot(tester, 'Siegerfrieden › Karte nach dem Frieden');
  });

  tour('KI greift an', sec, (tester) async {
    final state = grownGame([5, 9]);
    final enemy = state.map
        .realmNeighbors(5)
        .firstWhere((s) => state.dynasty(s).status != gc.DynastyStatus.human);
    final mine = borderTile(state, 5, enemy);
    final theirs = borderTile(state, enemy, 5);
    state.realm(5).troops.add(
      troop('Grenzwacht', 90, gc.TroopClass.infanterie, mine),
    );
    state.realm(enemy).troops.addAll([
      troop('Sturmhaufen', 160, gc.TroopClass.infanterie, theirs),
      troop('Ritter', 80, gc.TroopClass.kavallerie, theirs),
    ]);
    final events = <gc.GameEvent>[];
    gc.startWar(state, enemy, 5, gc.Rng(3), events: events);
    state.events.add(gc.GameEvent(
      year: state.year,
      slot: enemy,
      type: 'warDeclared',
      visibility: gc.EventVisibility.public,
      participants: [enemy, 5],
      payload: {'targetSlot': 5},
    ));
    state.events.addAll(events);
    await openGame(tester, state);
    await shot(tester, 'Verteidigung › Übergabe an den Angegriffenen');
    await tapIfShown(tester, tr('yourTurn'), rounds: 8);
    await shotPopups(tester, 'Verteidigung › Krieg!');
    await look(tester, mine.$1, mine.$2 - 1, zoom: 1.2);
    await shot(tester, 'Verteidigung › Kriegsleiste',
        note: '${realmName(enemy)} greift Sachsen an; Sachsen zieht zuerst');
    await tapText(tester, tr('war.endRound'), rounds: 3);
    await shot(tester, 'Verteidigung › Gegner zieht',
        note: 'Wiedergabe der feindlichen Züge auf der Karte');
    await settle(tester, rounds: 30);
    await shotPopups(tester, 'Verteidigung › Rundenbericht');
    await shot(tester, 'Verteidigung › Runde 2');
  });

  tour('Krieg zwischen zwei Spielern (Hot-Seat)', sec, (tester) async {
    final state = grownGame([5, 9]);
    final border = borderTile(state, 5, 9);
    state.realm(5).troops.addAll([
      troop('Grenzwacht', 140, gc.TroopClass.infanterie, border),
      troop('Reiterei', 90, gc.TroopClass.kavallerie, border),
    ]);
    final their = borderTile(state, 9, 5);
    state.realm(9).troops.add(
      troop('Flandrische Garde', 110, gc.TroopClass.infanterie, their),
    );
    await openGame(tester, state);
    await beginTurn(tester);
    await tapText(tester, tr('military'));
    await tapText(tester, tr('declareWar'));
    await tapText(tester, realmName(9));
    await shot(tester, 'Hot-Seat-Krieg › Feldzug gegen Mitspieler',
        note: 'Gegen einen Menschen: wer führt (ich, Computer oder später); '
            'Startzeiten nur online');
    await tester.tap(find.byKey(const ValueKey('declare-war')));
    await settle(tester, rounds: 10);
    await shotPopups(tester, 'Hot-Seat-Krieg › Erklärung');
    await shot(tester, 'Hot-Seat-Krieg › Gerät an den Verteidiger',
        note: 'Bernd (Flandern) muss nun seinen Kriegsplan wählen');
    await tapIfShown(tester, tr('yourTurn'), rounds: 8);
    await shot(tester, 'Hot-Seat-Krieg › Kriegserklärung an Bernd',
        note: 'Selbst führen, dem Computer überlassen oder erst mobilmachen');
    debugPrint('buttons: ${dialogButtonTexts()}');
    await tapText(tester, tr('dec.warPlanLater'), rounds: 8);
    await shotPopups(tester, 'Hot-Seat-Krieg › Mobilmachung');
    await look(tester, their.$1, their.$2, zoom: 1.2);
    await shot(tester, 'Hot-Seat-Krieg › Vorbereitung',
        note: 'Vorbereitungsfenster: Status, Plan und Aufstellung jeder Truppe');
    await tapTile(tester, their.$1, their.$2);
    await shot(tester, 'Hot-Seat-Krieg › Vorbereitung › Truppe aufstellen',
        note: 'Halten oder angreifen, pro Truppe');
    await tapText(tester, tr('war.choose'), rounds: 8);
    await shot(tester, 'Hot-Seat-Krieg › Kriegsplan wählen',
        note: 'Wer führt das Heer: jede Antwort nennt ihre Folge');
    await tester.tap(find.byKey(const ValueKey('war-command-me')));
    await settle(tester, rounds: 10);
    await shotPopups(tester, 'Hot-Seat-Krieg › Kriegsbeginn');
    await settle(tester, rounds: 6);
    await shot(tester, 'Hot-Seat-Krieg › Gerät an den Angreifer',
        note: 'Beide haben gewählt: die erste Kriegsrunde beginnt');
    if (find.text(tr('yourTurn')).evaluate().isNotEmpty) {
      await tapIfShown(tester, tr('yourTurn'), rounds: 8);
      await shotPopups(tester, 'Hot-Seat-Krieg › Rundenbeginn');
    }
    await look(tester, border.$1, border.$2, zoom: 1.2);
    await shot(tester, 'Hot-Seat-Krieg › Runde 1 › Anna zieht');
    await selectAt(tester, border.$1, border.$2);
    await tapTile(tester, their.$1, their.$2);
    await shot(tester, 'Hot-Seat-Krieg › Angriff auf Mitspieler',
        note: 'Angriffsvorschau; ein zweiter Tipp greift an');
    if (find.byKey(const ValueKey('war-attack')).evaluate().isNotEmpty) {
      await attack(tester, their);
      await shotPopups(tester, 'Hot-Seat-Krieg › Schlacht');
    }
    await tapText(tester, tr('war.endRound'), rounds: 10);
    await shotPopups(tester, 'Hot-Seat-Krieg › Runde beendet');
    await shot(tester, 'Hot-Seat-Krieg › Gerät an Bernd (Kriegsrunde)',
        note: 'Im Hot-Seat-Krieg wechselt das Gerät nach jeder Runde');
    if (find.text(tr('yourTurn')).evaluate().isNotEmpty) {
      await tapIfShown(tester, tr('yourTurn'), rounds: 8);
      await shotPopups(tester, 'Hot-Seat-Krieg › Bernd');
      await look(tester, their.$1, their.$2, zoom: 1.2);
      await shot(tester, 'Hot-Seat-Krieg › Runde 1 › Bernd antwortet');
      await tapText(tester, tr('war.peaceAction'));
      await shot(tester, 'Hot-Seat-Krieg › Bernd bietet Frieden an');
    }
  });
}

/// Attacks [target] after the preview: the preview's attack button (same
/// as a second tap on the target), then waits for the battle.
Future<void> attack(WidgetTester tester, (int, int) target) async {
  final button = find.byKey(const ValueKey('war-attack'));
  if (button.evaluate().isNotEmpty) {
    await tester.tap(button);
  } else {
    await tapTile(tester, target.$1, target.$2, rounds: 2);
  }
  await settle(tester, rounds: 30);
}

List<String> dialogButtonTexts() => [
  for (final e in find
      .descendant(
        of: find.byType(Dialog),
        matching: find.byType(Text),
      )
      .evaluate())
    (e.widget as Text).data ?? '',
];

/// Screenshots every dialog in turn, then closes it.
Future<void> shotPopups(WidgetTester tester, String title) async {
  for (var i = 1; i <= 8; i++) {
    await settle(tester, rounds: 6);
    if (!popupOpen()) return;
    final name = dialogTitle();
    await shot(tester, name == null ? '$title ($i)' : '$title › $name');
    await closePopups(tester, max: 1);
  }
}

/// The title text of the top-most dialog, if any.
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
