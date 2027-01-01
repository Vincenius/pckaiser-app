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
  // --- v1.0.2 ---
  'whatsnew.1_0_2.0':
      'Kurfürsten können den Kaiser absetzen, und die Finalisten einer '
      'Wahl stehen ein Jahr vorher fest',
  'whatsnew.1_0_2.1':
      'Der Kaiser kann Günstlinge am Tribut beteiligen. Der Tribut steigt '
      'von 10 auf 15 %',
  'whatsnew.1_0_2.2':
      'Der Kaiser kann den Landfrieden ausrufen und ächten, wer ihn bricht',
  'whatsnew.1_0_2.3':
      'Du siehst vorher, was eine Kriegserklärung kostet und wie '
      'Verstärkungen eine Truppe verändern',
  'whatsnew.1_0_2.4':
      'Behoben: Nach dem Sieg über das letzte Reich endet das Spiel',
  // --- v1.0.1 ---
  'whatsnew.1_0_1.0':
      'Endet ein Krieg im Winter, zählt für den Sieger nur noch sein '
      'Vorsprung an Punkten',
  'whatsnew.1_0_1.1':
      'Truppengeschenke kannst du annehmen oder ablehnen, und keine Männer '
      'gehen mehr verloren',
  'whatsnew.1_0_1.2':
      'Vor einem Krieg zwischen zwei Menschen brauchen neue Rekruten keine '
      'Quartiere mehr',
  'whatsnew.1_0_1.3':
      'Neu im Chat: Halte eine Nachricht gedrückt, um mit einem Emoji zu '
      'reagieren',
  // --- v1.0.0 --- Headlines only; the full list is in the wiki
  // (versions.mdx).
  'whatsnew.1_0_0.0':
      'Neues Aussehen und einfachere Bedienung: alle Menüs in einer Leiste '
      'unten, Warnungen vor Hunger, Schulden und Aufstand',
  'whatsnew.1_0_0.1': 'Neu: Regelwerk „Klassisch“ mit den Regeln des Originals',
  'whatsnew.1_0_0.2': 'Neu: ein Wiki mit allen Regeln',
  'whatsnew.1_0_0.3':
      'Nahrung zählt mehr, Kavallerie ist schneller, und wer seine Runde mit '
      'Beliebtheit unter 20 beendet, verliert sein Reich',
  'whatsnew.1_0_0.4':
      'Online: Krieg live auf der Karte, private Nachrichten und feste '
      'Zeit pro Zug',
  'whatsnew.1_0_0.5':
      'Neu: Erfolge und Statistik über alle Partien (Startbildschirm)',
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
  // --- v1.0.2 ---
  'whatsnew.1_0_2.0':
      'Electors can depose the Kaiser, and you learn the finalists of an '
      'election a year ahead',
  'whatsnew.1_0_2.1':
      'The Kaiser can give favorites a share of the tribute. Tribute rises '
      'from 10 to 15%',
  'whatsnew.1_0_2.2':
      'The Kaiser can proclaim an Imperial Peace and outlaw whoever breaks it',
  'whatsnew.1_0_2.3':
      'You see what declaring war costs and how reinforcements change a unit '
      'before you decide',
  'whatsnew.1_0_2.4':
      'Fixed: the game ends once you defeat the last realm',
  // --- v1.0.1 ---
  'whatsnew.1_0_1.0':
      'When winter ends a war, only the winner\'s lead in points counts',
  'whatsnew.1_0_1.1':
      'You can accept or decline a gift of troops, and no men get lost '
      'anymore',
  'whatsnew.1_0_1.2':
      'Before a war between two people, new recruits need no quarters',
  'whatsnew.1_0_1.3':
      'New in chat: press and hold a message to react with an emoji',
  // --- v1.0.0 --- Headlines only; the full list is in the wiki
  // (versions.mdx).
  'whatsnew.1_0_0.0':
      'New look and simpler controls: every menu in one bar at the bottom, '
      'warnings about famine, debt and uprisings',
  'whatsnew.1_0_0.1': 'New: "Classic" rules from the original game',
  'whatsnew.1_0_0.2': 'New: a wiki with every rule',
  'whatsnew.1_0_0.3':
      'Food matters more, cavalry is faster, and ending your turn with '
      'popularity below 20 costs you your realm',
  'whatsnew.1_0_0.4':
      'Online: wars live on the map, private messages and a fixed time per turn',
  'whatsnew.1_0_0.5':
      'New: achievements and statistics across all games (home screen)',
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
