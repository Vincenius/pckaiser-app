/// String-table part for the "online" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `online.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> onlineDe = {
  'online.watchWar': 'Krieg live ansehen',
  // Lobby (online_screen.dart)
  'online.setupTitle': 'Online einrichten',
  'online.choosePlayerName': 'Spielernamen wählen',
  'online.serverAddress': 'Server-Adresse',
  'online.yourName': 'Dein Name',
  'online.connect': 'Verbinden',
  'online.serverAndName': 'Server & Name',
  'online.playerNameTooltip': 'Spielername',
  'online.newMatch': 'Neue Partie',
  'online.joinByCode': 'Beitreten per Code',
  'online.pitchTitle': 'Online gegen andere spielen',
  'online.pitchBody':
      'Wähle deinen Spielernamen, erstelle eine Partie und teile den '
      'Raum-Code. Gespielt wird, wenn du am Zug bist.',
  'online.signedInAs': 'Angemeldet als {name}',
  'online.noMatchesYet':
      'Noch keine Online-Partien. Erstelle eine oder tritt per Raum-Code bei.',
  'online.waitingJoined': 'Wartet auf Spieler ({n} beigetreten)',
  'online.waitingSeats': 'Wartet auf Spieler ({n}/{max} Plätze)',
  'online.finished': 'Beendet',
  'online.warStartLabel': 'Kriegsbeginn',
  'online.deadlineLabel': 'Frist',
  'online.copyRoomCode': 'Raum-Code kopieren',
  'online.roomCodeCopied': 'Raum-Code kopiert',
  'online.deleteGame': 'Partie löschen',
  'online.leaveGame': 'Partie verlassen',
  'online.publicGames': 'Öffentliche Partien',
  'online.noTimeLimit': 'kein Zeitlimit',
  'online.sevenDaysPerTurn': '7 Tage/Zug',
  'online.hoursPerTurn': '{hours} h/Zug',
  'online.gameBy': 'Partie von {name}',
  'online.openGame': 'Offene Partie',
  'online.joinedCount': '{n} beigetreten',
  'online.join': 'Beitreten',
  // Matchmaking rooms (widgets/room_card.dart) — server-hosted, always open
  'online.officialGames': 'Offizielle Partien',
  'online.roomBlitz': 'Blitz',
  'online.roomStandard': 'Standard',
  'online.roomKaiserreich': 'Kaiserreich',
  'online.realmCount': '{n} Reiche',
  'online.warMinutes': '{n} min Krieg',
  'online.seatsOf': '{n}/{max}',
  'online.startsIn': 'Startet in {time}',
  'online.startsAt': 'Startet am {time}',
  'online.startsMomentarily': 'Startet jeden Moment …',
  'online.startsAtSeats': 'Startet bei {n} Spielern',
  'online.countdownHours': '{h} h',
  'online.countdownMinutes': '{m} min',
  'online.roomWaiting':
      'Startet automatisch, sobald {n} Spieler dabei sind. Die übrigen '
      'Reiche führt der Computer.',
  // Leave/delete dialogs (lobby + match screen)
  'online.deleteGameQ': 'Partie löschen?',
  'online.deleteWaitingBody':
      'Die wartende Partie wird für alle Spieler gelöscht.',
  'online.leaveGameQ': 'Partie verlassen?',
  'online.leaveWaitingBody': 'Dein Platz wird wieder frei.',
  'online.leaveActiveBody':
      'Dein Reich wird ab sofort vom Computer weitergespielt. Eine Rückkehr '
      'ist nicht möglich.',
  'online.removeGameQ': 'Partie entfernen?',
  'online.removeFinishedBody':
      'Die beendete Partie verschwindet aus deiner Liste.',
  'online.leave': 'Verlassen',
  // Match screen (online_match_screen.dart)
  'online.matchTitle': 'Online-Partie',
  'online.refresh': 'Aktualisieren',
  'online.warDeclaredWaiting':
      '⚔️ {a} erklärt {b} den Krieg. {name} entscheidet noch.',
  'online.warStartsAt':
      '⚔️ {a} gegen {b}, Beginn: {time}',
  'online.warStartsAtDeadline':
      '⚔️ {a} gegen {b}, Beginn nach Ablauf der Frist',
  'online.warRound':
      '⚔️ {a} gegen {b}, Runde {round} von 20',
  'online.warRoundAwaited':
      '⚔️ {a} gegen {b}, Runde {round} von 20. {name} ist dran.',
  'online.warSettlement':
      '⚔️ {a} hat {b} besiegt und wählt die Beute.',
  'online.warCardPreparation':
      'Krieg in Vorbereitung',
  'online.warCardRounds':
      'Krieg, Runde {round} von 20 · Schlachten: {battles}',
  'online.warAttacker':
      'Angreifer',
  'online.warDefender':
      'Verteidiger',
  'online.warComputer':
      'Computer',
  'online.victoryFinished': 'Sieg\u00A0! Die Partie ist beendet.',
  'online.gameFinished': 'Die Partie ist beendet.',
  'online.shareRoomCode':
      'Teile den Raum-Code, damit deine Mitspieler beitreten können:',
  'online.turnOrder': 'Zugreihenfolge',
  'online.timeLeft': 'noch {time}',
  'online.youAreNext': 'Du bist als Nächstes dran',
  'online.turnsAhead': 'Noch {n} Züge vor dir',
  'online.allPlayers': 'Alle {n} anzeigen',
  'online.fewerPlayers': 'Weniger anzeigen',
  'online.sinceLastTurn': 'Seit deinem letzten Zug',
  'online.nothingNew': 'Nichts Neues.',
  'online.allEvents': 'Alle Ereignisse',
  'online.players': 'Spieler',
  'online.youSuffix': ' (du)',
  'online.idleTurns': '{n} {n|Zug|Züge} inaktiv',
  'online.kick': 'Rauswerfen',
  'online.eliminated': 'ausgeschieden',
  'online.eliminatedTitle': 'Dein Reich ist verloren',
  'online.eliminatedBody':
      'Du spielst nicht mehr mit, kannst die Partie aber weiter verfolgen: '
      'Spieler, Karte und Ereignisse bleiben sichtbar.',
  'online.leaveEliminatedBody': 'Die Partie verschwindet aus deiner Liste.',
  'online.settingsTitle': 'Einstellungen',
  'online.settingsRules':
      'Krieg ab {war} · Reformation {reformation} · Osmanen {ottoman} · '
      'Computer: {ai}',
  'online.hostLine': 'Gastgeber: {name}',
  'online.showWarOnMap': 'Zum Kampfgebiet',
  'online.startGame': 'Spiel starten',
  'online.soloStartHint':
      'Du kannst auch allein gegen die Computer-Reiche starten. Danach kann '
      'niemand mehr beitreten.',
  'online.waitForHost': 'Warte, bis der Gastgeber das Spiel startet …',
  'online.playTurn': 'Zug spielen',
  'online.warPrepDeploy': 'Kriegsvorbereitung: Truppen aufstellen',
  'online.viewRealmAndMap': 'Reich & Karte ansehen',
  'online.seatLost':
      '{realm} hat den Königssitz verloren. Vorläufiger Sitz: ({x}, {y}). Du '
      'kannst ihn gratis verlegen, spätestens in deinem nächsten Zug.',
  'online.chooseSeat': 'Königssitz wählen',
  'online.kickPlayerQ': 'Spieler rauswerfen?',
  'online.kickPlayerBody':
      '{name} hat mehrere Züge in Folge nicht gespielt. Das Reich '
      'wird ab sofort vom Computer weitergeführt.',
  // Setup screen (online_setup_screen.dart)
  'online.enterRoomCode': 'Bitte den 5-stelligen Raum-Code eingeben',
  'online.rulerNeedsName': 'Der Herrscher braucht einen Namen',
  'online.newOnlineGame': 'Neue Online-Partie',
  'online.joinGame': 'Partie beitreten',
  'online.roomCode': 'Raum-Code',
  'online.roomCodeHint': 'z. B. KQXBE',
  'online.matchSection': 'Partie',
  'online.yourRealm': 'Dein Reich',
  'online.rulerName': 'Name des Herrschers',
  'online.rulerLine': 'Herrscher: {name}',
  'online.createGame': 'Partie erstellen',
  'online.turnTimeLimit': 'Zug-Zeitlimit',
  'online.off': 'Aus',
  'online.sevenDays': '7 Tage',
  'online.visibility': 'Sichtbarkeit',
  'online.private': 'Privat',
  'online.public': 'Öffentlich',
  'online.publicHint':
      'Jeder kann diese Partie in der Liste sehen und beitreten.',
  'online.privateHint': 'Nur Spieler mit dem Raum-Code können beitreten.',
  'online.warTurnTime': 'Zugzeit im Krieg',

  // Connection problems (services/api_client.dart). Each names the likely
  // cause AND what the player can do — a bare "Server nicht erreichbar"
  // left them guessing whether it was their phone or the server.
  'online.errOffline':
      'Keine Internetverbindung. Prüfe WLAN oder mobile Daten. Dein Zug '
      'wurde nicht gesendet.',
  'online.errUnknownHost':
      'Server "{url}" nicht gefunden. Prüfe die Server-Adresse in den '
          'Online-Einstellungen und deine Internetverbindung.',
  'online.errRefused':
      'Der Server nimmt gerade keine Verbindungen an. Vermutlich ist er '
      'offline oder startet neu. Bitte versuche es in ein paar Minuten '
      'erneut.',
  'online.errTimeout':
      'Der Server antwortet nicht (Zeitüberschreitung). Deine Verbindung ist '
      'sehr langsam oder der Server ist überlastet. Dein Zug wurde nicht '
      'gesendet.',
  'online.errTls':
      'Gesicherte Verbindung zum Server fehlgeschlagen. Prüfe die '
          'Server-Adresse (http/https) und die Uhrzeit deines Geräts.',
  'online.errBadResponse':
      'Unerwartete Antwort vom Server. Prüfe die Server-Adresse. Dort '
      'antwortet gerade kein PCKaiser-Server.',
  'online.errServerDown':
      'Der Server hat einen Fehler gemeldet und ist momentan nicht '
          'verfügbar. Bitte versuche es später noch einmal.',
  'online.errServer': 'Serverfehler ({code}). Bitte versuche es erneut.',
  // Heading over a server REJECTION (the server answered and explained
  // itself; the explanation is the message below this line).
  'online.errServerTitle': 'Meldung vom Server',
  // Shown above the lobby / match list while the last refresh failed.
  'online.offlineBanner': 'Keine Verbindung zum Server',
  'online.retry': 'Erneut versuchen',
  // Yearly Weltmeisterschaft (2026-10-26, user request) — sign-up banner
  // (widgets/championship_banner.dart) and hall of fame
  // (screens/championship_screen.dart).
  'championship.title': 'Weltmeisterschaft',
  'championship.titleYear': 'PCKaiser-Weltmeisterschaft {year}',
  'championship.pitch':
      'Einmal im Jahr: eine Partie, bis zu 16 Spieler. Wer am längsten '
      'durchhält, wird Weltmeister.',
  'championship.startsAt': 'Start: {time}',
  'championship.signUp': 'Anmelden',
  'championship.signedUp': 'Du bist dabei',
  'championship.full': 'Ausgebucht',
  'championship.seatsLeft': 'Noch {n} {n|Platz|Plätze} frei',
  'championship.roomWaiting':
      'Startet am {time} mit allen Angemeldeten. Die übrigen Reiche führt '
      'der Computer. Wer 3 Züge in Folge verpasst, scheidet aus.',
  'championship.consentTitle': 'PCKaiser-Weltmeisterschaft',
  'championship.consentBody':
      'Einmal im Jahr spielen bis zu 16 Spieler online um den Titel. Sollen '
      'wir dir Bescheid geben, wenn die Anmeldung öffnet? (Höchstens einmal '
      'im Jahr, abschaltbar unter Optionen.)',
  'championship.consentYes': 'Ja, Bescheid geben',
  'championship.consentNo': 'Nein danke',
  'championship.hallOfFame': 'Ruhmeshalle',
  'championship.finishedOn': 'Beendet am {time}',
  'championship.noResults': 'Noch keine Weltmeister',
  'championship.noResultsHint':
      'Jedes Jahr am 1. November startet die PCKaiser-Weltmeisterschaft. '
      'Die Ranglisten aller Spieler erscheinen hier.',
  'championship.reasonWinner': 'Weltmeister',
  'championship.reasonSurvived': 'bis zum Ende dabei',
  'championship.reasonEliminated': 'ausgeschieden {year}',
  'championship.reasonLeft': 'aufgegeben {year}',
  'championship.reasonKicked': 'wegen Inaktivität entfernt {year}',
};

const Map<String, String> onlineEn = {
  'online.watchWar': 'Watch the war live',
  // Lobby (online_screen.dart)
  'online.setupTitle': 'Set up online play',
  'online.choosePlayerName': 'Choose player name',
  'online.serverAddress': 'Server address',
  'online.yourName': 'Your name',
  'online.connect': 'Connect',
  'online.serverAndName': 'Server & name',
  'online.playerNameTooltip': 'Player name',
  'online.newMatch': 'New game',
  'online.joinByCode': 'Join by code',
  'online.pitchTitle': 'Play online against others',
  'online.pitchBody':
      'Pick your player name, create a game and share the room code. You '
      'play whenever it is your turn.',
  'online.signedInAs': 'Signed in as {name}',
  'online.noMatchesYet':
      'No online games yet. Create one or join with a room code.',
  'online.waitingJoined': 'Waiting for players ({n} joined)',
  'online.waitingSeats': 'Waiting for players ({n}/{max} seats)',
  'online.finished': 'Finished',
  'online.warStartLabel': 'War begins',
  'online.deadlineLabel': 'Deadline',
  'online.copyRoomCode': 'Copy room code',
  'online.roomCodeCopied': 'Room code copied',
  'online.deleteGame': 'Delete game',
  'online.leaveGame': 'Leave game',
  'online.publicGames': 'Public games',
  'online.noTimeLimit': 'no time limit',
  'online.sevenDaysPerTurn': '7 days/turn',
  'online.hoursPerTurn': '{hours} h/turn',
  'online.gameBy': 'Game by {name}',
  'online.openGame': 'Open game',
  'online.joinedCount': '{n} joined',
  'online.join': 'Join',
  // Matchmaking rooms (widgets/room_card.dart) — server-hosted, always open
  'online.officialGames': 'Official games',
  'online.roomBlitz': 'Blitz',
  'online.roomStandard': 'Standard',
  'online.roomKaiserreich': 'Empire',
  'online.realmCount': '{n} realms',
  'online.warMinutes': '{n} min war',
  'online.seatsOf': '{n}/{max}',
  'online.startsIn': 'Starts in {time}',
  'online.startsAt': 'Starts {time}',
  'online.startsMomentarily': 'Starting any moment …',
  'online.startsAtSeats': 'Starts at {n} players',
  'online.countdownHours': '{h} h',
  'online.countdownMinutes': '{m} min',
  'online.roomWaiting':
      'Starts automatically once {n} players have joined. The remaining '
      'realms are run by the computer.',
  // Leave/delete dialogs (lobby + match screen)
  'online.deleteGameQ': 'Delete game?',
  'online.deleteWaitingBody':
      'The waiting game will be deleted for all players.',
  'online.leaveGameQ': 'Leave game?',
  'online.leaveWaitingBody': 'Your seat becomes free again.',
  'online.leaveActiveBody':
      'Your realm will be played by the computer from now on. There is no '
      'way back.',
  'online.removeGameQ': 'Remove game?',
  'online.removeFinishedBody':
      'The finished game disappears from your list.',
  'online.leave': 'Leave',
  // Match screen (online_match_screen.dart)
  'online.matchTitle': 'Online game',
  'online.refresh': 'Refresh',
  'online.warDeclaredWaiting':
      '⚔️ {a} declares war on {b}. {name} is still deciding.',
  'online.warStartsAt':
      '⚔️ {a} against {b}, begins: {time}',
  'online.warStartsAtDeadline':
      '⚔️ {a} against {b}, begins when the time runs out',
  'online.warRound':
      '⚔️ {a} against {b}, round {round} of 20',
  'online.warRoundAwaited':
      '⚔️ {a} against {b}, round {round} of 20. {name} is up.',
  'online.warSettlement':
      '⚔️ {a} has defeated {b} and is choosing the spoils.',
  'online.warCardPreparation':
      'War in preparation',
  'online.warCardRounds':
      'War, round {round} of 20 · battles: {battles}',
  'online.warAttacker':
      'Attacker',
  'online.warDefender':
      'Defender',
  'online.warComputer':
      'computer',
  'online.victoryFinished': 'Victory! The game is over.',
  'online.gameFinished': 'The game is over.',
  'online.shareRoomCode':
      'Share the room code so your fellow players can join:',
  'online.turnOrder': 'Turn order',
  'online.timeLeft': '{time} left',
  'online.youAreNext': 'You are next',
  'online.turnsAhead': '{n} turns before yours',
  'online.allPlayers': 'Show all {n}',
  'online.fewerPlayers': 'Show fewer',
  'online.sinceLastTurn': 'Since your last turn',
  'online.nothingNew': 'Nothing new.',
  'online.allEvents': 'All events',
  'online.players': 'Players',
  'online.youSuffix': ' (you)',
  'online.idleTurns': '{n} {n|turn|turns} idle',
  'online.kick': 'Kick',
  'online.eliminated': 'eliminated',
  'online.eliminatedTitle': 'Your realm is lost',
  'online.eliminatedBody':
      "You're out of the game but can keep following it: players, map and "
      'events stay visible.',
  'online.leaveEliminatedBody': 'The game disappears from your list.',
  'online.settingsTitle': 'Settings',
  'online.settingsRules':
      'War from {war} · Reformation {reformation} · Ottomans {ottoman} · '
      'Computer: {ai}',
  'online.hostLine': 'Host: {name}',
  'online.showWarOnMap': 'Go to the fighting',
  'online.startGame': 'Start game',
  'online.soloStartHint':
      'You can also start alone against the computer realms. After that, '
      'nobody else can join.',
  'online.waitForHost': 'Waiting for the host to start the game …',
  'online.playTurn': 'Play turn',
  'online.warPrepDeploy': 'War preparation: deploy troops',
  'online.viewRealmAndMap': 'View realm & map',
  'online.seatLost':
      '{realm} has lost its royal seat. Provisional seat: ({x}, {y}). You can '
      'move it for free, on your next turn at the latest.',
  'online.chooseSeat': 'Choose royal seat',
  'online.kickPlayerQ': 'Kick player?',
  'online.kickPlayerBody':
      '{name} has missed several turns in a row. The realm will be '
      'run by the computer from now on.',
  // Setup screen (online_setup_screen.dart)
  'online.enterRoomCode': 'Please enter the 5-character room code',
  'online.rulerNeedsName': 'The ruler needs a name',
  'online.newOnlineGame': 'New online game',
  'online.joinGame': 'Join game',
  'online.roomCode': 'Room code',
  'online.roomCodeHint': 'e.g. KQXBE',
  'online.matchSection': 'Game',
  'online.yourRealm': 'Your realm',
  'online.rulerName': 'Ruler name',
  'online.rulerLine': 'Ruler: {name}',
  'online.createGame': 'Create game',
  'online.turnTimeLimit': 'Turn time limit',
  'online.off': 'Off',
  'online.sevenDays': '7 days',
  'online.visibility': 'Visibility',
  'online.private': 'Private',
  'online.public': 'Public',
  'online.publicHint': 'Anyone can see this game in the list and join.',
  'online.privateHint': 'Only players with the room code can join.',
  'online.warTurnTime': 'Turn time in war',

  // Connection problems (services/api_client.dart) — see the German part.
  'online.errOffline':
      'No internet connection. Check Wi-Fi or mobile data. Your move was not '
      'sent.',
  'online.errUnknownHost':
      'Server "{url}" not found. Check the server address in the online '
          'settings and your internet connection.',
  'online.errRefused':
      'The server is not accepting connections right now. It is probably '
      'offline or restarting. Please try again in a few minutes.',
  'online.errTimeout':
      'The server is not responding (timed out). Your connection is very '
      'slow or the server is overloaded. Your move was not sent.',
  'online.errTls':
      'Secure connection to the server failed. Check the server address '
          '(http/https) and your device clock.',
  'online.errBadResponse':
      'Unexpected answer from the server. Check the server address. No '
      'PCKaiser server is responding there.',
  'online.errServerDown':
      'The server reported an error and is currently unavailable. Please '
          'try again later.',
  'online.errServer': 'Server error ({code}). Please try again.',
  'online.errServerTitle': 'Message from the server',
  'online.offlineBanner': 'No connection to the server',
  'online.retry': 'Try again',
  // Yearly championship (2026-10-26, user request).
  'championship.title': 'World Championship',
  'championship.titleYear': 'PCKaiser World Championship {year}',
  'championship.pitch':
      'Once a year: one game, up to 16 players. Whoever lasts longest '
      'becomes world champion.',
  'championship.startsAt': 'Starts: {time}',
  'championship.signUp': 'Sign up',
  'championship.signedUp': "You're in",
  'championship.full': 'Full',
  'championship.seatsLeft': '{n} {n|seat|seats} left',
  'championship.roomWaiting':
      'Starts on {time} with everyone signed up. The computer plays the '
      'remaining realms. Miss 3 turns in a row and you are out.',
  'championship.consentTitle': 'PCKaiser World Championship',
  'championship.consentBody':
      'Once a year, up to 16 players compete online for the title. Shall we '
      'let you know when sign-up opens? (At most once a year. You can switch '
      'it off in Options.)',
  'championship.consentYes': 'Yes, notify me',
  'championship.consentNo': 'No thanks',
  'championship.hallOfFame': 'Hall of fame',
  'championship.finishedOn': 'Finished {time}',
  'championship.noResults': 'No champions yet',
  'championship.noResultsHint':
      'Every year on 1 November the PCKaiser World Championship begins. '
      "Every player's final ranking appears here.",
  'championship.reasonWinner': 'World champion',
  'championship.reasonSurvived': 'lasted to the end',
  'championship.reasonEliminated': 'eliminated in {year}',
  'championship.reasonLeft': 'gave up in {year}',
  'championship.reasonKicked': 'removed for inactivity in {year}',
};
