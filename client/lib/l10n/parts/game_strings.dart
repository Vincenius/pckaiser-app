/// String-table part for the "game" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `game.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> gameDe = {
  // --- game_screen.dart ---
  'game.loadFailed': 'Spiel konnte nicht geladen werden: {error}',
  'game.selectTroopFirstEnemy':
      'Wähle zuerst eine deiner Truppen, dann tippe die feindliche Armee an, '
      'um sie anzugreifen !',
  'game.selectTroopFirst': 'Wähle zuerst eine deiner Truppen !',
  'game.dangerouslyLow': 'gefährlich niedrig',
  'game.popularityDangerLow': 'Beliebtheit gefährlich niedrig!',
  'game.uprisingRisk': 'Beendest du einen Zug unter {limit}, verlierst du dein Reich !',
  'game.leaveGameQuestion': 'Spiel verlassen?',
  'game.leaveGameOnlineBody':
      'Die Partie läuft auf dem Server weiter. Du kannst jederzeit '
      'zurückkehren.',
  'game.leaveGameLocalBody': 'Der letzte abgeschlossene Zug ist gespeichert.',
  'game.leaveGame': 'Spiel verlassen',
  'game.annoRealm': 'Anno {year} — {realm}',
  'game.anno': 'Anno {year}',
  'game.warTitle': 'Krieg !',
  'game.warBriefingClassic':
      '{attacker} ist mit Armeen in dein Land eingefallen !\n\nTippe eine '
      'deiner Truppen an (Schild auf farbigem Wappen) und dann ein Ziel auf '
      'der Karte: feindliche Armeen werden angegriffen. Einmal pro Runde '
      'kannst du auf feindlichem Boden plündern.\n\nErreicht eine Armee den '
      'gegnerischen Königssitz (Fahne), gehört dem Sieger das ganze Reich. '
      'Einigt ihr euch auf Frieden oder kommt der Winter, entscheiden die '
      'Punkte über die Beute.',
  'game.warBriefing':
      '{attacker} ist mit Armeen in dein Land eingefallen !\n\nTippe eine '
      'deiner Truppen an (Schild auf farbigem Wappen) und dann ein Ziel auf '
      'der Karte: feindliche Armeen werden angegriffen. Einmal pro Runde '
      'kannst du auf feindlichem Boden plündern.\n\nDer Krieg endet, wenn '
      'beide Seiten Frieden wünschen (ohne Gebietsänderungen), spätestens im '
      'Winter, oder wenn eine Armee den gegnerischen Königssitz (Fahne) über '
      'eine volle Runde hält: ihr Herrscher wird gefangen genommen, und der '
      'Sieger wählt, welche Felder er übernimmt.',
  'game.toArms': 'Zu den Waffen !',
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
  'game.noMovesLeft': 'Du hast keine Züge mehr !',
  'game.notEnoughTaler': 'Du hast nicht genügend Taler !',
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
  'game.tileHeaderTrailing': '{treasury} T\nnoch {moves} Züge',
  'game.noActionHere': 'Hier ist keine Aktion möglich',
  // Field-cultivation box select (long-press a tile, then drag the frame;
  // releasing opens the batch-build sheet).
  'game.fieldSheetTitle': '{count} Felder ausgewählt',
  'game.shipsWaterOnly':
      'Schiffe fahren nur auf dem Wasser oder kolonisieren ein freies '
      'Landfeld !',
  'game.notReachableBySea': 'Dieses Feld ist über See nicht erreichbar !',
  'game.voyageCostsMoves':
      'Fahrt und Dorfgründung kosten {moves} Züge. So viele hast du nicht '
      'mehr !',
  'game.askTownName': 'Wie soll dein Dorf heißen?',
  'game.ok': 'OK',
  // --- turn_report.dart ---
  'game.popularityTierRevolt':
      'Ihr Land steht am Rande einer Revolution !!!',
  'game.popularityTierUprisings':
      'In ihrem Land gibt es kleinere Aufstände !!!',
  'game.popularityTierUnpopular': 'Sie sind nicht gerade sehr beliebt.',
  'game.popularityTierAverage': 'Durchschnittlich',
  'game.popularityTierDecent': 'Nicht gerade niedrig',
  'game.popularityTierHigh': 'Sehr hoch',
  'game.popularityTierVeryHigh': 'Unglaublich hoch',
  'game.popularityMorale':
      'Das Volk steht hinter dir: +{attack} % Angriff, '
      '+{defence} % Verteidigung im Kampf.',
  'game.yourTurnGreeting': '{title} {name}, Ihr seid am Zug !',
  'game.taxesLine': 'Steuern: +{tax} T',
  'game.harborIncomeSuffix': ' — Häfen: +{income} T',
  'game.taxPopularityLine': 'Steuersatz {rate} %: {pop} Beliebtheit',
  'game.kaiserPotLine':
      'Kronschatz: {amount} T warten. Nutze „Staatskasse plündern" im '
      'Dynastie-Menü !',
  'game.sultanPotLine':
      'Sultansschatz: {amount} T warten. Nutze „Staatskasse plündern" im '
      'Dynastie-Menü !',
  'game.tributeWagesLine': 'Tribut: −{tribute} T — Sold: −{wages} T',
  'game.populationLine': 'Bevölkerung: {population} Einwohner',
  'game.foodShortLine':
      'Nahrung reicht nur für {fed} von {need} Leuten ({percent} %) !',
  'game.foodOkLine':
      'Nahrung reicht für alle ({stock} für {need} Leute).',
  'game.foodMissingOne':
      'Es fehlt etwa 1 Feld. Baue ein Kornfeld oder eine Weide !',
  'game.foodMissingMany':
      'Es fehlen etwa {n} Felder. Baue Kornfelder und Weiden !',
  'game.foodBadHarvest':
      'In einem normalen Jahr reichen deine Felder. Lege mehr Vorrat an.',
  'game.foodTooManySoldiers':
      'Zu viele Leute sind Soldaten, sie fehlen bei der Ernte !',
  'game.foodTaxLoss': 'Hunger: {tax} T weniger Steuern',
  'game.foodPopularityLoss': 'Hunger: Beliebtheit {pop}',
  'game.famineLine': 'Hungersnot: {loss} Soldaten desertieren !',
  'game.movesLeftQuestion': 'Zug beenden?',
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
  'game.leaveGameLocalBody': 'The last completed turn is saved.',
  'game.leaveGame': 'Leave game',
  'game.annoRealm': 'Anno {year} — {realm}',
  'game.anno': 'Anno {year}',
  'game.warTitle': 'War!',
  'game.warBriefingClassic':
      '{attacker} has invaded your land with armies!\n\nTap one of your '
      'troops (a shield on a colored crest), then a target on the map: enemy '
      'armies will be attacked. Once per round you may plunder on enemy '
      'soil.\n\nAn army that reaches the enemy royal seat (the flag) wins '
      'the whole realm. If both sides agree on peace or winter comes, the '
      'score decides the spoils.',
  'game.warBriefing':
      '{attacker} has invaded your land with armies!\n\nTap one of your '
      'troops (a shield on a colored crest), then a target on the map: enemy '
      'armies will be attacked. Once per round you may plunder on enemy '
      'soil.\n\nThe war ends when both sides desire peace (with no change of '
      'territory), at the latest in winter, or when an army holds the enemy '
      'royal seat (the flag) for a full round: its ruler is taken captive, '
      'and the victor chooses which tiles to take.',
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
  'game.tileHeaderTrailing': '{treasury} T\n{moves} moves left',
  'game.noActionHere': 'No action is possible here',
  // Field-cultivation box select (long-press a tile, then drag the frame;
  // releasing opens the batch-build sheet).
  'game.fieldSheetTitle': '{count} tiles selected',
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
  'game.populationLine': 'Population: {population} inhabitants',
  'game.foodShortLine':
      'There is food for only {fed} of {need} people ({percent}%)!',
  'game.foodOkLine':
      'There is food for everyone ({stock} for {need} people).',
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
  'game.famineLine': 'Famine: {loss} soldiers desert!',
  'game.movesLeftQuestion': 'End the turn?',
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
};
