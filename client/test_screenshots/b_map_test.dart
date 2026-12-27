// Section 06: map, HUD, tiles, warnings.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/widgets/warn_line.dart';

import 'b_helpers.dart';
import 'shot.dart';

const sec = '06 Karte & Felder';
const me = 5;

Future<void> fresh(WidgetTester tester, gc.GameState s) =>
    startGame(tester, s);

void main() {
  final base = developedGame(slots: [me], turns: 32);
  final early = developedGame(slots: [me], turns: 3);

  btour('map', sec, (tester) async {
    final s = base.copy();
    await fresh(tester, s);
    final game = mapGame(tester);
    final realm = s.realm(me);
    await shot(
      tester,
      'Karte mit HUD',
      note:
          'Oben: Menü, Wappen, Reich und Jahr, Schatz, Züge, Beliebtheit. Unten: die vier Menüs (Handel, Militär, Spionage, Dynastie) und Runde beenden.',
    );

    // Zoomed out.
    game.focusOnRealm(me, zoom: 0.05);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Karte herausgezoomt',
      note: 'Pinch-Zoom: maximal herausgezoomt, Reiche als farbige Gebiete.',
    );
    game.focusOnRealm(me, zoom: 0.45);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Karte mittlerer Zoom',
      note: 'Übersicht über das eigene Reich und die Nachbarn mit Namensschildern.',
    );
    game.focusOnRealm(me, zoom: 2.5);
    await settle(tester, rounds: 3);
    await shot(
      tester,
      'Karte hineingezoomt',
      note: 'Maximal hineingezoomt auf den Königssitz.',
    );
    game.focusOnRealm(me);
    await settle(tester, rounds: 3);

    // HUD menu.
    await tester.tap(find.byIcon(Icons.menu).first);
    await settle(tester, rounds: 4);
    await shot(
      tester,
      'HUD-Menü (☰)',
      note: 'Zum Königssitz, Mein Reich, Spiel verlassen.',
    );
    await tapText(tester, tr('game.leaveGame'));
    await shot(
      tester,
      'Spiel verlassen – Bestätigung',
      note: 'Lokales Spiel: jeder abgeschlossene Zug ist gespeichert.',
    );
    await tapText(tester, tr('cancel'));

    // Tap on the vitals → Mein Reich (Info sheet).
    await tapText(tester, tr('game.talerAmount', {'n': realm.treasury}));
    await shot(
      tester,
      'HUD › Schatz antippen öffnet „Mein Reich“',
      note: 'Die Werte im HUD führen direkt in die Reichsübersicht.',
    );
    await closeSheet(tester);

    // End turn with moves left.
    await tapText(tester, tr('endTurn'));
    await shot(
      tester,
      'Runde beenden mit übrigen Zügen – Warnung',
      note: 'Ungenutzte Züge verfallen: Rückfrage vor dem Rundenende.',
    );
    await tapText(tester, tr('game.movesLeftBuild'));
  });

  btour('tiles', sec, (tester) async {
    final s = base.copy();
    await fresh(tester, s);
    final game = mapGame(tester);
    final map = s.map;
    final realm = s.realm(me);

    Future<void> tileShot((int, int)? t, String title, String note) async {
      if (t == null) {
        // ignore: avoid_print
        print('NO TILE for $title');
        return;
      }
      game.centerOnTile(t.$1, t.$2);
      await settle(tester, rounds: 2);
      await tapTile(tester, t.$1, t.$2);
      await shot(tester, title, note: note);
      await closeSheet(tester);
    }

    await tileShot(
      (realm.capitalX, realm.capitalY),
      'Feld › Eigener Königssitz',
      'Antippen des eigenen Königssitzes: Feldinfo mit Gebäude und Siedlung.',
    );
    final field = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) == me &&
          (map.buildingAt(x, y) == gc.Building.kornfeld ||
              map.buildingAt(x, y) == gc.Building.weide),
    );
    await tileShot(
      field,
      'Feld › Eigenes bebautes Feld',
      'Bebautes Feld: Abreißen möglich.',
    );
    final town = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) == me &&
          [gc.Building.dorf, gc.Building.markt, gc.Building.stadt]
              .contains(map.buildingAt(x, y)) &&
          (x != realm.capitalX || y != realm.capitalY),
    );
    await tileShot(
      town,
      'Feld › Eigenes Dorf',
      'Siedlung mit Einwohnerzahl.',
    );
    final harbor = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) == me && map.buildingAt(x, y) == gc.Building.hafen,
    );
    await tileShot(
      harbor,
      'Feld › Eigener Hafen (Schiffe)',
      'Am Hafen: Kolonieschiff kaufen bzw. vorhandene Schiffe steuern.',
    );
    final sea = nearCapital(
      s,
      me,
      (x, y) =>
          gc.Terrain.isWater(map.terrainAt(x, y)) &&
          !gc.hafenSiteAnchored(s, me, x, y),
    );
    await tileShot(sea, 'Feld › Offenes Wasser', 'Wasser ohne Bauoption.');
    final foreign = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) != me &&
          map.ownerAt(x, y) != gc.World.niemand &&
          map.buildingAt(x, y) != gc.Building.none,
    );
    await tileShot(
      foreign,
      'Feld › Fremdes Reich',
      'Feld eines anderen Reiches: nur Info, keine Aktion.',
    );
    if (realm.troops.isNotEmpty) {
      final t = realm.troops.first;
      await tileShot(
        (t.x, t.y),
        'Feld › Eigene Truppe',
        'Feld mit eigener Armee: Truppenaktionen erreichbar.',
      );
    }

  });

  btour('build', sec, (tester) async {
    final s = early.copy();
    // Clear one own field next to the seat so an empty own tile exists.
    final cleared = nearCapital(
      s,
      me,
      (x, y) =>
          s.map.ownerAt(x, y) == me &&
          (s.map.buildingAt(x, y) == gc.Building.kornfeld ||
              s.map.buildingAt(x, y) == gc.Building.weide),
    );
    if (cleared != null) {
      final i = s.map.index(cleared.$1, cleared.$2);
      s.realm(me).tileCount[s.map.building[i]]--;
      s.map.building[i] = gc.Building.none;
    }
    await fresh(tester, s);
    final game = mapGame(tester);
    final map = s.map;
    bool land(int x, int y) => gc.Terrain.isLand(map.terrainAt(x, y));

    Future<void> tileShot((int, int)? t, String title, String note) async {
      if (t == null) {
        // ignore: avoid_print
        print('NO TILE for $title');
        return;
      }
      game.centerOnTile(t.$1, t.$2);
      await settle(tester, rounds: 2);
      await tapTile(tester, t.$1, t.$2);
      await shot(tester, title, note: note);
      await closeSheet(tester);
    }

    final empty = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) == me &&
          map.buildingAt(x, y) == gc.Building.none &&
          land(x, y),
    );
    await tileShot(
      empty,
      'Feld › Eigenes leeres Feld (Baumenü)',
      'Bauoptionen mit Preisen: Kornfeld, Weide, Dorf, Burg, Palast (je 1 Zug).',
    );
    final border = nearCapital(
      s,
      me,
      (x, y) =>
          map.ownerAt(x, y) == gc.World.niemand &&
          land(x, y) &&
          map.bordersSlot(x, y, me),
    );
    await tileShot(
      border,
      'Feld › Freies Land an der Grenze',
      'Unbesetztes Nachbarland: Bauen nimmt das Feld gleich mit in Besitz.',
    );
    final site = nearCapital(
      s,
      me,
      (x, y) =>
          gc.Terrain.isWater(map.terrainAt(x, y)) &&
          gc.hafenSiteAnchored(s, me, x, y),
    );
    await tileShot(
      site,
      'Feld › Küstenwasser (Hafen bauen)',
      'Wasserfeld an der eigenen Küste: hier kann ein Hafen gebaut werden.',
    );
    // Build a Dorf: name dialog.
    if (empty != null) {
      game.centerOnTile(empty.$1, empty.$2);
      await tapTile(tester, empty.$1, empty.$2);
      await tapText(tester, buildingName(gc.Building.dorf));
      await shot(
        tester,
        'Bauen › Dorf gründen – Name',
        note: 'Ein neues Dorf bekommt einen Namen (Vorschlag vorausgefüllt).',
      );
      await tapText(tester, tr('cancel'));
      // Build a Kornfeld, then demolish confirm.
      await tapTile(tester, empty.$1, empty.$2);
      await tapText(tester, buildingName(gc.Building.kornfeld));
      await settle(tester, rounds: 4);
      await shot(
        tester,
        'Bauen › Kornfeld gebaut',
        note: 'Nach dem Bau: ein Zug weniger, Schatz verringert. Unten Rückgängig und „Weitere: Kornfeld“ zum Weiterbauen.',
      );
      await tapTile(tester, empty.$1, empty.$2);
      await tapText(tester, tr('demolish'));
      await shot(
        tester,
        'Abreißen – Bestätigung',
        note: 'Abreißen fragt nach.',
      );
      await tapText(tester, tr('cancel'));
      await closeSheet(tester);
      final undo = find.byIcon(Icons.undo);
      if (undo.evaluate().isNotEmpty) {
        await settle(tester, rounds: 30); // build toast fades
        await tester.tap(undo.first);
        await settle(tester, rounds: 4);
        await shot(
          tester,
          'Rückgängig – Bau zurückgenommen',
          note: 'Der Rückgängig-Knopf erscheint nur, solange es etwas zurückzunehmen gibt: Feld, Zug und Taler sind wieder da.',
        );
        await settle(tester, rounds: 30);
      }
    }
    await closeSheet(tester);

    // Field multi-select (long press + drag).
    final anchor = border ?? empty;
    if (anchor != null) {
      game.centerOnTile(anchor.$1, anchor.$2);
      await settle(tester, rounds: 2);
      game.onLongPressTile!(anchor.$1, anchor.$2);
      await settle(tester, rounds: 2);
      game.onBoxDrag!(anchor.$1 + 3, anchor.$2 + 2);
      await settle(tester, rounds: 3);
      await shot(
        tester,
        'Felder-Mehrfachauswahl (lange drücken + ziehen)',
        note: 'Grün markierte Felder werden gemeinsam bebaut.',
      );
      game.onBoxDragEnd!();
      await settle(tester, rounds: 4);
      await shot(
        tester,
        'Felder-Mehrfachauswahl – Bausheet',
        note: 'Nach dem Loslassen: Gebäude für alle markierten Felder wählen.',
      );
      await closeSheet(tester);
    }
  });

  btour('warnings', sec, (tester) async {
    final low = base.copy();
    low.realm(me).popularity = 15;
    await fresh(tester, low);
    await shot(
      tester,
      'Warnung › Aufstand droht',
      note:
          'Beliebtheit unter 20: rotes Herz im HUD und Warnzeile – endet der Zug so, ist das Reich verloren.',
    );

    final line = find.byType(WarnLine);
    if (line.evaluate().isNotEmpty) {
      await tester.tap(line.first, warnIfMissed: false);
      await settle(tester, rounds: 4);
      await shot(
        tester,
        'Warnung › Warnungen-Blatt',
        note: 'Antippen der Warnzeile: alle Warnungen mit Abhilfe und Link zum Handel.',
      );
      await closeSheet(tester);
    }

    final hunger = base.copy();
    hunger.realm(me).population = hunger.realm(me).population * 6;
    await fresh(tester, hunger);
    await shot(
      tester,
      'Warnung › Hunger',
      note: 'Zu wenige Felder für die Bevölkerung: Warnzeile unter dem HUD.',
    );

    final debt = base.copy();
    debt.realm(me).treasury = -420;
    await fresh(tester, debt);
    await shot(
      tester,
      'Warnung › Schulden',
      note: 'Negative Schatzkammer: Schatz im HUD rot, Warnzeile mit dem Fehlbetrag.',
    );
  });
}
