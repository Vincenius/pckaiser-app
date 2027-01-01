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
  'dec.warPlanYouDeclared': 'Du hast {realm} den Krieg erklärt.',
  'dec.warPlanEnemyDeclared': '{realm} hat dir den Krieg erklärt\u00A0!',
  'dec.warPlanLater': 'Erst mobilmachen',
  // The declaration above "Wer führt dein Heer?" (design 2026-12-04).
  'dec.warDefenseBody': '{realm} hat dir den Krieg erklärt\u00A0!',
  'dec.childBornBoy': 'Ein Junge ist geboren\u00A0! Wie soll er heißen?',
  'dec.childBornGirl': 'Ein Mädchen ist geboren\u00A0! Wie soll sie heißen?',
  'dec.twinFirstBoy':
      'Zwillinge\u00A0! Das erste ist ein Junge. Wie soll er heißen?',
  'dec.twinFirstGirl':
      'Zwillinge\u00A0! Das erste ist ein Mädchen. Wie soll sie heißen?',
  'dec.twinSecondBoy': 'Der zweite Zwilling ist ein Junge. Wie soll er heißen?',
  'dec.twinSecondGirl':
      'Der zweite Zwilling ist ein Mädchen. Wie soll sie heißen?',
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
  'dec.troopTransferTitle': 'Truppengeschenk',
  'dec.troopTransferBody':
      '{source} schickt dir {men} Soldaten ({name}). Quartiere '
      'brauchen sie nicht. Nimmst du an, wählst du einen Standort.',
  'dec.later': 'Später',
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
  // Was der Gegner angeboten hat (2026-08-09): ohne diesen Hinweis mussten
  // zwei Spieler blind raten, welche Stunde sie noch hinzunehmen sollen.
  'dec.warStartEnemyPending': 'Dein Gegner hat noch nicht gewählt.',
  'dec.warStartEnemyNoTimes':
      'Dein Gegner hat keine Zeit vorgeschlagen. Es gilt die '
      'Vorbereitungsfrist.',
  'dec.warStartEnemyDelegated':
      'Dein Gegner lässt den Computer führen. Deine früheste Zeit wird der '
      'Kriegsbeginn. Ohne Auswahl gilt die Vorbereitungsfrist.',
  // An agreed start that already lies in the past — the server starts the
  // duel on its next sweep (within a minute), so it is not "20:00 Uhr"
  // but "any moment now".
  'dec.warStartImminent': 'jeden Moment',
  'dec.warStartConfirmed': 'Kriegstermin steht: {time}.',
  // Angehängt an die Terminbestätigung (2026-08-24, Nutzerwunsch): wer
  // die erste Kriegsrunde eröffnet, steht schon vor dem Beginn fest.
  'dec.warStartYouFirst': ' Du ziehst zuerst.',
  'dec.warStartEnemyFirst': ' {realm} zieht zuerst.',
  'dec.warStartSaved':
      'Gespeichert. Den Termin siehst du, sobald dein Gegner gewählt hat.',
  'dec.confirm': 'Bestätigen',
  'dec.cancel': 'Abbrechen',
  'dec.ok': 'OK',
  'dec.yes': 'Ja',
  'dec.accept': 'Annehmen',
  'dec.decline': 'Ablehnen',
  'dec.no': 'Nein',
  'dec.bribeGiven': 'Schon gegeben: Wert {n} T',
  'dec.defendTitle': 'Du sollst abgesetzt werden',
  'dec.defendIntro':
      '{name} lässt die Kurfürsten abstimmen. Bestich sie, damit sie zu dir '
      'halten.',
  'dec.outlawTitle': 'Landfrieden gebrochen',
  'dec.outlawBody':
      '{name} ({breaker}) hat {target} angegriffen.\n\n'
      'Ächtest du {breaker}, darf es bis Ende Anno {until} jeder andere '
      'angreifen, ohne Beliebtheit zu verlieren. Du selbst zahlst den '
      'normalen Preis.',
  'dec.outlawYes': 'Ächten',
  'dec.outlawNo': 'Begnadigen',
  'dec.deposeVoteTitle': 'Kaiser absetzen?',
  'dec.deposeVoteBody':
      '{challenger} will Kaiser {kaiser} absetzen.\n\n'
      'Von {challenger} bekommen: {giftChallenger} T\n'
      'Von {kaiser} bekommen: {giftKaiser} T',
  'dec.favouriteTaler': 'In {years} Jahren als Günstling bekommen: {n} T',
  'dec.deposeVoteKeep': 'Zum Kaiser halten',
  'dec.deposeVoteDepose': 'Absetzen',
  'dec.bribeTitle': 'Bestechung der Kurfürsten',
  'dec.bribeRival': 'Gegenkandidat: {name} ({realm})',
  'dec.bribeRivalF': 'Gegenkandidatin: {name} ({realm})',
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
  'dec.warPlanYouDeclared': 'You have declared war on {realm}.',
  'dec.warPlanEnemyDeclared': '{realm} has declared war on you!',
  'dec.warPlanLater': 'Mobilize first',
  'dec.warDefenseBody': '{realm} has declared war on you!',
  'dec.childBornBoy': 'A boy is born! What shall he be called?',
  'dec.childBornGirl': 'A girl is born! What shall she be called?',
  'dec.twinFirstBoy': 'Twins! The first is a boy. What shall he be called?',
  'dec.twinFirstGirl': 'Twins! The first is a girl. What shall she be called?',
  'dec.twinSecondBoy': 'The second twin is a boy. What shall he be called?',
  'dec.twinSecondGirl': 'The second twin is a girl. What shall she be called?',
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
  'dec.troopTransferTitle': 'Troop gift',
  'dec.troopTransferBody':
      '{source} is sending you {men} soldiers ({name}). They need '
      'no quarters. If you accept, you choose a position.',
  'dec.later': 'Later',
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
  'dec.warStartEnemyPending': 'Your opponent has not chosen yet.',
  'dec.warStartEnemyNoTimes':
      'Your opponent proposed no time. The preparation deadline applies.',
  'dec.warStartEnemyDelegated':
      'Your opponent lets the computer command. Your earliest time becomes '
      'the start of the war. With no selection, the deadline applies.',
  'dec.warStartImminent': 'any moment now',
  'dec.warStartConfirmed': 'War start fixed: {time}.',
  'dec.warStartYouFirst': ' You move first.',
  'dec.warStartEnemyFirst': ' {realm} moves first.',
  'dec.warStartSaved':
      'Saved. You will see the start time once your opponent has chosen.',
  'dec.confirm': 'Confirm',
  'dec.cancel': 'Cancel',
  'dec.ok': 'OK',
  'dec.yes': 'Yes',
  'dec.accept': 'Accept',
  'dec.decline': 'Decline',
  'dec.no': 'No',
  'dec.bribeGiven': 'Already given: worth {n} T',
  'dec.defendTitle': 'They want to depose you',
  'dec.defendIntro':
      '{name} makes the Electors vote. Bribe them to stand by you.',
  'dec.outlawTitle': 'Imperial Peace broken',
  'dec.outlawBody':
      '{name} ({breaker}) has attacked {target}.\n\n'
      'If you outlaw {breaker}, everyone else can attack it until the end of '
      'Anno {until} without losing popularity. You pay the normal price '
      'yourself.',
  'dec.outlawYes': 'Outlaw',
  'dec.outlawNo': 'Pardon',
  'dec.deposeVoteTitle': 'Depose the Kaiser?',
  'dec.deposeVoteBody':
      '{challenger} wants to depose Kaiser {kaiser}.\n\n'
      'Received from {challenger}: {giftChallenger} T\n'
      'Received from {kaiser}: {giftKaiser} T',
  'dec.favouriteTaler': 'Received as a favorite in {years} years: {n} T',
  'dec.deposeVoteKeep': 'Stand by the Kaiser',
  'dec.deposeVoteDepose': 'Depose',
  'dec.bribeTitle': 'Bribing the Electors',
  'dec.bribeRival': 'Rival: {name} ({realm})',
  'dec.bribeRivalF': 'Rival: {name} ({realm})',
  'dec.bribeBroke':
      'Your treasury is empty. You cannot bribe anyone this time. Confirm '
      'without a gift.',
  'dec.bribeBudget': 'Spent: {spent} T   ·   Remaining: {remaining} T',
  'dec.bribeNone': 'Without a bribe',
  'dec.bribeNoTargets':
      'There is no elector you can bribe: both candidates vote for '
      'themselves.',
};
