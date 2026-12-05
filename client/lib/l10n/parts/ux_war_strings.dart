/// String-table part for the war panel, land claim and war start (redesign 2026-12-04) — merged into the app-wide table in
/// `l10n/strings.dart`. `{name}`-style placeholders are filled by
/// `tr(key, params)`.
const Map<String, String> uxWarDe = {
  // --- War bar: round clock, war goal chip and its sheet ---
  'uxw.clockMin': '{time} min',
  'uxw.clockHours': '{time} h',
  'uxw.goalModern': 'Ziel: Königssitz einnehmen',
  'uxw.goalClassic': 'Ziel: gegnerischen Königssitz erreichen',
  'uxw.goalHeld': '{held}/1 Runden gehalten',
  'uxw.goalTooltip': 'Ziel und Regeln',
  'uxw.goalSheetTitle': 'Kriegsziel und Regeln',
  'uxw.rulesTitle': 'Regeln',
  'uxw.ruleOrders':
      'Wähle eine Truppe, dann ein Ziel auf der Karte. Steht dort ein '
      'feindliches Heer, zeigt der erste Tipp eine Vorschau, der zweite '
      'greift an.',
  'uxw.legendTitle': 'Zeichen',
  'uxw.legendStrength': 'Kampfstärke',
  'uxw.legendClass': '{letter} = {class}',

  // --- War panel: hint chips ---
  'uxw.hintsTitle': 'Hinweise',
  'uxw.hintsCount': '{n} {n|Hinweis|Hinweise}',
  'uxw.hintCapitalHeld': 'Du hältst den Königssitz',
  'uxw.hintCapitalLost': 'Dein Königssitz ist besetzt',
  'uxw.hintEnemyWantsPeace': 'Gegner wünscht Frieden',
  'uxw.hintEnemyWishedPeace': '{realm} wünschte Frieden',
  'uxw.hintPeaceRound': 'Dein Friedenswunsch gilt nur diese Runde',
  'uxw.hintPeaceStanding': 'Dein Friedenswunsch gilt bis Kriegsende',
  'uxw.hintTroopless': 'Keine Truppen mehr',

  // --- War panel: troop card and attack preview ---
  'uxw.troopMen': '{men} Mann',
  'uxw.troopStrength': 'Kampfstärke {n}',
  'uxw.troopMoves': '{n} {n|Zug|Züge}',
  'uxw.attackOn': 'Angriff auf {classes}, {place}',
  'uxw.attackStrengthUnknown': 'Stärke des Gegners ohne Spionage unbekannt.',
  'uxw.attackTapAgain': 'Feld erneut tippen greift an.',
  'uxw.attackCancel': 'Vorschau schließen',
  'uxw.peaceOffered': 'Angeboten',

  // --- Land claim after a victory ---
  'uxw.settleTitle': 'Siegerfrieden mit {realm}',
  'uxw.settleHint': 'Tippe Felder an der Grenze an, die du nehmen willst.',
  'uxw.claimLabel': 'Anspruch {claim} T',
  'uxw.claimProgress': '{value} T von {claim} T',
  'uxw.claimTiles': '{n} {n|Feld|Felder} gewählt',
  'uxw.claimRest':
      'Den Rest von {rest} T zahlt {realm} in Talern, soweit vorhanden.',
  'uxw.claimSpent': 'Die Felder schöpfen den Anspruch ganz aus.',
  'uxw.annexN': '{n} {n|Feld|Felder} annektieren',
  'uxw.takeAllTaler': 'Alles in Talern nehmen',
  'uxw.autoSelect': 'Automatisch wählen',
  'uxw.annexNotLoser': 'Nur Land von {realm} gehört zur Beute',
  'uxw.annexNotBordering': 'Grenzt nicht an dein Land',
  'uxw.annexTooExpensive':
      'Anspruch reicht nicht: Das Feld kostet {cost} T, frei sind {free} T',

  // --- War start picker (M10) ---
  'uxw.startIntro': 'Wähle Zeiten, die dir passen.',
  'uxw.startIntroDefender': '{realm} greift an. Wähle Zeiten, die dir passen.',
  'uxw.startEarliestCommon': 'Frühester gemeinsamer Termin',
  'uxw.startEarliestOwn': 'Dein frühester Termin',
  'uxw.startBegin': 'Kriegsbeginn',
  'uxw.startNone': 'Noch keiner',
  'uxw.startOwnNeedsMatch': 'Gilt, wenn dein Gegner diese Zeit auch wählt.',
  'uxw.startFallbackAt': 'Ohne gemeinsame Zeit: {time} (Ende der Vorbereitung)',
  'uxw.startFallback':
      'Ohne gemeinsame Zeit beginnt der Krieg am Ende der Vorbereitung.',
  'uxw.startTakeProposals': 'Vorschläge übernehmen ({n})',
  'uxw.startClear': 'Auswahl leeren',
  'uxw.startNow': 'Jetzt',
  'uxw.startNightShow': 'Nachtstunden 00–06 Uhr einblenden',
  'uxw.startNightHide': 'Nachtstunden ausblenden',
  'uxw.legendOpponent': 'Vorschlag Gegner',
  'uxw.legendOwn': 'deine Wahl',
  'uxw.legendBoth': 'passt beiden',
  'uxw.semProposed': 'vom Gegner vorgeschlagen',
  'uxw.semSelected': 'ausgewählt',
  'uxw.semNotSelected': 'nicht ausgewählt',
  'uxw.reminder': 'Erinnerung 15 min vor Beginn',
  'uxw.reminderOffHint': 'Ohne Erinnerung führt bei Verspätung der Computer.',
  'uxw.startConfirmN': '{n} {n|Zeit|Zeiten} bestätigen',
  'uxw.startNoProposal': 'Ohne Vorschlag',
  'uxw.declareWithTimes': 'Krieg erklären · {n} {n|Zeit|Zeiten}',

  // --- "Wer führt dein Heer?" ---
  'uxw.commandTitle': 'Wer führt dein Heer?',
  'uxw.commandMe': 'Ich führe',
  'uxw.commandMeBody': 'Du befiehlst jede Kriegsrunde selbst.',
  'uxw.commandAi': 'Computer führt',
  'uxw.commandAiBodyPlan':
      'Dein Heer kämpft nach den Haltungen, die du deinen Truppen gibst.',
  'uxw.commandAiBodyDefense': 'Der Computer führt den ganzen Krieg für dich.',
  'uxw.commandLaterBody':
      'Du hebst bis zum Kriegsbeginn Truppen aus und entscheidest danach.',
};

const Map<String, String> uxWarEn = {
  // --- War bar: round clock, war goal chip and its sheet ---
  'uxw.clockMin': '{time} min',
  'uxw.clockHours': '{time} h',
  'uxw.goalModern': 'Goal: take the royal seat',
  'uxw.goalClassic': 'Goal: reach the enemy royal seat',
  'uxw.goalHeld': '{held}/1 rounds held',
  'uxw.goalTooltip': 'Goal and rules',
  'uxw.goalSheetTitle': 'War goal and rules',
  'uxw.rulesTitle': 'Rules',
  'uxw.ruleOrders':
      'Select a troop, then a target on the map. On an enemy army the first '
      'tap shows a preview, the second one attacks.',
  'uxw.legendTitle': 'Symbols',
  'uxw.legendStrength': 'Combat strength',
  'uxw.legendClass': '{letter} = {class}',

  // --- War panel: hint chips ---
  'uxw.hintsTitle': 'Notes',
  'uxw.hintsCount': '{n} {n|note|notes}',
  'uxw.hintCapitalHeld': 'You hold the royal seat',
  'uxw.hintCapitalLost': 'Your royal seat is occupied',
  'uxw.hintEnemyWantsPeace': 'Enemy wants peace',
  'uxw.hintEnemyWishedPeace': '{realm} wished for peace',
  'uxw.hintPeaceRound': 'Your peace wish holds for this round only',
  'uxw.hintPeaceStanding': 'Your peace wish stands until the war ends',
  'uxw.hintTroopless': 'No troops left',

  // --- War panel: troop card and attack preview ---
  'uxw.troopMen': '{men} men',
  'uxw.troopStrength': 'Combat strength {n}',
  'uxw.troopMoves': '{n} {n|move|moves}',
  'uxw.attackOn': 'Attack on {classes}, {place}',
  'uxw.attackStrengthUnknown': 'Enemy strength unknown without espionage.',
  'uxw.attackTapAgain': 'Tap the tile again to attack.',
  'uxw.attackCancel': 'Close preview',
  'uxw.peaceOffered': 'Offered',

  // --- Land claim after a victory ---
  'uxw.settleTitle': 'Victor\'s peace with {realm}',
  'uxw.settleHint': 'Tap the border tiles you want to take.',
  'uxw.claimLabel': 'Claim {claim} T',
  'uxw.claimProgress': '{value} T of {claim} T',
  'uxw.claimTiles': '{n} {n|tile|tiles} selected',
  'uxw.claimRest':
      '{realm} pays the remaining {rest} T in Taler, as far as it can.',
  'uxw.claimSpent': 'The tiles use up the whole claim.',
  'uxw.annexN': 'Annex {n} {n|tile|tiles}',
  'uxw.takeAllTaler': 'Take everything in Taler',
  'uxw.autoSelect': 'Select automatically',
  'uxw.annexNotLoser': 'Only land of {realm} is part of the spoils',
  'uxw.annexNotBordering': 'Does not border your land',
  'uxw.annexTooExpensive':
      'Claim too small: the tile costs {cost} T, {free} T are left',

  // --- War start picker (M10) ---
  'uxw.startIntro': 'Pick the times that suit you.',
  'uxw.startIntroDefender': '{realm} attacks. Pick the times that suit you.',
  'uxw.startEarliestCommon': 'Earliest common time',
  'uxw.startEarliestOwn': 'Your earliest time',
  'uxw.startBegin': 'War begins',
  'uxw.startNone': 'None yet',
  'uxw.startOwnNeedsMatch': 'Applies if your opponent picks this time too.',
  'uxw.startFallbackAt': 'Without a common time: {time} (end of preparation)',
  'uxw.startFallback':
      'Without a common time the war begins at the end of the preparation.',
  'uxw.startTakeProposals': 'Take proposals ({n})',
  'uxw.startClear': 'Clear selection',
  'uxw.startNow': 'Now',
  'uxw.startNightShow': 'Show night hours 00–06',
  'uxw.startNightHide': 'Hide night hours',
  'uxw.legendOpponent': 'Opponent\'s proposal',
  'uxw.legendOwn': 'your choice',
  'uxw.legendBoth': 'suits both',
  'uxw.semProposed': 'proposed by the opponent',
  'uxw.semSelected': 'selected',
  'uxw.semNotSelected': 'not selected',
  'uxw.reminder': 'Reminder 15 min before the start',
  'uxw.reminderOffHint':
      'Without a reminder the computer leads if you are late.',
  'uxw.startConfirmN': 'Confirm {n} {n|time|times}',
  'uxw.startNoProposal': 'No proposal',
  'uxw.declareWithTimes': 'Declare war · {n} {n|time|times}',

  // --- "Who leads your army?" ---
  'uxw.commandTitle': 'Who leads your army?',
  'uxw.commandMe': 'I lead',
  'uxw.commandMeBody': 'You give the orders in every war round.',
  'uxw.commandAi': 'Computer leads',
  'uxw.commandAiBodyPlan':
      'Your army fights by the stances you give your troops.',
  'uxw.commandAiBodyDefense': 'The computer fights the whole war for you.',
  'uxw.commandLaterBody':
      'You raise troops until the war begins and decide afterwards.',
};
