/// String-table part for the "What's new" release-notes modal — merged into
/// the app-wide table in `l10n/strings.dart`. The modal shows once per app
/// version (see `release_notes.dart` / `widgets/whats_new_dialog.dart`).
///
/// Keys are `whatsnew.<version>.<index>` so every release appends its own
/// bullets without touching older entries; the version string has its dots
/// replaced by `_` (`0.2.6` → `0_2_6`) to stay a plain map key.
const Map<String, String> whatsnewDe = {
  'whatsnew.title': 'Was ist neu?',
  'whatsnew.close': 'Schließen',
  // --- v1.0.0 --- Work in progress: extend until the release.
  'whatsnew.1_0_0.0':
      'Neu: Regelwerk „Klassisch“ mit den Regeln des Originals (lokale Spiele)',
  'whatsnew.1_0_0.1': 'Neu: Wiki mit allen Regeln und Rechnern',
  'whatsnew.1_0_0.2': 'Bugfix: Der Computer baut jetzt Burgen und Paläste',
  'whatsnew.1_0_0.4':
      'Kriege zwischen Spielern: Vor der ersten Runde dürfen beide Truppen '
      'ausheben. Wer dieses Jahr noch nicht dran war, bekommt vorher sein '
      'Einkommen',
  'whatsnew.1_0_0.3':
      'Kavallerie: +2 Züge im Krieg, stärker auf offenem Feld, schwächer beim '
      'Verteidigen von Burgen und Palästen',
  'whatsnew.1_0_0.5':
      'Nahrung zählt mehr: kleinere Ernten, Hungernde zahlen keine Steuern, '
      'langer Hunger kostet Beliebtheit',
  'whatsnew.1_0_0.6':
      'Wer seinen Zug mit Beliebtheit unter 20 beendet, verliert sein Reich. '
      'Bauernaufstände gibt es nicht mehr',
  'whatsnew.1_0_0.7':
      'Online siehst du Beginn, Stand und Ende der Kriege anderer Spieler',
  'whatsnew.1_0_0.8':
      'Wer angegriffen wurde, darf nach dem Krieg sofort zurückschlagen',
  'whatsnew.1_0_0.9':
      'Verlierst du deinen Königssitz, bekommst du sofort einen vorläufigen '
      'und darfst ihn gratis verlegen',
  'whatsnew.1_0_0.10': 'Online: mehr Übersicht, während andere am Zug sind',
  'whatsnew.1_0_0.11':
      'Bürgerliche Ehepartner erben nicht mehr. Dafür kommen mehr Kinder',
  'whatsnew.1_0_0.12':
      'Online-Krieg: Du siehst die Züge des Gegners live auf der Karte',
  'whatsnew.1_0_0.13': 'Neu: private Nachrichten an Mitspieler (online)',
  'whatsnew.1_0_0.14':
      'Aufgeräumte Bedienung: eine Leiste unten, Warnungen mit Gegenmittel, '
      'Angriff per Vorschau, Entscheidungen direkt im Jahresbericht',
  // --- v0.3.0 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_3_0.0':
      'Neu: die PCKaiser-Weltmeisterschaft, eine Partie im Jahr für bis zu '
      '16 Spieler. Anmeldung jetzt offen, Start am 1. November!',
  'whatsnew.0_3_0.1':
      'Neu: die Ruhmeshalle mit den Ranglisten aller Weltmeisterschaften '
      '(Pokal oben links)',
  // --- v0.2.9 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_9.0':
      'Bugfix: Lässt der Gegner den Computer führen, beginnt der Krieg nicht mehr sofort',
  'whatsnew.0_2_9.1': 'Neu: „Krieg jetzt beginnen“',
  // --- v0.2.8 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_8.0': 'Angriffsbefehl mit eigenem Marschziel auf der Karte',
  'whatsnew.0_2_8.1': 'Warnung, wenn noch Bauzüge offen sind',
  'whatsnew.0_2_8.2': 'Der Computer lässt kein Land mehr unbebaut liegen',
  'whatsnew.0_2_8.3': 'Stammbaum: die eigene Dynastie als zoombarer Baum',
  // --- v0.2.7 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_7.0':
      'Truppen laufen auch zu weit entfernten Feldern und finden die beste '
      'Route selbst',
  'whatsnew.0_2_7.1': 'Computer-Truppen nutzen Häfen und die kürzesten Wege',
  'whatsnew.0_2_7.2': 'Beliebtheit bestimmt Züge und Kampfmoral',
  'whatsnew.0_2_7.3':
      'Mehr Zeit für den Kriegsstart, abschaltbare Benachrichtigungen',
  'whatsnew.0_2_7.4': 'Kontrolle nach verpasstem Kriegsstart zurückholen',
  // --- v0.2.6 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_6.0': 'Steuern sind einstellbar (Geld gegen Beliebtheit)',
  'whatsnew.0_2_6.1': 'Truppen können an andere Reiche verschenkt werden',
  'whatsnew.0_2_6.2': 'Einzelne Felder lassen sich übertragen',
  'whatsnew.0_2_6.3': 'Kriegstermin bis zum Beginn änderbar',
  'whatsnew.0_2_6.4': 'Geschlecht der Nachkommen wird angezeigt',
};

const Map<String, String> whatsnewEn = {
  'whatsnew.title': "What's new?",
  'whatsnew.close': 'Close',
  // --- v1.0.0 --- Work in progress: extend until the release.
  'whatsnew.1_0_0.0':
      'New: "Classic" rules from the original game (local games)',
  'whatsnew.1_0_0.1': 'New: wiki with all rules and calculators',
  'whatsnew.1_0_0.2': 'Bugfix: the computer now builds castles and palaces',
  'whatsnew.1_0_0.4':
      'Wars between players: both may raise troops before the first round. '
      'A defender who has not moved this year gets their income first',
  'whatsnew.1_0_0.3':
      'Cavalry: +2 moves in war, stronger in the open, weaker at defending '
      'castles and palaces',
  'whatsnew.1_0_0.5':
      'Food matters more: smaller harvests, the hungry pay no taxes, long '
      'hunger costs popularity',
  'whatsnew.1_0_0.6':
      'End your turn with popularity below 20 and you lose your realm. '
      'Peasant revolts are gone',
  'whatsnew.1_0_0.7':
      'Online you can follow the wars of other players from start to end',
  'whatsnew.1_0_0.8':
      'If you were attacked, you may strike back right after the war',
  'whatsnew.1_0_0.9':
      'If you lose your royal seat, you get a provisional one at once and may '
      'move it for free',
  'whatsnew.1_0_0.10':
      'Online: a clearer overview while others take their turns',
  'whatsnew.1_0_0.11':
      'Commoner spouses no longer inherit. In return, more children are born',
  'whatsnew.1_0_0.12':
      'Online war: watch the opponent\'s moves live on the map',
  'whatsnew.1_0_0.13': 'New: private messages to other players (online)',
  'whatsnew.1_0_0.14':
      'Tidier controls: one bar at the bottom, warnings with remedies, '
      'attack previews, decisions right in the yearly report',
  // --- v0.3.0 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_3_0.0':
      'New: the PCKaiser World Championship, one game a year for up to 16 '
      'players. Sign-up is open, it starts on 1 November!',
  'whatsnew.0_3_0.1':
      'New: the hall of fame with the rankings of every championship '
      '(trophy, top left)',
  // --- v0.2.9 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_9.0':
      'A war no longer starts at once when the opponent lets the computer command',
  'whatsnew.0_2_9.1': 'New: "Start the war now"',
  // --- v0.2.8 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_8.0': 'Attack orders can name their own march target',
  'whatsnew.0_2_8.1': 'A warning when build moves are still unspent',
  'whatsnew.0_2_8.2': 'The computer no longer leaves its land uncultivated',
  'whatsnew.0_2_8.3': 'Family tree: your dynasty as a zoomable tree',
  // --- v0.2.7 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_7.0':
      'March to distant tiles: troops take the best route on their own',
  'whatsnew.0_2_7.1': 'Computer troops use harbors and the shortest paths',
  'whatsnew.0_2_7.2': 'Popularity now drives movement points and combat morale',
  'whatsnew.0_2_7.3': 'More time for war starts, switchable notifications',
  'whatsnew.0_2_7.4': 'Take your side back after a missed war start',
  // --- v0.2.6 --- Headlines only: the modal is a glance, not a changelog.
  'whatsnew.0_2_6.0': 'Set your own tax rate',
  'whatsnew.0_2_6.1': 'Gift troops, hand over tiles',
  'whatsnew.0_2_6.2': 'War start time stays changeable',
  'whatsnew.0_2_6.3': 'Reworked victory conditions, many fixes',
  'whatsnew.0_2_6.4': 'Gender of offspring is displayed',
};
