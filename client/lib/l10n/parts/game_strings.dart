/// String-table part for the "game" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `game.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> gameDe = {
  // --- game_screen.dart ---
  'game.loadFailed': 'Spiel konnte nicht geladen werden: {error}',
  'game.saveFailed':
      'Spielstand konnte nicht gespeichert werden. Das Spiel läuft weiter, '
      'prüfe den freien Speicherplatz.',
  'game.selectTroopFirstEnemy':
      'Wähle zuerst eine deiner Truppen, dann tippe die feindliche Armee an, '
      'um sie anzugreifen\u00A0!',
  'game.selectTroopFirst': 'Wähle zuerst eine deiner Truppen\u00A0!',
  'game.dangerouslyLow': 'gefährlich niedrig',
  'game.popularityDangerLow': 'Beliebtheit gefährlich niedrig!',
  'game.uprisingRisk':
      'Beendest du einen Zug unter {limit}, verlierst du dein Reich\u00A0!',
  'game.leaveGameQuestion': 'Spiel verlassen?',
  'game.leaveGameOnlineBody':
      'Die Partie läuft auf dem Server weiter. Du kannst jederzeit '
      'zurückkehren.',
  'game.leaveGameLocalBody':
      'Das Spiel speichert erst am Zugende. Was du in diesem Zug getan '
      'hast, geht verloren.',
  'game.leaveGame': 'Spiel verlassen',
  'game.annoRealm': 'Anno {year} — {realm}',
  'game.anno': 'Anno {year}',
  'game.nearTown': 'bei {town}',
  'game.warnUprising':
      'Beliebtheit {pop} · unter {limit} verlierst du am Zugende das Reich',
  'game.warnHunger': 'Hunger · {n} {n|Kornfeld|Kornfelder} zu wenig',
  'game.warnHungerArmy': 'Hunger · zu viele Soldaten',
  'game.warnDebt': 'Kasse im Minus · {t} T',
  'game.talerAmount': '{n} T',
  'game.hudOpenRealm': 'Mein Reich öffnen',
  'game.menu': 'Menü',
  'game.menuToSeat': 'Zum Königssitz',
  'game.menuMyRealm': 'Mein Reich',
  'game.movesLeft': '{n} {n|Zug|Züge} übrig',
  'game.centerOnSeat': 'Karte auf deinen Königssitz zentrieren',
  'game.warTitle': 'Krieg\u00A0!',
  'game.warBriefingClassic':
      '{attacker} hat dir den Krieg erklärt!\n\nWähle eine Truppe, dann ein '
      'Ziel auf der Karte. Wer den gegnerischen Königssitz (Fahne) erreicht, '
      'bekommt das ganze Reich.',
  'game.warBriefing':
      '{attacker} hat dir den Krieg erklärt!\n\nWähle eine Truppe, dann ein '
      'Ziel auf der Karte. Halte den gegnerischen Königssitz (Fahne) eine '
      'volle Runde, um zu siegen.',
  'game.toArms': 'Zu den Waffen\u00A0!',
  'game.defeatTail':
      'Keine menschliche Dynastie hält mehr die Macht. Eure Herrschaft ist '
      'Geschichte.',
  'game.defeatInternalStrife':
      'Ein Umsturz hat deine Dynastie entthront (Beliebtheit unter 20).',
  'game.defeatBankruptcy':
      'Dein Reich ist bankrott gegangen und einem neuen Herrscherhaus zugefallen.',
  'game.defeatSuccessionCrisis':
      'Durch eine Thronfolgekrise ist dein Reich unter die Kontrolle des '
      'Computers gefallen.',
  'game.defeatRealmInherited':
      'Beim Tod deines Herrschers ging dein Reich durch Erbfolge an ein '
      'fremdes Herrscherhaus über.',
  'game.defeatRulerCaptured':
      'Dein Herrscher wurde im Krieg gefangen genommen und das Reich erobert.',
  'game.defeatRealmOverrun': 'Dein Reich wurde im Krieg vollständig überrannt.',
  'game.defeatDynastyExtinct': 'Deine Dynastie ist ausgestorben.',
  'game.drawBody': 'Alle Dynastien sind erloschen. Das Land bleibt herrenlos.',
  'game.victoryBody': '{realm} ist der alleinige Herrscher des ganzen Landes!',
  'game.backToMainMenu': 'Zurück zum Hauptmenü',
  // --- tile_sheet.dart ---
  'game.buyShip': 'Schiff kaufen',
  'game.noMovesLeft': 'Du hast keine Züge mehr\u00A0!',
  'game.notEnoughTaler': 'Du hast nicht genügend Taler\u00A0!',
  'game.claimTile': 'Feld beanspruchen',
  'game.claimTileCost': '1 Zug',
  'game.buyShipHint':
      'Das Schiff geht hier im Hafen vor Anker. Tippe es danach an, um es zu '
      'steuern',
  'game.steerShip': 'Schiff steuern',
  'game.steerShipHintClassic':
      '1 Zug pro Wasserfeld. Ist das Ziel ein freies Landfeld, nimmt das '
      'Schiff es in Besitz',
  'game.steerShipHint':
      '1 Zug pro Wasserfeld. Ist das Ziel ein freies Landfeld, gründet das '
      'Schiff dort ein Dorf',
  'game.steerShipPickHint':
      'Schiff steuern: Wasserfeld antippen (1 Zug pro Feld). Ein freies '
      'Landfeld wird kolonisiert',
  'game.colonizeClassic': 'Kolonisieren: Feld in Besitz nehmen',
  'game.colonizeHintClassic': 'Das Schiff wird dabei aufgelöst',
  'game.colonize': 'Kolonisieren: Dorf gründen',
  'game.colonizeHint': 'Das Schiff wird dabei aufgelöst, die Siedler bleiben',
  'game.troopTileTitle': '„{name}" — {men} Mann',
  'game.troopTileSubtitle': 'Info, Verlegen & Bearbeiten',
  'game.spiedArmyTitle': 'Spionage: Armee von {realm}',
  'game.spiedArmySubtitle': '~{men} Mann {troopClass} — Stand Anno {year}',
  'game.terrainPlain': 'Ebene',
  'game.terrainMountain': 'Berg',
  'game.terrainWater': 'Wasser',
  'game.devastatedUntil': ' (verwüstet bis Anno {year})',
  'game.tileHeaderTrailing': '{treasury} T\nnoch {moves} {moves|Zug|Züge}',
  'game.noActionHere': 'Hier ist keine Aktion möglich',
  'game.freeTile': 'Freies Feld ({terrain})',
  'game.emptyTile': 'Leeres Feld ({terrain})',
  'game.townPopulation': 'Einwohner: {pop}',
  'game.townQuarters': 'Quartiere: {garrison} von {cap} belegt',
  'game.missingTaler': 'Fehlen {amount} T',
  'game.noMovesShort': 'Keine Züge mehr',
  'game.hafenNeedsLand': 'Ein Hafen muss an dein Land grenzen',
  'game.notBordering': 'Das Feld grenzt nicht an dein Land',
  'game.foreignTile': 'Das Feld gehört {realm}',
  'game.hafenCoastHint': 'Einen Hafen baust du auf dem Wasserfeld daneben',
  // Field-cultivation box select (long-press a tile, then drag the frame;
  // releasing opens the batch-build sheet).
  'game.fieldSheetTitle': '{count} {count|Feld|Felder} ausgewählt',
  'game.shipsWaterOnly':
      'Schiffe fahren nur auf dem Wasser oder kolonisieren ein freies '
      'Landfeld\u00A0!',
  'game.notReachableBySea': 'Dieses Feld ist über See nicht erreichbar\u00A0!',
  'game.voyageCostsMoves':
      'Fahrt und Dorfgründung kosten {moves} Züge. So viele hast du nicht '
      'mehr\u00A0!',
  'game.askTownName': 'Wie soll dein Dorf heißen?',
  'game.ok': 'OK',
  // --- turn_report.dart ---
  'game.popularityTierRevolt':
      'Ihr Land steht am Rande einer Revolution\u00A0!!!',
  'game.popularityTierUprisings':
      'In ihrem Land gibt es kleinere Aufstände\u00A0!!!',
  'game.popularityTierUnpopular': 'Sie sind nicht gerade sehr beliebt.',
  'game.popularityTierAverage': 'Durchschnittlich',
  'game.popularityTierDecent': 'Nicht gerade niedrig',
  'game.popularityTierHigh': 'Sehr hoch',
  'game.popularityTierVeryHigh': 'Unglaublich hoch',
  'game.yourTurnGreeting': '{ruler}, Ihr seid am Zug\u00A0!',
  'game.officeKaiser': 'Kaiser',
  'game.officeKaiserin': 'Kaiserin',
  'game.officeSultan': 'Sultan',
  'game.officeSultanin': 'Sultanin',
  'game.officeElector': 'Kurfürst',
  'game.officeElectress': 'Kurfürstin',
  'game.rulerElector': '{ruler}, {office}',
  'game.taxesLine': 'Steuern: +{tax} T',
  'game.harborIncomeSuffix': ' — Häfen: +{income} T',
  'game.taxPopularityLine': 'Steuersatz {rate} %: {pop} Beliebtheit',
  'game.kaiserPotLine':
      'Kronschatz: {amount} T warten. Nutze „Staatskasse plündern" im '
      'Dynastie-Menü\u00A0!',
  'game.sultanPotLine':
      'Sultansschatz: {amount} T warten. Nutze „Staatskasse plündern" im '
      'Dynastie-Menü\u00A0!',
  'game.tributeWagesLine': 'Tribut: −{tribute} T — Sold: −{wages} T',
  'game.tributeLine': 'Tribut: −{tribute} T',
  'game.wagesLine': 'Sold: −{wages} T',
  'game.vsLastYear': ' ({delta} zum Vorjahr)',
  'game.populationLine': 'Bevölkerung: {population} Einwohner',
  'game.foodShortLine':
      'Nahrung reicht nur für {fed} von {need} Leuten ({percent} %)\u00A0!',
  'game.shipsReturnedLine':
      'Handelsschiffe zurück: {returned} T bei {invested} T Einsatz '
      '({diff} T)',
  'game.titlePromotedLine': 'Neuer Titel: {title}',
  'game.foodMissingOne':
      'Es fehlt etwa 1 Feld. Baue ein Kornfeld oder eine Weide\u00A0!',
  'game.foodMissingMany':
      'Es fehlen etwa {n} Felder. Baue Kornfelder und Weiden\u00A0!',
  'game.foodTooManySoldiers':
      'Zu viele Leute sind Soldaten, sie fehlen bei der Ernte\u00A0!',
  'game.foodTaxLoss': 'Hunger: {tax} T weniger Steuern',
  'game.foodPopularityLoss': 'Hunger: Beliebtheit {pop}',
  'game.famineLine':
      'Hungersnot: {loss} {loss|Soldat desertiert|Soldaten desertieren}\u00A0!',
  'game.movesLeftQuestion': 'Runde beenden?',
  'game.movesLeftOne':
      'Du hast noch {moves} Zug zum Bauen übrig. Nicht genutzte '
      'Züge verfallen am Ende der Runde.',
  'game.movesLeftMany':
      'Du hast noch {moves} Züge zum Bauen übrig. Nicht genutzte '
      'Züge verfallen am Ende der Runde.',
  'game.movesLeftBuild': 'Weiter bauen',
  'game.buildsThisRoundOne': 'Du kannst diese Runde {moves} Feld bebauen.',
  'game.buildsThisRoundMany': 'Du kannst diese Runde {moves} Felder bebauen.',
  'game.continueButton': 'Weiter',
  // --- empire_card.dart ---
  'game.male': 'Männlich',
  'game.female': 'Weiblich',
  'game.landLabel': 'Land',
  'game.random': 'Zufällig',
  'game.landTaken': '{name} (belegt)',
  'game.firstVillage': 'Erstes Dorf',
  'game.colorLabel': 'Landesfarbe',
  'game.colorAuto': 'Automatisch',
  // --- action feedback (state/action_feedback.dart) ---
  'game.fbTownFounded': '{building} {name} gegründet',
  'game.fbBuilt': '{building} gebaut',
  'game.fbBuiltMany': '{n}× {building} gebaut',
  'game.fbGrainSold': '{n} Korn verkauft',
  'game.fbCattleSold': '{n} Rinder verkauft',
  'game.fbRecruited': 'Truppe „{name}“ gebildet',
  'game.fbSoeldnerHired': 'Söldner angeworben',
  'game.fbMoneySent': '{amount} T an {realm} geschickt',
  'game.fbShipsSent': '{amount} T in Handelsschiffe gesteckt',
  'game.favouriteLine': 'Anteil am Tribut: +{amount} T',
  'game.fbFavourites': 'Anteile am Tribut festgelegt',
  'game.fbTributeCollected': 'Abgaben eingezogen',
  'game.fbCapitalRelocated': 'Königssitz verlegt',
  'game.fbTaxRate': 'Steuersatz jetzt {rate} %',
  'game.fbReinforced': 'Truppe verstärkt',
  'game.undone': 'Rückgängig: {what}',
  'game.undoneGeneric': 'Letzte Aktion rückgängig gemacht',
  'game.undoNothing': 'In diesem Zug gibt es noch nichts rückgängig zu machen',
  'game.undoIrreversible':
      'Die letzte Aktion kannst du nicht zurücknehmen. Ihr Ausgang war '
      'zufällig oder endgültig.',
  // Setup color swatches, read out by screen readers (RealmPalette.setupChoiceNames).
  'game.color.red': 'Rot',
  'game.color.orange': 'Orange',
  'game.color.amber': 'Gelb',
  'game.color.brown': 'Braun',
  'game.color.pink': 'Pink',
  'game.color.purple': 'Lila',
  'game.color.deepPurple': 'Violett',
  'game.color.indigo': 'Indigo',
  'game.color.blue': 'Blau',
  'game.color.cyan': 'Türkis',
  'game.color.slate': 'Schiefergrau',
  'game.color.wine': 'Weinrot',
  'game.colorTaken': '{color}, schon vergeben',
};

const Map<String, String> gameEn = {
  // --- game_screen.dart ---
  'game.loadFailed': 'Could not load the game: {error}',
  'game.saveFailed':
      'Could not save the game. Play goes on; check the free storage.',
  'game.selectTroopFirstEnemy':
      'Select one of your troops first, then tap the enemy army to attack it!',
  'game.selectTroopFirst': 'Select one of your troops first!',
  'game.dangerouslyLow': 'dangerously low',
  'game.popularityDangerLow': 'Popularity dangerously low!',
  'game.uprisingRisk': 'If you end a turn below {limit}, you lose your realm!',
  'game.leaveGameQuestion': 'Leave the game?',
  'game.leaveGameOnlineBody':
      'The game continues on the server. You can return at any time.',
  'game.leaveGameLocalBody':
      'The game saves at the end of a turn. You lose everything you did '
      'this turn.',
  'game.leaveGame': 'Leave game',
  'game.annoRealm': 'Anno {year} — {realm}',
  'game.anno': 'Anno {year}',
  'game.nearTown': 'near {town}',
  'game.warnUprising':
      'Popularity {pop} · below {limit} you lose the realm at the end of the turn',
  'game.warnHunger': 'Hunger · {n} grain {n|field|fields} short',
  'game.warnHungerArmy': 'Hunger · too many soldiers',
  'game.warnDebt': 'Treasury in debt · {t} T',
  'game.talerAmount': '{n} T',
  'game.hudOpenRealm': 'Open my realm',
  'game.menu': 'Menu',
  'game.menuToSeat': 'To the royal seat',
  'game.menuMyRealm': 'My realm',
  'game.movesLeft': '{n} {n|move|moves} left',
  'game.centerOnSeat': 'Center the map on your royal seat',
  'game.warTitle': 'War!',
  'game.warBriefingClassic':
      '{attacker} has declared war on you!\n\nSelect a troop, then a target '
      'on the map. Whoever reaches the enemy royal seat (the flag) wins the '
      'whole realm.',
  'game.warBriefing':
      '{attacker} has declared war on you!\n\nSelect a troop, then a target '
      'on the map. Hold the enemy royal seat (the flag) for a full round to '
      'win.',
  'game.toArms': 'To arms!',
  'game.defeatTail':
      'No human dynasty holds power any longer. Your reign is history.',
  'game.defeatInternalStrife':
      'A popular uprising has dethroned your dynasty (popularity below 20).',
  'game.defeatBankruptcy':
      'Your realm went bankrupt and fell to a new ruling house.',
  'game.defeatSuccessionCrisis':
      'A succession crisis has put your realm under computer control.',
  'game.defeatRealmInherited':
      'Upon your ruler\'s death, your realm passed by inheritance to a '
      'foreign ruling house.',
  'game.defeatRulerCaptured':
      'Your ruler was captured in war and the realm conquered.',
  'game.defeatRealmOverrun': 'Your realm was completely overrun in war.',
  'game.defeatDynastyExtinct': 'Your dynasty has died out.',
  'game.drawBody':
      'All dynasties have died out. The land remains without a master.',
  'game.victoryBody': '{realm} is the sole ruler of the whole land!',
  'game.backToMainMenu': 'Back to the main menu',
  // --- tile_sheet.dart ---
  'game.buyShip': 'Buy ship',
  'game.noMovesLeft': 'You have no moves left!',
  'game.notEnoughTaler': 'You do not have enough Taler!',
  'game.claimTile': 'Claim this tile',
  'game.claimTileCost': '1 move',
  'game.buyShipHint':
      'The ship drops anchor here in the harbor. Tap it afterwards to steer '
      'it',
  'game.steerShip': 'Steer ship',
  'game.steerShipHintClassic':
      '1 move per water tile. If the target is a free land tile, the ship '
      'claims it',
  'game.steerShipHint':
      '1 move per water tile. If the target is a free land tile, the ship '
      'founds a village there',
  'game.steerShipPickHint':
      'Steer ship: tap a water tile (1 move per tile). A free land tile will '
      'be colonized',
  'game.colonizeClassic': 'Colonize: claim the tile',
  'game.colonizeHintClassic': 'The ship is used up',
  'game.colonize': 'Colonize: found a village',
  'game.colonizeHint': 'The ship is used up, the settlers remain',
  'game.troopTileTitle': '"{name}" — {men} men',
  'game.troopTileSubtitle': 'Info, redeploy & edit',
  'game.spiedArmyTitle': 'Espionage: army of {realm}',
  'game.spiedArmySubtitle': '~{men} men ({troopClass}) — as of Anno {year}',
  'game.terrainPlain': 'Plain',
  'game.terrainMountain': 'Mountain',
  'game.terrainWater': 'Water',
  'game.devastatedUntil': ' (devastated until Anno {year})',
  'game.tileHeaderTrailing': '{treasury} T\n{moves} {moves|move|moves} left',
  'game.noActionHere': 'No action is possible here',
  'game.freeTile': 'Free tile ({terrain})',
  'game.emptyTile': 'Empty tile ({terrain})',
  'game.townPopulation': 'Population: {pop}',
  'game.townQuarters': 'Quarters: {garrison} of {cap} in use',
  'game.missingTaler': '{amount} T short',
  'game.noMovesShort': 'No moves left',
  'game.hafenNeedsLand': 'A harbor must border your land',
  'game.notBordering': 'This tile does not border your land',
  'game.foreignTile': 'This tile belongs to {realm}',
  'game.hafenCoastHint': 'Build harbors on the water tile next to it',
  // Field-cultivation box select (long-press a tile, then drag the frame;
  // releasing opens the batch-build sheet).
  'game.fieldSheetTitle': '{count} {count|tile|tiles} selected',
  'game.shipsWaterOnly':
      'Ships sail only on water or colonize a free land tile!',
  'game.notReachableBySea': 'This tile cannot be reached by sea!',
  'game.voyageCostsMoves':
      'The voyage and founding the village cost {moves} moves. You do not '
      'have that many left!',
  'game.askTownName': 'What shall your village be called?',
  'game.ok': 'OK',
  // --- turn_report.dart ---
  'game.popularityTierRevolt': 'Your land stands on the brink of revolution!!!',
  'game.popularityTierUprisings': 'There are minor uprisings in your land!!!',
  'game.popularityTierUnpopular': 'You are not exactly well liked.',
  'game.popularityTierAverage': 'Average',
  'game.popularityTierDecent': 'Not exactly low',
  'game.popularityTierHigh': 'Very high',
  'game.popularityTierVeryHigh': 'Unbelievably high',
  'game.yourTurnGreeting': '{ruler}, it is your turn!',
  'game.officeKaiser': 'Kaiser',
  'game.officeKaiserin': 'Empress',
  'game.officeSultan': 'Sultan',
  'game.officeSultanin': 'Sultana',
  'game.officeElector': 'Elector',
  'game.officeElectress': 'Electress',
  'game.rulerElector': '{ruler}, {office}',
  'game.taxesLine': 'Taxes: +{tax} T',
  'game.harborIncomeSuffix': ' — harbors: +{income} T',
  'game.taxPopularityLine': 'Tax rate {rate}%: {pop} popularity',
  'game.kaiserPotLine':
      'Crown treasure: {amount} T await. Use "Plunder the state coffers" in '
      'the Dynasty menu!',
  'game.sultanPotLine':
      'The Sultan\'s treasure: {amount} T await. Use "Plunder the state '
      'coffers" in the Dynasty menu!',
  'game.tributeWagesLine': 'Tribute: −{tribute} T — wages: −{wages} T',
  'game.tributeLine': 'Tribute: −{tribute} T',
  'game.wagesLine': 'Wages: −{wages} T',
  'game.vsLastYear': ' ({delta} on last year)',
  'game.populationLine': 'Population: {population} inhabitants',
  'game.foodShortLine':
      'There is food for only {fed} of {need} people ({percent}%)!',
  'game.shipsReturnedLine':
      'Trade ships back: {returned} T on a {invested} T stake ({diff} T)',
  'game.titlePromotedLine': 'New title: {title}',
  'game.foodMissingOne':
      'You are short of about 1 field. Build a grain field or a pasture!',
  'game.foodMissingMany':
      'You are short of about {n} fields. Build grain fields and pastures!',
  'game.foodTooManySoldiers':
      'Too many of your people are soldiers and missing from the harvest!',
  'game.foodTaxLoss': 'Hunger: {tax} T less in taxes',
  'game.foodPopularityLoss': 'Hunger: popularity {pop}',
  'game.famineLine': 'Famine: {loss} {loss|soldier deserts|soldiers desert}!',
  'game.movesLeftQuestion': 'End the round?',
  'game.movesLeftOne':
      'You still have {moves} move left to build with. Unused moves '
      'expire at the end of the round.',
  'game.movesLeftMany':
      'You still have {moves} moves left to build with. Unused moves '
      'expire at the end of the round.',
  'game.movesLeftBuild': 'Keep building',
  'game.buildsThisRoundOne': 'You can build on {moves} tile this round.',
  'game.buildsThisRoundMany': 'You can build on {moves} tiles this round.',
  'game.continueButton': 'Continue',
  // --- empire_card.dart ---
  'game.male': 'Male',
  'game.female': 'Female',
  'game.landLabel': 'Realm',
  'game.random': 'Random',
  'game.landTaken': '{name} (taken)',
  'game.firstVillage': 'First village',
  'game.colorLabel': 'Realm color',
  'game.colorAuto': 'Automatic',
  // --- action feedback (state/action_feedback.dart) ---
  'game.fbTownFounded': '{building} {name} founded',
  'game.fbBuilt': '{building} built',
  'game.fbBuiltMany': '{n}× {building} built',
  'game.fbGrainSold': 'Sold {n} grain',
  'game.fbCattleSold': 'Sold {n} cattle',
  'game.fbRecruited': 'Unit "{name}" raised',
  'game.fbSoeldnerHired': 'Söldner hired',
  'game.fbMoneySent': 'Sent {amount} T to {realm}',
  'game.fbShipsSent': 'Put {amount} T into trade ships',
  'game.favouriteLine': 'Share of the tribute: +{amount} T',
  'game.fbFavourites': 'Shares of the tribute set',
  'game.fbTributeCollected': 'Tribute collected',
  'game.fbCapitalRelocated': 'Royal seat moved',
  'game.fbTaxRate': 'Tax rate now {rate} %',
  'game.fbReinforced': 'Unit reinforced',
  'game.undone': 'Undone: {what}',
  'game.undoneGeneric': 'Last action undone',
  'game.undoNothing': 'Nothing to undo this turn yet',
  'game.undoIrreversible':
      'You can\'t undo the last action. Its outcome was random or final.',
  'game.color.red': 'Red',
  'game.color.orange': 'Orange',
  'game.color.amber': 'Yellow',
  'game.color.brown': 'Brown',
  'game.color.pink': 'Pink',
  'game.color.purple': 'Purple',
  'game.color.deepPurple': 'Violet',
  'game.color.indigo': 'Indigo',
  'game.color.blue': 'Blue',
  'game.color.cyan': 'Turquoise',
  'game.color.slate': 'Slate grey',
  'game.color.wine': 'Wine red',
  'game.colorTaken': '{color}, already taken',
};
