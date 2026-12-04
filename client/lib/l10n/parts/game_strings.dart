/// String-table part for the "game" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `game.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> gameDe = {
  // --- game_screen.dart ---
  'game.loadFailed': 'Spiel konnte nicht geladen werden: {error}',
  'game.selectTroopFirstEnemy':
      'Wähle zuerst eine deiner Truppen, dann tippe die feindliche Armee an, '
      'um sie anzugreifen\u00A0!',
  'game.selectTroopFirst': 'Wähle zuerst eine deiner Truppen\u00A0!',
  'game.dangerouslyLow': 'gefährlich niedrig',
  'game.popularityDangerLow': 'Beliebtheit gefährlich niedrig!',
  'game.uprisingRisk': 'Beendest du einen Zug unter {limit}, verlierst du dein Reich\u00A0!',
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
  'game.talerAmount': '{n} T',
  'game.hudYearInfo': 'Jede Runde ist ein Jahr.',
  'game.hudTreasuryInfo':
      'Deine Taler (T). Damit bezahlst du Bauten, Truppen und Handel.',
  'game.hudMovesInfo':
      'Bauen und Erweitern kostet je einen Zug. Das Spiel würfelt deine '
      'Züge jede Runde neu aus.',
  'game.hudPopularityInfo':
      'Hohe Beliebtheit bringt mehr Züge. Sinkt sie zu tief, kannst du '
      'dein Reich verlieren.',
  'game.hudOpenInfo': 'Alle Werte (Mein Reich)',
  'game.centerOnSeat': 'Karte auf deinen Königssitz zentrieren',
  'game.zoomIn': 'Hineinzoomen',
  'game.zoomOut': 'Herauszoomen',
  'game.wholeMap': 'Ganze Karte',
  'game.warTitle': 'Krieg\u00A0!',
  'game.warBriefingClassic':
      '{attacker} hat dir den Krieg erklärt!\n\nTippe eine '
      'deiner Truppen an (Schild auf farbigem Wappen) und dann ein Ziel auf '
      'der Karte: feindliche Armeen werden angegriffen. Einmal pro Runde '
      'kannst du auf feindlichem Boden plündern.\n\nErreicht eine Armee den '
      'gegnerischen Königssitz (Fahne), gehört dem Sieger das ganze Reich. '
      'Einigt ihr euch auf Frieden oder kommt der Winter, entscheiden die '
      'Punkte über die Beute.',
  'game.warBriefing':
      '{attacker} hat dir den Krieg erklärt!\n\nTippe eine '
      'deiner Truppen an (Schild auf farbigem Wappen) und dann ein Ziel auf '
      'der Karte: feindliche Armeen werden angegriffen. Einmal pro Runde '
      'kannst du auf feindlichem Boden plündern.\n\nDer Krieg endet, wenn '
      'beide Seiten Frieden wünschen (ohne Gebietsänderungen), spätestens im '
      'Winter, oder wenn eine Armee den gegnerischen Königssitz (Fahne) über '
      'eine volle Runde hält: dann wird der Herrscher gefangen genommen. '
      'Besetzt der Sieger in diesem Moment auch jede Stadt, Burg und jeden '
      'Palast des Reichs, bekommt er das ganze Reich. Sonst wählt er Felder '
      'im Wert seiner Punkte. Ist das Reich sehr klein, darf er alles '
      'nehmen.',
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
  'game.victoryBody':
      '{realm} ist der alleinige Herrscher des ganzen Landes!',
  'game.backToMainMenu': 'Zurück zum Hauptmenü',
  // --- tile_sheet.dart ---
  'game.buyShip': 'Schiff kaufen',
  'game.noMovesLeft': 'Du hast keine Züge mehr\u00A0!',
  'game.notEnoughTaler': 'Du hast nicht genügend Taler\u00A0!',
  'game.claimTile':
      'Feld beanspruchen',
  'game.claimTileCost':
      '1 Zug',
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
  'game.nextTownStage': '{building} ab {pop}',
  'game.effectFood': 'Nahrung für ca. {people} Leute',
  'game.effectVillage': '+{min}–{max} Einwohner, zahlt Steuern',
  'game.effectBurg': 'Ansehen und Schutz, kann Königssitz werden',
  'game.effectPalast': 'Viel Ansehen und Schutz, kann Königssitz werden',
  'game.effectHafen': 'Bringt Taler, hier kaufst du Schiffe',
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
  'game.popularityMorale':
      'Das Volk steht hinter dir: +{attack} % Angriff, '
      '+{defence} % Verteidigung im Kampf.',
  'game.yourTurnGreeting': '{title} {name}, Ihr seid am Zug\u00A0!',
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
  'game.populationChange': ' ({delta} zum Vorjahr, davon {growth} Wachstum)',
  'game.foodShortLine':
      'Nahrung reicht nur für {fed} von {need} Leuten ({percent} %)\u00A0!',
  'game.foodOkLine':
      'Nahrung reicht für alle: {stock} für {need} Leute (vor dem '
      'Zuwachs), {left} bleiben im Vorrat.',
  'game.shipsReturnedLine':
      'Handelsschiffe zurück: {returned} T bei {invested} T Einsatz '
      '({diff} T)',
  'game.titlePromotedLine': 'Neuer Titel: {title}',
  'game.foodMissingOne':
      'Es fehlt etwa 1 Feld. Baue ein Kornfeld oder eine Weide\u00A0!',
  'game.foodMissingMany':
      'Es fehlen etwa {n} Felder. Baue Kornfelder und Weiden\u00A0!',
  'game.foodBadHarvest':
      'In einem normalen Jahr reichen deine Felder. Lege mehr Vorrat an.',
  'game.foodTooManySoldiers':
      'Zu viele Leute sind Soldaten, sie fehlen bei der Ernte\u00A0!',
  'game.foodTaxLoss': 'Hunger: {tax} T weniger Steuern',
  'game.foodPopularityLoss': 'Hunger: Beliebtheit {pop}',
  'game.famineLine': 'Hungersnot: {loss} {loss|Soldat desertiert|Soldaten desertieren}\u00A0!',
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
  'game.talerAmount': '{n} T',
  'game.hudYearInfo': 'Each round is one year.',
  'game.hudTreasuryInfo':
      'Your Taler (T). You pay for buildings, troops and trade with them.',
  'game.hudMovesInfo':
      'Building and expanding cost one move each. The game rerolls your '
      'moves every round.',
  'game.hudPopularityInfo':
      'High popularity brings more moves. If it drops too low, you can '
      'lose your realm.',
  'game.hudOpenInfo': 'All stats (My realm)',
  'game.centerOnSeat': 'Center the map on your royal seat',
  'game.zoomIn': 'Zoom in',
  'game.zoomOut': 'Zoom out',
  'game.wholeMap': 'Whole map',
  'game.warTitle': 'War!',
  'game.warBriefingClassic':
      '{attacker} has declared war on you!\n\nTap one of your '
      'troops (a shield on a colored crest), then a target on the map: enemy '
      'armies will be attacked. Once per round you may plunder on enemy '
      'soil.\n\nAn army that reaches the enemy royal seat (the flag) wins '
      'the whole realm. If both sides agree on peace or winter comes, the '
      'score decides the spoils.',
  'game.warBriefing':
      '{attacker} has declared war on you!\n\nTap one of your '
      'troops (a shield on a colored crest), then a target on the map: enemy '
      'armies will be attacked. Once per round you may plunder on enemy '
      'soil.\n\nThe war ends when both sides desire peace (with no change of '
      'territory), at the latest in winter, or when an army holds the enemy '
      'royal seat (the flag) for a full round: its ruler is taken captive. '
      'If the victor also occupies every town, castle and palace of the '
      'realm at that moment, they win the whole realm. Otherwise they pick '
      'tiles worth their score. If the realm is very small, they may take '
      'all of it.',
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
  'game.claimTile':
      'Claim this tile',
  'game.claimTileCost':
      '1 move',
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
  'game.nextTownStage': '{building} at {pop}',
  'game.effectFood': 'Feeds about {people} people',
  'game.effectVillage': '+{min}–{max} inhabitants, pays taxes',
  'game.effectBurg': 'Prestige and defence, can be your royal seat',
  'game.effectPalast': 'Lots of prestige and defence, can be your royal seat',
  'game.effectHafen': 'Earns Taler, lets you buy ships',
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
  'game.popularityTierRevolt':
      'Your land stands on the brink of revolution!!!',
  'game.popularityTierUprisings':
      'There are minor uprisings in your land!!!',
  'game.popularityTierUnpopular': 'You are not exactly well liked.',
  'game.popularityTierAverage': 'Average',
  'game.popularityTierDecent': 'Not exactly low',
  'game.popularityTierHigh': 'Very high',
  'game.popularityTierVeryHigh': 'Unbelievably high',
  'game.popularityMorale':
      'The people are behind you: +{attack}% attack, '
      '+{defence}% defence in battle.',
  'game.yourTurnGreeting': '{title} {name}, it is your turn!',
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
  'game.populationChange': ' ({delta} on last year, {growth} from growth)',
  'game.foodShortLine':
      'There is food for only {fed} of {need} people ({percent}%)!',
  'game.foodOkLine':
      'There is food for everyone: {stock} for {need} people (before '
      'growth), {left} left in store.',
  'game.shipsReturnedLine':
      'Trade ships back: {returned} T on a {invested} T stake ({diff} T)',
  'game.titlePromotedLine': 'New title: {title}',
  'game.foodMissingOne':
      'You are short of about 1 field. Build a grain field or a pasture!',
  'game.foodMissingMany':
      'You are short of about {n} fields. Build grain fields and pastures!',
  'game.foodBadHarvest':
      'In a normal year your fields are enough. Keep more food in store.',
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
