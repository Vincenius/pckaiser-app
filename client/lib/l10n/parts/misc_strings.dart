/// String-table part for the "misc" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `dec.` (decision
/// dialogs, `widgets/decisions.dart`); `{name}`-style placeholders are
/// filled by `tr(key, params)`.
const Map<String, String> miscDe = {
  'dec.roundReport': 'Rundenbericht',
  // "Albrecht von Brandenburg (34)" — proposer line in the marriage offer.
  'dec.proposerLine': '{name} von {realm} ({age})',
  'dec.marriageProposalTitle': 'Heiratsantrag',
  'dec.marriageProposalBody':
      '{proposer} hält um die Hand von {target} an. Einverstanden?',
  'dec.heirChoiceTitle': '{name} ist gestorben\u00A0! Wähle den Erben:',
  'dec.personWithAge': '{name} ({age})',
  'dec.warDeclaredTitle': 'Krieg erklärt\u00A0!',
  'dec.warDeclarationTitle': 'Kriegserklärung\u00A0!',
  'dec.warPlanYouDeclared': 'Du hast {realm} den Krieg erklärt.',
  'dec.warPlanEnemyDeclared': '{realm} hat dir den Krieg erklärt\u00A0!',
  'dec.warPlanMobilize':
      '\n\nBis zum Kriegsbeginn kannst du außerdem Truppen ausheben.',
  'dec.warPlanLater': 'Erst mobilmachen',
  'dec.warPlanBody':
      '{declaration} Willst du deine Truppen selbst befehligen?\n\nBei '
      '„Nein" führt der Computer sie nach ihrer Haltung. Die Haltung jeder '
      'Truppe kannst du bis zum Kriegsbeginn auf der Karte ändern (halten '
      'oder angreifen).\n\nDer Krieg beginnt, sobald beide Seiten gewählt '
      'haben.',
  'dec.warPlanOnline':
      ' Will jemand selbst befehligen, beginnt er zum gewählten Zeitpunkt '
      'oder nach Ablauf der Vorbereitungsfrist.',
  'dec.warDefenseBody':
      '{realm} hat dir den Krieg erklärt\u00A0! Willst du deine Truppen '
      'selbst befehligen?\n\nBei „Nein" übernimmt der Computer '
      'diesen Krieg: deine Truppen folgen ihrer eingestellten '
      'Haltung (halten / greifen an), und du spielst erst nach '
      'Kriegsende wieder selbst.',
  'dec.childBornBoy': 'Ein Junge ist geboren\u00A0! Wie soll er heißen?',
  'dec.childBornGirl': 'Ein Mädchen ist geboren\u00A0! Wie soll sie heißen?',
  'dec.electionVoteTitle': 'Kaiserwahl — deine Stimme',
  'dec.electionCandidate': '{name} (Bestechung: {amount} T)',
  'dec.coercionTitle': 'Zwang',
  'dec.coerceConvertOrDie':
      'Willst du {name} vor die Wahl stellen: Bekehrung oder Tod?',
  'dec.coerceForcedMarriage': 'Willst du {name} zur Heirat zwingen?',
  'dec.coerceAbdication': 'Willst du {name} als Kaiser abdanken lassen?',
  'dec.coerceStripSeat': 'Willst du {name} den Kurfürstensitz aberkennen?',
  'dec.coerceOther': 'Willst du {name} zwingen ({option})?',
  'dec.convertOrDieTitle': 'Bekehrung oder Tod',
  'dec.convertOrDieBody':
      'Du musst dich bekehren oder sterben. Bekehrst du dich?',
  'dec.relocateSeatTitle': 'Dein Königssitz ist verloren. Wähle einen neuen',
  'dec.relocateSeatMapHint':
      'Königssitz verloren: Tippe auf der Karte eine Stadt, Burg oder einen '
      'Palast. Den vorläufigen Sitz darfst du behalten',
  'dec.troopTransferTitle': 'Truppen erhalten',
  'dec.troopTransferBody':
      '{source} hat dir {men} Soldaten ({name}) geschickt. Wähle einen Standort.',
  'dec.troopTransferMapHint':
      'Tippe auf der Karte ein eigenes Feld als Standort der Truppe',
  'dec.today': 'Heute',
  'dec.tomorrow': 'Morgen',
  'dec.weekdayMon': 'Mo',
  'dec.weekdayTue': 'Di',
  'dec.weekdayWed': 'Mi',
  'dec.weekdayThu': 'Do',
  'dec.weekdayFri': 'Fr',
  'dec.weekdaySat': 'Sa',
  'dec.weekdaySun': 'So',
  // "Heute 18:00 Uhr" — {time} is the pre-formatted HH:MM.
  'dec.warStartTime': '{day} {time} Uhr',
  'dec.warStartTitle': 'Wann soll der Krieg beginnen?',
  'dec.warStartHint':
      'Wähle die Zeitpunkte, die dir passen. Passt einer auch deinem Gegner, '
      'beginnt der Krieg zum frühesten gemeinsamen Zeitpunkt, sonst nach '
      'Ablauf der Vorbereitungsfrist. Ohne Auswahl gilt die Frist.',
  'dec.warStartNow': 'Sofort (diese Stunde)',
  // Was der Gegner angeboten hat (2026-08-09): ohne diesen Hinweis mussten
  // zwei Spieler blind raten, welche Stunde sie noch hinzunehmen sollen.
  'dec.warStartEnemyPending': 'Dein Gegner hat noch nicht gewählt.',
  'dec.warStartEnemyTimes': 'Die mit ✓ markierten Zeiten passen deinem Gegner.',
  'dec.warStartEnemyNoTimes':
      'Dein Gegner hat keine Zeit vorgeschlagen. Es gilt die '
      'Vorbereitungsfrist.',
  'dec.warStartEnemyDelegated':
      'Dein Gegner lässt den Computer führen. Deine früheste Zeit wird der '
      'Kriegsbeginn. Ohne Auswahl gilt die Vorbereitungsfrist.',
  'dec.warStartEnemyFits': 'Diese Zeit passt deinem Gegner',
  // An agreed start that already lies in the past — the server starts the
  // duel on its next sweep (within a minute), so it is not "20:00 Uhr"
  // but "any moment now".
  'dec.warStartImminent': 'jeden Moment',
  'dec.warStartNoProposal': 'Ohne Terminvorschlag',
  'dec.warStartConfirmed': 'Kriegstermin steht: {time}.',
  // Angehängt an die Terminbestätigung (2026-08-24, Nutzerwunsch): wer
  // die erste Kriegsrunde eröffnet, steht schon vor dem Beginn fest.
  'dec.warStartYouFirst': ' Du ziehst zuerst.',
  'dec.warStartEnemyFirst': ' {realm} zieht zuerst.',
  'dec.warStartSaved':
      'Deine Auswahl ist gespeichert. Sobald dein Gegner gewählt hat, siehst '
      'du den Termin. Gibt es keinen gemeinsamen, beginnt der Krieg nach '
      'Ablauf der Vorbereitungsfrist.',
  'dec.confirm': 'Bestätigen',
  'dec.cancel': 'Abbrechen',
  'dec.ok': 'OK',
  'dec.yes': 'Ja',
  'dec.no': 'Nein',
  'dec.bribeTitle': 'Bestechung der Kurfürsten',
  'dec.bribeBroke':
      'Deine Schatzkammer ist leer. Du kannst diesmal niemanden bestechen. '
      'Bestätige ohne Geschenk.',
  'dec.bribeBudget': 'Ausgegeben: {spent} T   ·   Verbleibend: {remaining} T',
  'dec.bribeNone': 'Ohne Bestechung',
  'dec.bribeNoTargets':
      'Es gibt keinen Kurfürsten, den du bestechen kannst: die beiden '
      'Kandidaten wählen sich selbst.',
};

const Map<String, String> miscEn = {
  'dec.roundReport': 'Round report',
  'dec.proposerLine': '{name} of {realm} ({age})',
  'dec.marriageProposalTitle': 'Marriage proposal',
  'dec.marriageProposalBody':
      '{proposer} asks for the hand of {target}. Do you accept?',
  'dec.heirChoiceTitle': '{name} has died! Choose the heir:',
  'dec.personWithAge': '{name} ({age})',
  'dec.warDeclaredTitle': 'War declared!',
  'dec.warDeclarationTitle': 'Declaration of war!',
  'dec.warPlanYouDeclared': 'You have declared war on {realm}.',
  'dec.warPlanEnemyDeclared': '{realm} has declared war on you!',
  'dec.warPlanMobilize':
      '\n\nUntil the war begins you can also raise troops.',
  'dec.warPlanLater': 'Mobilize first',
  'dec.warPlanBody':
      '{declaration} Do you want to command your troops yourself?\n\nIf you '
      'choose "No", the computer leads them by their stance. You can change '
      "each troop's stance on the map until the war begins (hold or "
      'attack).\n\nThe war begins as soon as both sides have chosen.',
  'dec.warPlanOnline':
      ' If someone commands in person, it begins at the chosen time or when '
      'the preparation deadline expires.',
  'dec.warDefenseBody':
      '{realm} has declared war on you! Do you want to command your '
      'troops yourself?\n\nIf you choose "No", the computer takes over '
      'this war: your troops follow their set stance (hold / attack), '
      'and you will not play in person again until the war ends.',
  'dec.childBornBoy': 'A boy is born! What shall he be called?',
  'dec.childBornGirl': 'A girl is born! What shall she be called?',
  'dec.electionVoteTitle': 'Kaiser election — your vote',
  'dec.electionCandidate': '{name} (bribe: {amount} T)',
  'dec.coercionTitle': 'Coercion',
  'dec.coerceConvertOrDie':
      'Do you want to give {name} the choice: conversion or death?',
  'dec.coerceForcedMarriage': 'Do you want to force {name} into marriage?',
  'dec.coerceAbdication': 'Do you want to make {name} abdicate as Kaiser?',
  'dec.coerceStripSeat': 'Do you want to strip {name} of the Elector seat?',
  'dec.coerceOther': 'Do you want to coerce {name} ({option})?',
  'dec.convertOrDieTitle': 'Conversion or death',
  'dec.convertOrDieBody': 'You must convert or die. Do you convert?',
  'dec.relocateSeatTitle': 'Your royal seat is lost. Choose a new one',
  'dec.relocateSeatMapHint':
      'Royal seat lost: tap a town, castle or palace on the map. You may keep '
      'the provisional seat',
  'dec.troopTransferTitle': 'Troops received',
  'dec.troopTransferBody':
      '{source} sent you {men} soldiers ({name}). Choose a position.',
  'dec.troopTransferMapHint':
      'Tap one of your own tiles on the map to station the troop',
  'dec.today': 'Today',
  'dec.tomorrow': 'Tomorrow',
  'dec.weekdayMon': 'Mon',
  'dec.weekdayTue': 'Tue',
  'dec.weekdayWed': 'Wed',
  'dec.weekdayThu': 'Thu',
  'dec.weekdayFri': 'Fri',
  'dec.weekdaySat': 'Sat',
  'dec.weekdaySun': 'Sun',
  'dec.warStartTime': '{day} {time}',
  'dec.warStartTitle': 'When should the war begin?',
  'dec.warStartHint':
      'Pick the times that suit you. If one also suits your opponent, the '
      'war begins at the earliest shared time, otherwise when the '
      'preparation deadline expires. With no selection, the deadline applies.',
  'dec.warStartNow': 'Immediately (this hour)',
  'dec.warStartEnemyPending': 'Your opponent has not chosen yet.',
  'dec.warStartEnemyTimes': 'The times marked ✓ suit your opponent.',
  'dec.warStartEnemyNoTimes':
      'Your opponent proposed no time. The preparation deadline applies.',
  'dec.warStartEnemyDelegated':
      'Your opponent lets the computer command. Your earliest time becomes '
      'the start of the war. With no selection, the deadline applies.',
  'dec.warStartEnemyFits': 'This time suits your opponent',
  'dec.warStartImminent': 'any moment now',
  'dec.warStartNoProposal': 'No time proposal',
  'dec.warStartConfirmed': 'War start fixed: {time}.',
  'dec.warStartYouFirst': ' You move first.',
  'dec.warStartEnemyFirst': ' {realm} moves first.',
  'dec.warStartSaved':
      'Your choice is saved. Once your opponent has chosen you will see the '
      'appointment. If there is no shared one, the war begins when the '
      'preparation deadline expires.',
  'dec.confirm': 'Confirm',
  'dec.cancel': 'Cancel',
  'dec.ok': 'OK',
  'dec.yes': 'Yes',
  'dec.no': 'No',
  'dec.bribeTitle': 'Bribing the Electors',
  'dec.bribeBroke':
      'Your treasury is empty. You cannot bribe anyone this time. Confirm '
      'without a gift.',
  'dec.bribeBudget': 'Spent: {spent} T   ·   Remaining: {remaining} T',
  'dec.bribeNone': 'Without a bribe',
  'dec.bribeNoTargets':
      'There is no elector you can bribe: both candidates vote for '
      'themselves.',
};
