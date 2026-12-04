/// String-table part for the "war" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `war.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> warDe = {
  // Gegnerzug live auf der Karte
  'war.watching': '{name} zieht …',
  'war.watchingSettlement': '{name} wählt die Beute …',
  'war.liveOffline': 'Verbindung wird wiederhergestellt …',
  'war.showMove': 'Zum letzten Zug',
  'war.liveBattle':
      'Gefecht ({place}): du verlierst {own} Mann, der Gegner {enemy}.',
  // --- War panel: preparation window ---
  'war.prepTitle': 'Kriegsvorbereitung',
  'war.prepVs': '{attacker} gegen {defender}',
  // Eine Statuszeile statt eines Absatzes (2026-08-13): kurz, mit Icon.
  'war.scheduledStart': 'Beginn: {time}',
  // Wer die erste Kriegsrunde eröffnet, schon während der Vorbereitung
  // (2026-08-24, Nutzerwunsch) — damit klar ist, ob man zum Termin
  // selbst am Zug ist.
  'war.scheduledStartYouFirst': 'Beginn: {time}, du ziehst zuerst',
  'war.scheduledStartEnemyFirst': 'Beginn: {time}, {realm} zieht zuerst',
  'war.prepWaitingBoth': 'Der Krieg beginnt, sobald beide Seiten bereit sind.',
  'war.prepOwesPlan': 'Lege fest, wer dein Heer führt.',
  'war.stanceSection': 'Truppenhaltung',
  'war.tapTroopHint': 'Wähle eine Truppe, auch auf der Karte.',
  'war.choose': 'Kriegsplan wählen',
  // Revisable plan (2026-08-09): Führung umstellen + Zeiten anpassen,
  // solange die Vorbereitung läuft.
  'war.planLive': 'Selbst führen',
  'war.planAuto': 'Computer führt',
  'war.adjustTimes': 'Zeiten anpassen',
  'war.noCommonTime': 'Kein gemeinsamer Termin. Passe deine Zeiten an.',
  'war.noCommonTimeAt':
      'Kein gemeinsamer Termin. Beginn: {time}. Passe deine Zeiten an, um '
      'ihn zu verlegen.',
  // Gegner lässt den Computer führen (2026-10-04): der Beginn gehört der
  // Live-Seite allein, die ihn auch vorziehen darf.
  'war.enemyDelegatedStart':
      '{realm} lässt den Computer führen. Beginn: {time}.',
  'war.enemyDelegatedFallback':
      '{realm} lässt den Computer führen. Beginn am Ende der '
      'Vorbereitungsfrist.',
  'war.startNow': 'Krieg jetzt beginnen',
  'war.startNowConfirmTitle': 'Krieg jetzt beginnen?',
  'war.startNowConfirmBody':
      '{realm} lässt den Computer führen. Der Krieg beginnt sofort, und du '
      'ziehst zuerst.',
  'war.delegateConfirmTitle': 'Dem Computer übergeben?',
  'war.delegateConfirmAt':
      'Dann beginnt der Krieg zur Zeit von {realm}: {time}.',
  'war.delegateConfirmFallback':
      'Dann beginnt der Krieg am Ende der Vorbereitungsfrist, oder früher, '
      'wenn dein Gegner ihn selbst startet.',
  'war.enemyStillChoosing': 'Wartet auf {realm}',
  // Die ausführliche Erklärung steckt hinter dem ⓘ des Panels, damit die
  // Leiste über der Karte schlank bleibt (2026-08-13, Nutzerwunsch).
  'war.mobilize': 'Mobilmachen',
  'war.prepHelpMobilize':
      '\n\n• Mobilmachen: Bis zum Kriegsbeginn dürfen beide Seiten Truppen '
      'ausheben, verstärken, ausbilden und auf eigenes Land verlegen. Preise '
      'und Rekrutenlimit bleiben gleich.',
  'war.prepHelpTooltip': 'Erklärung',
  'war.prepHelpBody':
      '• Führung: „Selbst führen" (du befiehlst jede Kriegsrunde selbst) '
      'oder „Computer führt" (dein Heer kämpft nach den '
      'Truppenhaltungen).\n\n• Haltung: Truppe in der Liste oder auf der Karte antippen, '
      'dann „Halten" '
      '(verteidigt ihre Stellung) oder „Angreifen" (marschiert auf den '
      'feindlichen Königssitz). Sie gilt, wenn der Computer führt oder deine '
      'Zeit abläuft.\n\n• Bis zum Kriegsbeginn bleibt alles änderbar.',
  'war.prepHelpOnline':
      '\n\n• Beginn: Beide Seiten schlagen Zeiten vor; die früheste '
      'gemeinsame Stunde wird der Kriegsbeginn. Lässt der Gegner den '
      'Computer führen, gilt deine früheste Zeit. Findet sich keine, beginnt '
      'der Krieg am Ende der Vorbereitungsfrist.',

  // --- War panel: header & banners ---
  'war.barAgainst': 'gegen {realm}',
  'war.barAttackedBy': '{realm} greift an',
  'war.barSides': '{a} gegen {b}',
  'war.barPreparation': 'Vorbereitung',
  'war.youMove': 'Du ziehst',
  'war.otherMoves': '{name} zieht',
  'war.panelOrders': 'Befehle',
  'war.planTitle': 'Feldzug planen',
  'war.planAgainst': 'Gegen',
  'war.planFarRealms': '{n} {n|Reich|Reiche} ohne gemeinsame Grenze',
  'war.planCommand': 'Wer führt?',
  'war.planCommandMe': 'Ich',
  'war.planCommandAi': 'Computer',
  'war.planCommandLater': 'Später',
  'war.planStart': 'Beginn',
  'war.winterRuleTooltipClassic':
      'Nach Runde 20 beendet der Winter den Krieg. Dann entscheidet, wer mit '
      'stärkeren Truppen wertvolleres feindliches Gebiet besetzt hält.',
  'war.winterRuleTooltip':
      'Nach Runde 20 beendet der Winter den Krieg. Dann entscheidet, wer '
      'mehr (und wertvolleres) feindliches Gebiet besetzt hält und wer mehr '
      'Schlachten gewonnen hat.',
  'war.roundCounter': 'Runde {round}/20',
  'war.openMenuTooltip': 'Kriegsmenü öffnen',
  'war.collapse': 'Einklappen',
  'war.autopilotBanner':
      'Der Computer führt gerade deine Truppen in diesem Krieg gegen '
      '{enemy}, weil du den Beginn verpasst hast.',
  'war.resumeCommand': 'Kontrolle übernehmen',
  'war.capitalHeldSealBanner':
      'Du hältst den gegnerischen Königssitz\u00A0! „Runde beenden" besiegelt '
      'jetzt den Sieg. Halte das Feld bis dahin.',
  'war.capitalHeldBanner':
      'Du hältst den gegnerischen Königssitz\u00A0! Übersteht deine Armee dort '
      'die nächste Runde, ist der Krieg gewonnen.',
  'war.capitalLostBanner':
      'Der Feind hält deinen Königssitz\u00A0! Erobere das Feld zurück, sonst ist '
      'der Krieg verloren.',
  'war.capitalRaceLostBanner':
      'Der Feind hält deinen Königssitz und war zuerst dort. Seinen '
      'Königssitz zu besetzen rettet dich nicht: Erobere deinen zurück, '
      'sonst ist der Krieg verloren.',
  'war.enemyWantsPeaceBannerClassic':
      'Der Gegner wünscht Frieden\u00A0! „Frieden" und „Runde beenden" beendet '
      'den Krieg. Die Punkte entscheiden über die Beute.',
  'war.enemyWantsPeaceBanner':
      'Der Gegner wünscht Frieden\u00A0! „Frieden" und „Runde beenden" beendet '
      'den Krieg ohne Gebietsänderungen.',
  'war.peaceWishSentBanner':
      'Friedenswunsch geäußert. Er gilt nur für diese Runde. Stimmt der '
      'Gegner nicht zu, wünsche nächste Runde erneut Frieden.',
  'war.peaceWishStandingBanner':
      'Dein Friedenswunsch gilt für jede weitere Runde, weil du keine '
      'Truppen mehr hast.',
  'war.objectiveBannerClassic':
      'Ziel: Erreiche den gegnerischen Königssitz (Fahne), dann gehört dir '
      'das ganze Reich. Nach Runde 20 beendet der Winter den Krieg.',
  'war.objectiveBanner':
      'Ziel: Erobere den gegnerischen Königssitz (Fahne) und halte ihn eine '
      'volle Runde. Nach Runde 20 beendet der Winter den Krieg.',

  // --- War panel: unit selection & troop sheet ---
  'war.selectUnitHint':
      'Tippe eine Truppe auf der Karte oder unter „Truppen" an, dann ein '
      'Ziel auf der Karte.',
  'war.selectedUnitMoves': '{name} · Züge {moves}',
  'war.clearSelection': 'Auswahl aufheben',
  'war.detailsTitle': 'Truppen & Feindheer',
  'war.yourTroopsHint': 'Deine Truppen: tippen zum Auswählen',
  'war.autoWarStance': 'Bei Auto-Krieg: ',
  'war.stanceHold': 'Halten',
  'war.stanceAttack': 'Angreifen',
  'war.stanceTargetLabel': 'Marschziel: ',
  'war.stanceTargetSeat': 'gegnerischer Königssitz',
  'war.stanceTargetTile': '{place}',
  'war.stanceTargetPick': 'Auf Karte wählen',
  'war.stanceTargetReset': 'Zurücksetzen',
  'war.stanceTargetHint': 'Marschziel für „{name}" antippen',
  'war.stanceHoldPosition': 'Position halten',
  'war.enemyArmyDestroyed': 'Das feindliche Heer ist vernichtet\u00A0!',
  'war.troopOne': 'Truppe',
  'war.troopMany': 'Truppen',
  'war.classCount': '{count}× {class}',
  'war.enemyArmyIntel':
      'Feindliches Heer: {units} {unitWord} ({classes}) · laut Spionage '
      '~{men} Mann (Stand Anno {year})',
  'war.enemyArmyUnknown':
      'Feindliches Heer: {units} {unitWord} ({classes}). Die Mannstärke '
      'bleibt ohne Spionage verborgen.',
  'war.movesLeftTooltip': 'Verbleibende Züge: {moves}',
  'war.occupiesEnemySuffix': ' — besetzt feindliches Gebiet',
  'war.occupiesEnemy': 'Besetzt feindliches Gebiet',
  'war.stanceTooltip': 'Haltung: {stance}',
  'war.unitChipLabel': '{name} · {men} Mann · ⚔ {strength}',
  // Online-Test 2026-12-04 (Runde 3)
  'war.legendStrength': '⚔ Kampfstärke',
  'war.legendStack': '{letters}: mehrere Gattungen auf einem Feld',
  'war.autopilotBannerChosen':
      'Der Computer führt deine Truppen in diesem Krieg gegen {enemy}.',
  'war.enemyWishedPeaceLastRound': '{realm} wünschte letzte Runde Frieden.',
  'war.turnResumesAfterWar': 'Dein Jahreszug geht nach dem Krieg weiter.',
  'war.ownTroopTitle': 'Deine Truppe „{unit}"',
  'war.mergeHere': 'Hierhin ziehen',
  'war.selectThis': 'Diese auswählen',
  'war.attackConfirmTitle': 'Angreifen?',
  'war.attackConfirm': 'Angreifen',
  'war.attackOwn': 'Deine Truppe: {unit}',
  'war.attackTarget': 'Ziel: {classes}',
  'war.attackFortified': 'Der Gegner steht auf einem befestigten Feld ({building}).',
  'war.attackStrengthIntel':
      'Feindliches Heer laut Spionage: ~{men} Mann (Stand Anno {year})',
  'war.attackStrengthUnknown':
      'Stärke des Gegners: ? (ohne Spionage unbekannt)',

  // --- War panel: action tiles ---
  'war.plunderNeedUnit': 'Erst eine Truppe wählen',
  'war.plunderAlreadyDone': 'Diese Armee hat diese Runde schon geplündert',
  'war.plunderNotEnemyLand': 'Die Truppe muss auf feindlichem Gebiet stehen',
  'war.plunderNothingHere': 'Hier steht nichts zum Plündern',
  'war.plunderHint': 'Bebautes feindliches Feld plündern',
  'war.troopsAction': 'Truppen',
  'war.troopsTooltip': 'Deine Truppen & das Feindheer',
  'war.plunderAction': 'Plündern',
  'war.plunderReportTitle': 'Plünderung',
  'war.withdrawPeace': 'Zurückziehen',
  'war.peaceAction': 'Frieden',
  'war.withdrawPeaceTooltip': 'Friedenswunsch zurückziehen',
  'war.peaceTooltipClassic':
      'Frieden wünschen (nur für diese Runde). Stimmen beide Seiten zu, '
      'entscheiden die Punkte über die Beute',
  'war.peaceTooltip':
      'Frieden wünschen (nur für diese Runde). Stimmen beide Seiten zu, endet '
      'der Krieg ohne Gebietsänderungen',
  'war.endRound': 'Runde beenden',
  'war.roundReportTitle': 'Rundenbericht',

  // --- War panel: claim settlement ---
  'war.victoryClaim': 'Sieg\u00A0! Anspruch: {claim}',
  'war.defeatClaim': 'Niederlage. Anspruch des Siegers: {claim}',
  'war.showExplanation': 'Erklärung zeigen',
  'war.done': 'Fertig',
  'war.settlementWinnerHelp':
      'Tippe angrenzende Felder des Verlierers an. Den Rest bekommst du in '
      'Talern.',
  'war.settlementLoserHelp': 'Der Sieger wählt nun Felder deines Landes.',
  'war.takeWholeLand': 'Ganzes Land übernehmen',
  'war.autoAnnex': 'Auto-Annexion',
  'war.doneRemainderTaler': 'Fertig, Rest in Talern',
  // Box-select annexation (long-press an enemy tile, then drag the frame).
  'war.annexDragHint':
      'Halte ein gegnerisches Feld gedrückt und ziehe den Rahmen über '
      'die Felder, die du übernehmen willst.',
  'war.annexSelectionStatus': '{selected} ausgewählt · {plan} annektierbar',
  'war.annexSelected': 'Annektieren: {count} · {value} T',
  'war.peaceTreatyTitle': 'Friedensschluss',

  // --- War report popup ---
  'war.reportTitle': 'Kriegsbericht',
  'war.continueLabel': 'Weiter',
  'war.totalLossesTitle': 'Verluste gesamt',
  'war.totalLossesBody':
      'Du: −{own} Mann · Gegner: −{enemy} Mann ({battles} Schlachten).',
  'war.conquestTitle': 'Eroberung',
  'war.conquestOne': '{realm} übernimmt 1 Feld.',
  'war.conquestMany': '{realm} übernimmt {count} Felder.',
  'war.summaryTitle': 'Kriegsbilanz',
  'war.summaryRounds': '{rounds} {rounds|Runde|Runden}, {battles} {battles|Schlacht|Schlachten}.',
  'war.sideYou': '{realm} (du)',
  'war.tallyLine': '{side}: {parts}.',
  'war.tallyMenLost': '−{n} Mann',
  'war.tallyBattleWonOne': '{n} Schlacht gewonnen',
  'war.tallyBattlesWon': '{n} Schlachten gewonnen',
  'war.tallyLoot': '{n} T erbeutet',
  'war.tallyTileOne': '{n} Feld erobert',
  'war.tallyTilesMany': '{n} Felder erobert',
  'war.theEnemy': 'der Feind',
  'war.battleLoss': '{realm}: „{unit}" verliert {losses} Mann.',
  'war.battleLossDestroyed':
      '{realm}: „{unit}" verliert {losses} Mann und ist vernichtet\u00A0!',
  'war.attackRepelled': 'Der Angriff wurde abgeschlagen.',
  'war.attackSucceeded': 'Der Angriff war erfolgreich.',
  'war.attackPrevailed': 'Die Angreifer behalten die Oberhand.',
  'war.defenderPrevailed': 'Die Verteidiger schlagen den Angriff zurück.',
  'war.battleAtTown': 'Schlacht bei {town}',
  'war.battleOnTile': 'Schlacht: {place}',
  'war.tileOf': '{tile} von {realm}',
  'war.bareTile': 'Feld',
  'war.plunderEntryTitle': 'Plünderung: {building} von {victim}',
  'war.plunderFieldLost':
      'Das Feld ist zerstört und gehört niemandem mehr.',
  'war.plunderDevastated':
      'Das Feld ist verwüstet und liegt {years} Jahre brach.',
  'war.plunderLoot': '{loot} Taler erbeutet.',
  'war.plunderKilled': '{count} Einwohner getötet.',
  'war.plunderNothing': '{realm} plündert, findet aber nichts.',
  'war.rulerCapturedTitle': 'Herrscher gefangen\u00A0!',
  'war.theRuler': 'den Herrscher',
  'war.rulerCapturedBody':
      '{realm} nimmt {ruler} von {loser} gefangen. Der Krieg ist entschieden.',
  'war.capitalSeizedTitle': 'Königssitz besetzt\u00A0!',
  'war.capitalLostTitle': 'Dein Königssitz ist besetzt\u00A0!',
  'war.capitalSeizedBody':
      'Deine Armee hält den Königssitz von {besieged}. Hältst du ihn die '
      'nächste Runde, ist der Krieg gewonnen.',
  'war.capitalLostBody':
      '{realm} hält deinen Königssitz\u00A0! Erobere ihn in der nächsten Runde '
      'zurück, sonst ist der Krieg verloren.',
  'war.warEndTitle': 'Kriegsende',
  'war.warWonConquered':
      '{realm} gewinnt den Krieg und übernimmt das gesamte Reich von '
      '{loser}\u00A0!',
  'war.warWonClaim':
      '{realm} gewinnt den Krieg gegen {loser} (Anspruch: {claim} Punkte).',
  'war.peaceTitle': 'Frieden',
  'war.warDrawBody': 'Der Krieg endet unentschieden. Alle Truppen kehren heim.',
  'war.peaceAgreedTitle': 'Frieden geschlossen',
  'war.peaceAgreedBody':
      'Beide Seiten beenden den Krieg. Alle Truppen kehren heim. Das Land '
      'bleibt unverändert.',
  'war.winterTitle': 'Winter',
  'war.winterBody':
      'Der Krieg musste wegen des hereinbrechenden Winters beendet werden.',
  'war.claimPaidTitle': 'Kriegsentschädigung',
  'war.claimPaidBody': '{realm} erhält {amount} Taler von {from}.',
  'war.allLostTitle': 'Alles verloren\u00A0!',
  'war.totalConquestTitle': 'Totale Eroberung\u00A0!',
  'war.allLostBody':
      'Du hast dein gesamtes Land verloren. Dir bleibt kein einziges Feld '
      'mehr.',
  'war.realmOverrunBody':
      '{realm} hat sein gesamtes Land verloren. Das Reich ist von der Karte '
      'getilgt.',
  'war.peaceWishTitle': 'Friedenswunsch',
  'war.peaceWishBody': '{realm} wünscht Frieden.',
  'war.trooplessBanner':
      'Du hast keine Truppen mehr. Danach laufen die übrigen Runden ohne '
      'dich. Wünschst du jetzt Frieden, gilt das für jede weitere Runde.',
  'war.peaceDeclinedTitle': 'Frieden abgelehnt',
  'war.peaceDeclinedBody':
      '{realm} lehnt deinen Friedenswunsch ab. Der Krieg geht weiter.',
  'war.peaceDeclinedRepeatTitle': 'Frieden abgelehnt ({count}×)',
  'war.peaceDeclinedRepeatBody':
      '{realm} lehnt deinen Friedenswunsch in {count} Runden ab. Der Krieg '
      'geht weiter.',
  'war.enemyMovedTitle': 'Feindbewegung',
  'war.enemyMovedBody': '„{unit}" rückt vor: {from} → {to}.',
  'war.enemyHoldsTitle': 'Feindlage',
  'war.enemyHoldsBody': '{realm} hält seine Stellungen. Keine Bewegung.',
  'war.forcedMarriageTitle': 'Zwangsheirat',
  'war.forcedMarriageBody': '{victor} heiratet {spouse}.',
  'war.abdicationTitle': 'Abdankung',
  'war.abdicationBody': '{name} muss die Kaiserwürde niederlegen.',
  'war.conversionTitle': 'Bekehrung',
  'war.conversionBody': 'Die Dynastie von {realm} wechselt den Glauben.',
  'war.executionTitle': 'Hinrichtung',
  'war.executionBody': '{name} wird hingerichtet.',
  'war.electorStrippedTitle': 'Kurwürde verloren',
  'war.electorStrippedBody': '{name} verliert die Kurwürde.',
};

const Map<String, String> warEn = {
  // Opponent's move live on the map
  'war.watching': '{name} is moving …',
  'war.watchingSettlement': '{name} is choosing the spoils …',
  'war.liveOffline': 'Reconnecting …',
  'war.showMove': 'Show last move',
  'war.liveBattle':
      'Battle ({place}): you lose {own} men, the enemy {enemy}.',
  // --- War panel: preparation window ---
  'war.prepTitle': 'Preparations for war',
  'war.prepVs': '{attacker} against {defender}',
  'war.scheduledStart': 'Start: {time}',
  'war.scheduledStartYouFirst': 'Start: {time}, you move first',
  'war.scheduledStartEnemyFirst': 'Start: {time}, {realm} moves first',
  'war.prepWaitingBoth': 'The war begins as soon as both sides are ready.',
  'war.prepOwesPlan': 'Decide who commands your army.',
  'war.stanceSection': 'Troop stances',
  'war.tapTroopHint': 'Pick a troop, on the map too.',
  'war.choose': 'Choose war plan',
  'war.planLive': 'Command myself',
  'war.planAuto': 'Computer commands',
  'war.adjustTimes': 'Adjust times',
  'war.noCommonTime': 'No shared appointment. Adjust your times.',
  'war.noCommonTimeAt':
      'No shared appointment. Start: {time}. Adjust your times to move it.',
  'war.enemyDelegatedStart':
      '{realm} lets the computer command. Start: {time}.',
  'war.enemyDelegatedFallback':
      '{realm} lets the computer command. Start at the end of the '
      'preparation window.',
  'war.startNow': 'Start the war now',
  'war.startNowConfirmTitle': 'Start the war now?',
  'war.startNowConfirmBody':
      '{realm} lets the computer command. The war begins at once, and you '
      'move first.',
  'war.delegateConfirmTitle': 'Hand over to the computer?',
  'war.delegateConfirmAt':
      'Then the war begins at the time of {realm}: {time}.',
  'war.delegateConfirmFallback':
      'Then the war begins at the end of the preparation window, or earlier, '
      'if your opponent starts it.',
  'war.enemyStillChoosing': 'Waiting for {realm}',
  'war.mobilize': 'Mobilize',
  'war.prepHelpMobilize':
      '\n\n• Mobilize: until the war begins both sides may recruit, '
      'reinforce, drill and move troops on their own land. Prices and the '
      'levy limit stay the same.',
  'war.prepHelpTooltip': 'Explanation',
  'war.prepHelpBody':
      '• Command: "Command myself" (you give the orders every war round) or '
      '"Computer commands" (your army follows the troop stances).\n\n• '
      'Stance: tap a troop in the list or on the map, then "Hold" (defends its position) or "Attack" '
      '(marches on the enemy royal seat). It applies when the computer '
      'commands or your time runs out.\n\n• Everything stays changeable '
      'until the war begins.',
  'war.prepHelpOnline':
      '\n\n• Start: both sides propose times; the earliest shared hour '
      'becomes the start of the war. If the enemy lets the computer command, '
      'your earliest time counts. If there is none, the war starts at the '
      'end of the preparation window.',

  // --- War panel: header & banners ---
  'war.barAgainst': 'against {realm}',
  'war.barAttackedBy': '{realm} attacks',
  'war.barSides': '{a} against {b}',
  'war.barPreparation': 'Preparation',
  'war.youMove': 'Your move',
  'war.otherMoves': '{name} moves',
  'war.panelOrders': 'Orders',
  'war.planTitle': 'Plan a campaign',
  'war.planAgainst': 'Against',
  'war.planFarRealms': '{n} {n|realm|realms} without a shared border',
  'war.planCommand': 'Who leads?',
  'war.planCommandMe': 'Me',
  'war.planCommandAi': 'Computer',
  'war.planCommandLater': 'Later',
  'war.planStart': 'Start',
  'war.winterRuleTooltipClassic':
      'After round 20 winter ends the war. The side whose stronger troops '
      'hold more valuable enemy territory comes out ahead.',
  'war.winterRuleTooltip':
      'After round 20 winter ends the war. The side that holds more (and '
      'more valuable) enemy territory and has won more battles comes out '
      'ahead.',
  'war.roundCounter': 'Round {round}/20',
  'war.openMenuTooltip': 'Open war menu',
  'war.collapse': 'Collapse',
  'war.autopilotBanner':
      'The computer is currently commanding your troops in this war against '
      '{enemy} because you missed its start.',
  'war.resumeCommand': 'Take back control',
  'war.capitalHeldSealBanner':
      'You hold the enemy\'s royal seat! "End round" now seals the victory. '
      'Hold the tile until then.',
  'war.capitalHeldBanner':
      "You hold the enemy's royal seat! If your army survives the next "
      'round there, the war is won.',
  'war.capitalLostBanner':
      'The enemy holds your royal seat! Retake the tile, or the war is lost.',
  'war.capitalRaceLostBanner':
      'The enemy holds your royal seat and got there first. Occupying theirs '
      'will not save you: retake yours, or the war is lost.',
  'war.enemyWantsPeaceBannerClassic':
      'The enemy wishes for peace! "Peace" and "End round" ends the war. The '
      'score decides the spoils.',
  'war.enemyWantsPeaceBanner':
      'The enemy wishes for peace! "Peace" and "End round" ends the war '
      'without territorial changes.',
  'war.peaceWishSentBanner':
      'Peace wish declared. It only counts for this round. If the enemy does '
      'not agree, wish for peace again next round.',
  'war.peaceWishStandingBanner':
      'Your peace wish stands for every later round, because you have no '
      'troops left.',
  'war.objectiveBannerClassic':
      'Objective: Reach the enemy royal seat (flag) and the whole realm is '
      'yours. After round 20 winter ends the war.',
  'war.objectiveBanner':
      'Objective: Conquer the enemy royal seat (flag) and hold it for a full '
      'round. After round 20 winter ends the war.',

  // --- War panel: unit selection & troop sheet ---
  'war.selectUnitHint':
      'Tap a troop on the map or under "Troops", then a target on the map.',
  'war.selectedUnitMoves': '{name} · Moves {moves}',
  'war.clearSelection': 'Clear selection',
  'war.detailsTitle': 'Troops & enemy host',
  'war.yourTroopsHint': 'Your troops: tap to select',
  'war.autoWarStance': 'On auto-war: ',
  'war.stanceHold': 'Hold',
  'war.stanceAttack': 'Attack',
  'war.stanceTargetLabel': 'March target: ',
  'war.stanceTargetSeat': 'enemy royal seat',
  'war.stanceTargetTile': '{place}',
  'war.stanceTargetPick': 'Pick on map',
  'war.stanceTargetReset': 'Reset',
  'war.stanceTargetHint': 'Tap the march target for "{name}"',
  'war.stanceHoldPosition': 'Hold position',
  'war.enemyArmyDestroyed': 'The enemy host is destroyed!',
  'war.troopOne': 'troop',
  'war.troopMany': 'troops',
  'war.classCount': '{count}× {class}',
  'war.enemyArmyIntel':
      'Enemy host: {units} {unitWord} ({classes}) · spies report ~{men} '
      'men (as of Anno {year})',
  'war.enemyArmyUnknown':
      'Enemy host: {units} {unitWord} ({classes}). Its strength in men stays '
      'hidden without espionage.',
  'war.movesLeftTooltip': 'Moves remaining: {moves}',
  'war.occupiesEnemySuffix': ' — occupies enemy territory',
  'war.occupiesEnemy': 'Occupies enemy territory',
  'war.stanceTooltip': 'Stance: {stance}',
  'war.unitChipLabel': '{name} · {men} men · ⚔ {strength}',
  // Online test 2026-12-04 (round 3)
  'war.legendStrength': '⚔ combat strength',
  'war.legendStack': '{letters}: several classes on one tile',
  'war.autopilotBannerChosen':
      'The computer commands your troops in this war against {enemy}.',
  'war.enemyWishedPeaceLastRound': '{realm} wished for peace last round.',
  'war.turnResumesAfterWar': 'Your turn for this year continues after the war.',
  'war.ownTroopTitle': 'Your troop "{unit}"',
  'war.mergeHere': 'Move here',
  'war.selectThis': 'Select this one',
  'war.attackConfirmTitle': 'Attack?',
  'war.attackConfirm': 'Attack',
  'war.attackOwn': 'Your troop: {unit}',
  'war.attackTarget': 'Target: {classes}',
  'war.attackFortified': 'The enemy holds a fortified tile ({building}).',
  'war.attackStrengthIntel':
      'Enemy host according to spies: ~{men} men (as of Anno {year})',
  'war.attackStrengthUnknown': 'Enemy strength: ? (unknown without spies)',

  // --- War panel: action tiles ---
  'war.plunderNeedUnit': 'Select a troop first',
  'war.plunderAlreadyDone': 'This army has already plundered this round',
  'war.plunderNotEnemyLand': 'The troop must stand on enemy territory',
  'war.plunderNothingHere': 'There is nothing here to plunder',
  'war.plunderHint': 'Plunder a built-up enemy tile',
  'war.troopsAction': 'Troops',
  'war.troopsTooltip': 'Your troops & the enemy host',
  'war.plunderAction': 'Plunder',
  'war.plunderReportTitle': 'Plunder',
  'war.withdrawPeace': 'Withdraw',
  'war.peaceAction': 'Peace',
  'war.withdrawPeaceTooltip': 'Withdraw the peace wish',
  'war.peaceTooltipClassic':
      'Wish for peace (this round only). If both sides agree, the score '
      'decides the spoils',
  'war.peaceTooltip':
      'Wish for peace (this round only). If both sides agree, the war ends '
      'without territorial changes',
  'war.endRound': 'End round',
  'war.roundReportTitle': 'Round report',

  // --- War panel: claim settlement ---
  'war.victoryClaim': 'Victory! Claim: {claim}',
  'war.defeatClaim': "Defeat. The victor's claim: {claim}",
  'war.showExplanation': 'Show explanation',
  'war.done': 'Done',
  'war.settlementWinnerHelp':
      "Tap the loser's tiles bordering your land. You get the rest in Taler.",
  'war.settlementLoserHelp': 'The victor now chooses tiles of your land.',
  'war.takeWholeLand': 'Take the whole land',
  'war.autoAnnex': 'Auto-annex',
  'war.doneRemainderTaler': 'Done, remainder in Taler',
  // Box-select annexation (long-press an enemy tile, then drag the frame).
  'war.annexDragHint':
      'Long-press an enemy tile and drag the frame across the tiles '
      'you want to take.',
  'war.annexSelectionStatus': '{selected} selected · {plan} annexable',
  'war.annexSelected': 'Annex: {count} · {value} T',
  'war.peaceTreatyTitle': 'Peace treaty',

  // --- War report popup ---
  'war.reportTitle': 'War report',
  'war.continueLabel': 'Continue',
  'war.totalLossesTitle': 'Total losses',
  'war.totalLossesBody':
      'You: −{own} men · Enemy: −{enemy} men ({battles} battles).',
  'war.conquestTitle': 'Conquest',
  'war.conquestOne': '{realm} takes over 1 tile.',
  'war.conquestMany': '{realm} takes over {count} tiles.',
  'war.summaryTitle': 'War tally',
  'war.summaryRounds': '{rounds} {rounds|round|rounds}, {battles} {battles|battle|battles}.',
  'war.sideYou': '{realm} (you)',
  'war.tallyLine': '{side}: {parts}.',
  'war.tallyMenLost': '−{n} {n|man|men}',
  'war.tallyBattleWonOne': '{n} battle won',
  'war.tallyBattlesWon': '{n} battles won',
  'war.tallyLoot': '{n} T looted',
  'war.tallyTileOne': '{n} tile conquered',
  'war.tallyTilesMany': '{n} tiles conquered',
  'war.theEnemy': 'the enemy',
  'war.battleLoss': '{realm}: "{unit}" loses {losses} men.',
  'war.battleLossDestroyed':
      '{realm}: "{unit}" loses {losses} men and is destroyed!',
  'war.attackRepelled': 'The attack was repelled.',
  'war.attackSucceeded': 'The attack succeeded.',
  'war.attackPrevailed': 'The attackers gain the upper hand.',
  'war.defenderPrevailed': 'The defenders drive the attack back.',
  'war.battleAtTown': 'Battle at {town}',
  'war.battleOnTile': 'Battle: {place}',
  'war.tileOf': '{tile} of {realm}',
  'war.bareTile': 'Bare tile',
  'war.plunderEntryTitle': 'Plunder: {building} of {victim}',
  'war.plunderFieldLost': 'The tile is destroyed and belongs to nobody.',
  'war.plunderDevastated':
      'The tile is devastated and lies fallow for {years} years.',
  'war.plunderLoot': '{loot} Taler looted.',
  'war.plunderKilled': '{count} {count|inhabitant|inhabitants} killed.',
  'war.plunderNothing': '{realm} plunders but finds nothing.',
  'war.rulerCapturedTitle': 'Ruler captured!',
  'war.theRuler': 'the ruler',
  'war.rulerCapturedBody':
      '{realm} takes {ruler} of {loser} prisoner. The war is decided.',
  'war.capitalSeizedTitle': 'Royal seat occupied!',
  'war.capitalLostTitle': 'Your royal seat is occupied!',
  'war.capitalSeizedBody':
      'Your army holds the royal seat of {besieged}. Hold it through the next '
      'round to win the war.',
  'war.capitalLostBody':
      '{realm} holds your royal seat! Retake it in the next round, or the war '
      'is lost.',
  'war.warEndTitle': 'End of the war',
  'war.warWonConquered':
      '{realm} wins the war and takes over the entire realm of {loser}!',
  'war.warWonClaim':
      '{realm} wins the war against {loser} (claim: {claim} points).',
  'war.peaceTitle': 'Peace',
  'war.warDrawBody': 'The war ends in a draw. All troops return home.',
  'war.peaceAgreedTitle': 'Peace concluded',
  'war.peaceAgreedBody':
      'Both sides end the war. All troops return home. The land remains '
      'unchanged.',
  'war.winterTitle': 'Winter',
  'war.winterBody':
      'The war had to be ended because of the oncoming winter.',
  'war.claimPaidTitle': 'War indemnity',
  'war.claimPaidBody': '{realm} receives {amount} Taler from {from}.',
  'war.allLostTitle': 'All is lost!',
  'war.totalConquestTitle': 'Total conquest!',
  'war.allLostBody':
      'You have lost your entire land. Not a single tile remains to you.',
  'war.realmOverrunBody':
      '{realm} has lost its entire land. The realm is wiped from the map.',
  'war.peaceWishTitle': 'Peace wish',
  'war.peaceWishBody': '{realm} wishes for peace.',
  'war.trooplessBanner':
      'You have no troops left. After this round the rest run without you. '
      'If you wish for peace now, the wish stands for every later round.',
  'war.peaceDeclinedTitle': 'Peace refused',
  'war.peaceDeclinedBody':
      '{realm} refuses your offer of peace. The war goes on.',
  'war.peaceDeclinedRepeatTitle': 'Peace refused ({count}×)',
  'war.peaceDeclinedRepeatBody':
      '{realm} refuses your offer of peace in {count} rounds. The war goes on.',
  'war.enemyMovedTitle': 'Enemy movement',
  'war.enemyMovedBody': '"{unit}" advances: {from} → {to}.',
  'war.enemyHoldsTitle': 'Enemy positions',
  'war.enemyHoldsBody': '{realm} holds its positions. No movement.',
  'war.forcedMarriageTitle': 'Forced marriage',
  'war.forcedMarriageBody': '{victor} marries {spouse}.',
  'war.abdicationTitle': 'Abdication',
  'war.abdicationBody': "{name} must lay down the Kaiser's crown.",
  'war.conversionTitle': 'Conversion',
  'war.conversionBody': 'The dynasty of {realm} changes its faith.',
  'war.executionTitle': 'Execution',
  'war.executionBody': '{name} is executed.',
  'war.electorStrippedTitle': 'Electoral dignity lost',
  'war.electorStrippedBody': '{name} loses the electoral dignity.',
};
