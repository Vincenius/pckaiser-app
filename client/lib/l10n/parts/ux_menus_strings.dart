/// String-table part for the action menus, sheets and family tree (redesign 2026-12-04) — merged into the app-wide table in
/// `l10n/strings.dart`. `{name}`-style placeholders are filled by
/// `tr(key, params)`.
const Map<String, String> uxMenusDe = {
  // --- Sheet frame & rows ---
  'uxm.close': 'Schließen',
  'uxm.confirm': 'Bestätigen',
  'uxm.taler': '{n} T',
  'uxm.missing': 'Es fehlen {amount} T',
  'uxm.final': 'Endgültig',
  'uxm.upTo': 'bis {amount} T',
  'uxm.maxAmount': 'max. {amount} T',
  'uxm.ofCap': '{n} / {cap}',
  'uxm.playerName': 'Spieler: {name}',
  // --- Amount sheet ---
  'uxm.chooseAmount': 'Menge wählen',
  'uxm.costOf': 'kostet {cost} T von {treasury} T',
  'uxm.gainAfter': 'bringt {gain} T · Kasse danach {after} T',
  'uxm.newStrength': 'Stärke danach: {strength}',
  'uxm.newStrengthFrom': 'Stärke: {from} → {strength}',
  'uxm.newQuality': 'Qualität: {from} → {to}',
  // --- Handel ---
  'uxm.groupIncome': 'Einnahmen',
  'uxm.groupMarket': 'Markt',
  'uxm.groupRealms': 'Andere Reiche',
  'uxm.surplus': 'Überschuss {surplus}',
  'uxm.unitPrice': 'Kurs {price} T je Einheit',
  'uxm.soldThisTurn': 'Diesen Zug schon verkauft',
  'uxm.noSurplus': 'Kein Überschuss',
  'uxm.investSubtitle':
      '{n} {n|Hafen|Häfen} · Ertrag kommt in der nächsten Runde',
  'uxm.investedThisTurn': 'Diesen Zug schon investiert',
  'uxm.needHarbor': 'Du brauchst einen Hafen',
  'uxm.emptyTreasury': 'Deine Kasse ist leer',
  'uxm.sendMoneyPick': 'Geld schicken an …',
  'uxm.sendMoneyTitle': 'Geld an {realm} schicken',
  'uxm.sendMoneySummary': '{amount} T → {recipient}',
  'uxm.mergeTitle': 'Mit {realm} zusammenlegen',
  'uxm.mergeConfirm': 'Endgültig zusammenlegen',
  // --- Militär ---
  'uxm.groupRecruit': 'Truppen bilden',
  'uxm.groupWar': 'Krieg',
  'uxm.groupActions': 'Aktionen',
  'uxm.recruitFrom': 'ab {cost} T pro Mann',
  'uxm.recruitFromLevy': 'ab {cost} T pro Mann · dieses Jahr noch {levy}',
  'uxm.freeQuarters': '{n} frei',
  'uxm.noQuarters': 'Keine freien Quartiere',
  'uxm.fieldCamp': 'Feldlager',
  'uxm.noTroops':
      'Noch keine Truppen. Was du aushebst oder anwirbst, steht hier.',
  'uxm.perMan': '{cost} T/Mann',
  'uxm.perManPlus': '{cost} T/Mann +{extra} T',
  'uxm.troopHead': '{men} Mann · {cls}{tag} · Stärke {strength} · {place}',
  'uxm.drillDetail': 'Qualität {from} → {to}',
  'uxm.rename': 'Umbenennen',
  'uxm.disbandConfirm': 'Endgültig auflösen',
  'uxm.transferTroopTitle': 'Truppe übergeben',
  'uxm.transferTroopConfirm': 'Übergeben',
  // --- Spionage ---
  'uxm.groupMissions': 'Aufträge',
  'uxm.groupDefense': 'Abwehr',
  'uxm.assassinTitle': 'Attentat auf {name}',
  'uxm.assassinBody':
      'Herrscher von {realm}. Ob es gelingt, erfährst du in einem der '
      'nächsten Züge.',
  'uxm.assassinSummary': '{n} Attentäter · {cost} T',
  'uxm.assassinConfirm': 'Attentäter entsenden',
  'uxm.nothingKnownOf': 'Über {realms} weißt du nichts. Schicke Spione.',
  'uxm.nothingKnownCount': 'Über {n} Reiche weißt du nichts. Schicke Spione.',
  'uxm.intelHint':
      'Von fremden Reichen siehst du nur Größe und Titel. Mehr erfährst du '
      'über Spione.',
  'uxm.intelAsOf': 'Stand Anno {year}',
  'uxm.intelEstimate': '~ = geschätzt, die Spione zählen ungenau.',
  'uxm.intelUnits': 'Truppen',
  'uxm.intelUnitsValue': '{n} (auf der Karte)',
  'uxm.intelNone': 'keine',
  'uxm.intelTreasury': 'Schatzkammer',
  'uxm.intelGrain': 'Korn',
  'uxm.intelCattle': 'Vieh',
  'uxm.intelPopulation': 'Einwohner',
  'uxm.intelArmy': 'Armee',
  'uxm.intelMen': '{n} Mann',
  'uxm.intelGuards': 'Spionageabwehr',
  // --- Dynastie ---
  'uxm.groupHouse': 'Haus & Titel',
  'uxm.potEmpty': 'Der Schatz ist leer',
  'uxm.religionPopularity': '−{pop} Beliebtheit',
  'uxm.religionTitle': 'Religion wechseln: {religion}',
  'uxm.electorsTitle': 'Kaiser und Kurfürsten',
  'uxm.electorSeats': 'Kurfürsten ({n} von {cap})',
  'uxm.chipYou': 'Du',
  'uxm.nameOfRealm': '{name} ({realm})',
  'uxm.throneEmpty': 'Der Thron ist leer',
  'uxm.negotiationKaiser': 'Kaiserwahl Anno {year}: {a} gegen {b}.',
  'uxm.negotiationSultan': 'Sultanswahl Anno {year}: {a} gegen {b}.',
  'uxm.negotiationYou':
      'Du stehst zur Wahl. Geld, Felder und Truppen, die du Wählern bis '
      'dahin gibst, zählen als Bestechung.',
  'uxm.depositionRunning': 'Die Kurfürsten stimmen über seine Absetzung ab.',
  'uxm.favourites': 'Günstlinge',
  'uxm.favouritesEdit': 'Günstlinge wählen',
  'uxm.favouritesEditSubtitle': 'Anteile am Tribut vergeben',
  'uxm.favouritesNone': 'Der Kaiser behält den ganzen Tribut',
  'uxm.favouritesIntro':
      'Günstlinge bekommen jedes Jahr einen Teil des Tributs, solange du '
      'Kaiser bist. Alle sehen die Anteile.',
  'uxm.favouritesWhen': 'Gilt ab Anno {from}, erste Zahlung Anno {paid}.',
  'uxm.favouritesKeep': 'Du behältst {percent} %',
  'uxm.favouritesKeepTaler': 'Du behältst {percent} %, etwa {n} T im Jahr',
  'uxm.favouriteShare': '{percent} %',
  'uxm.favouriteShareTaler': '{percent} % · etwa {n} T',
  'uxm.favouriteShareChange': '{before} % → {percent} %',
  'uxm.favouriteFrom': 'neuer Anteil ab Anno {year}',
  'uxm.favouriteReceived': 'In {years} Jahren bekommen: {n} T',
  'uxm.favouriteElectors': 'Kurfürsten',
  'uxm.otherRealms': 'Andere Reiche',
  'uxm.favouritesSave': 'Festlegen',
  'uxm.landfrieden': 'Landfrieden',
  'uxm.landfriedenNone': 'Zurzeit gilt kein Landfrieden.',
  'uxm.landfriedenAhead': 'Landfrieden ab Anno {from}, bis Ende Anno {until}.',
  'uxm.landfriedenNow':
      'Landfrieden bis Ende Anno {until}. Wer unter Christen Krieg beginnt, '
      'zahlt Beliebtheit wie für zwei Kriege und kann geächtet werden.',
  'uxm.landfriedenProclaim': 'Landfrieden ausrufen',
  'uxm.landfriedenProclaimSubtitle':
      '{years} Jahre, −{pop} Beliebtheit pro Jahr',
  'uxm.landfriedenConfirm':
      'Von Anno {from} bis Ende Anno {until} zahlt jeder Christ, der einen '
      'Christen angreift, Beliebtheit wie für zwei Kriege. Du darfst ihn '
      'ächten.\n\n'
      'Du zahlst {pop} Beliebtheit pro Jahr und kannst den Landfrieden nicht '
      'zurücknehmen. Brichst du ihn selbst, endet er, und die Kurfürsten '
      'dürfen sofort deine Absetzung beantragen.\n\n'
      'Der nächste ist erst ab Anno {next} möglich.',
  'uxm.outlawUntil': 'Geächtet bis Ende Anno {year}',
  'uxm.demandDeposition': 'Absetzung beantragen',
  'uxm.demandDepositionSubtitle': 'Die Kurfürsten stimmen ab',
  'uxm.depositionIntro':
      'Mehr Ja als Nein, und Kaiser {name} verliert die Krone. Du stimmst '
      'mit Ja. Scheitert es, ist erst in {years} Jahren wieder ein Antrag '
      'möglich.',
  'uxm.depositionNoTargets':
      'Es gibt keinen weiteren Kurfürsten, den du bestechen kannst.',
  'uxm.demandConfirm': 'Bestechen und beantragen',
  'uxm.demandConfirmNoGifts': 'Ohne Bestechung beantragen',
  'uxm.demandSent': 'Antrag gestellt. Es fehlen noch Stimmen',
  'uxm.chipHeir': 'Erbe',
  'uxm.chipMarriageable': 'heiratsfähig',
  // --- Info ---
  'uxm.myRealm': 'Mein Reich',
  'uxm.groupLookUp': 'Nachschlagen',
  'uxm.foodStore': 'Vorrat Korn / Vieh',
  'uxm.army': 'Armee',
  'uxm.fields': 'Kornfelder / Weiden',
  'uxm.fieldsDevastated': '({n} verwüstet)',
  'uxm.weariness': 'Kriegsmüdigkeit {n}',
  'uxm.wearinessEffect':
      'Beliebtheit erholt sich nur bis {max}. Niedrige Steuern helfen nicht. '
      'Sinkt um 1 nach {years} Friedensjahren in Folge.',
  'uxm.eventFeedSubtitle': 'Was in deinem Reich und im Land geschah',
  'uxm.settlementsSubtitle': 'Antippen springt zur Siedlung',
  'uxm.noSettlements':
      'Noch keine Siedlung. Dörfer, die du gründest, stehen hier.',
  'uxm.dynastiesBySize': 'Reiche nach Größe',
  // --- Chronicle filters ---
  'uxm.filterRelevant': 'Wichtig',
  'uxm.filterMine': 'Mein Reich',
  'uxm.filterWars': 'Kriege',
  'uxm.filterDynasty': 'Dynastie',
  'uxm.filterWorld': 'Welt',
  'uxm.filterAll': 'Alle',
  'uxm.feedEmptyRelevant':
      'Noch nichts Wichtiges. Hier steht, was dein Reich betrifft.',
  'uxm.feedEmptyMine':
      'Hier stehen deine eigenen Taten: Bauten, Verkäufe, Truppen.',
  'uxm.feedEmptyWars':
      'Noch kein Krieg. Hier stehen Kriegserklärungen, Schlachten und '
      'Frieden.',
  'uxm.feedEmptyDynasty': 'Hier stehen Hochzeiten, Geburten und Todesfälle.',
  'uxm.feedEmptyWorld':
      'Hier stehen Kaiserwahlen, Seuchen und andere '
      'Ereignisse im ganzen Land.',
  'uxm.feedEmptyAll':
      'Noch keine Ereignisse. Sie erscheinen ab der ersten '
      'Runde.',
  // --- Tile sheet ---
  'uxm.tileHead': '{owner} · Feld {coords}',
  'uxm.noOwner': 'Herrenlos',
  'uxm.oneMove': '1 Zug',
  'uxm.moves': '{n} {n|Zug|Züge}',
  'uxm.groupBuild': 'Bauen',
  'uxm.groupHere': 'Hier',
  'uxm.demolishTitle': '{building} abreißen',
  'uxm.demolishBody': 'Kostet {cost} T. Das Feld ist danach leer.',
  'uxm.demolish': 'Abreißen',
  'uxm.foundVillage': 'Dorf gründen',
  // --- Family tree ---
  'uxm.toMe': 'Zu mir',
};

const Map<String, String> uxMenusEn = {
  // --- Sheet frame & rows ---
  'uxm.close': 'Close',
  'uxm.confirm': 'Confirm',
  'uxm.taler': '{n} T',
  'uxm.missing': '{amount} T short',
  'uxm.final': 'Final',
  'uxm.upTo': 'up to {amount} T',
  'uxm.maxAmount': 'max. {amount} T',
  'uxm.ofCap': '{n} / {cap}',
  'uxm.playerName': 'Player: {name}',
  // --- Amount sheet ---
  'uxm.chooseAmount': 'Choose amount',
  'uxm.costOf': 'costs {cost} T of {treasury} T',
  'uxm.gainAfter': 'brings {gain} T · treasury then {after} T',
  'uxm.newStrength': 'Strength then: {strength}',
  'uxm.newStrengthFrom': 'Strength: {from} → {strength}',
  'uxm.newQuality': 'Quality: {from} → {to}',
  // --- Commerce ---
  'uxm.groupIncome': 'Income',
  'uxm.groupMarket': 'Market',
  'uxm.groupRealms': 'Other realms',
  'uxm.surplus': 'Surplus {surplus}',
  'uxm.unitPrice': 'Price {price} T per unit',
  'uxm.soldThisTurn': 'Already sold this turn',
  'uxm.noSurplus': 'No surplus',
  'uxm.investSubtitle': '{n} {n|harbor|harbors} · returns come next round',
  'uxm.investedThisTurn': 'Already invested this turn',
  'uxm.needHarbor': 'You need a harbor',
  'uxm.emptyTreasury': 'Your treasury is empty',
  'uxm.sendMoneyPick': 'Send money to …',
  'uxm.sendMoneyTitle': 'Send money to {realm}',
  'uxm.sendMoneySummary': '{amount} T → {recipient}',
  'uxm.mergeTitle': 'Merge with {realm}',
  'uxm.mergeConfirm': 'Merge for good',
  // --- Military ---
  'uxm.groupRecruit': 'Raise troops',
  'uxm.groupWar': 'War',
  'uxm.groupActions': 'Actions',
  'uxm.recruitFrom': 'from {cost} T per man',
  'uxm.recruitFromLevy': 'from {cost} T per man · {levy} left this year',
  'uxm.freeQuarters': '{n} free',
  'uxm.noQuarters': 'No free quarters',
  'uxm.fieldCamp': 'Field camp',
  'uxm.noTroops': 'No troops yet. Units you raise or hire appear here.',
  'uxm.perMan': '{cost} T/man',
  'uxm.perManPlus': '{cost} T/man +{extra} T',
  'uxm.troopHead': '{men} men · {cls}{tag} · strength {strength} · {place}',
  'uxm.drillDetail': 'Quality {from} → {to}',
  'uxm.rename': 'Rename',
  'uxm.disbandConfirm': 'Disband for good',
  'uxm.transferTroopTitle': 'Hand over troop',
  'uxm.transferTroopConfirm': 'Hand over',
  // --- Espionage ---
  'uxm.groupMissions': 'Missions',
  'uxm.groupDefense': 'Defense',
  'uxm.assassinTitle': 'Assassination of {name}',
  'uxm.assassinBody':
      'Ruler of {realm}. You learn in one of the next turns whether it '
      'worked.',
  'uxm.assassinSummary': '{n} {n|assassin|assassins} · {cost} T',
  'uxm.assassinConfirm': 'Send assassins',
  'uxm.nothingKnownOf': 'You know nothing about {realms}. Send spies.',
  'uxm.nothingKnownCount': 'You know nothing about {n} realms. Send spies.',
  'uxm.intelHint':
      'Of foreign realms you only see size and title. Spies tell you more.',
  'uxm.intelAsOf': 'As of {year}',
  'uxm.intelEstimate': '~ = estimate, spies do not count exactly.',
  'uxm.intelUnits': 'Troops',
  'uxm.intelUnitsValue': '{n} (on the map)',
  'uxm.intelNone': 'none',
  'uxm.intelTreasury': 'Treasury',
  'uxm.intelGrain': 'Grain',
  'uxm.intelCattle': 'Cattle',
  'uxm.intelPopulation': 'Population',
  'uxm.intelArmy': 'Army',
  'uxm.intelMen': '{n} men',
  'uxm.intelGuards': 'Counter-espionage',
  // --- Dynasty ---
  'uxm.groupHouse': 'House & title',
  'uxm.potEmpty': 'The treasure is empty',
  'uxm.religionPopularity': '−{pop} popularity',
  'uxm.religionTitle': 'Change religion: {religion}',
  'uxm.electorsTitle': 'Kaiser and Electors',
  'uxm.electorSeats': 'Electors ({n} of {cap})',
  'uxm.chipYou': 'You',
  'uxm.nameOfRealm': '{name} ({realm})',
  'uxm.throneEmpty': 'The throne is empty',
  'uxm.negotiationKaiser': 'Kaiser election in Anno {year}: {a} against {b}.',
  'uxm.negotiationSultan': 'Sultan election in Anno {year}: {a} against {b}.',
  'uxm.negotiationYou':
      'You are running. Money, tiles and troops you give to voters until '
      'then count as bribes.',
  'uxm.depositionRunning': 'The Electors are voting on his deposition.',
  'uxm.favourites': 'Favorites',
  'uxm.favouritesEdit': 'Choose favorites',
  'uxm.favouritesEditSubtitle': 'Grant shares of the tribute',
  'uxm.favouritesNone': 'The Kaiser keeps the whole tribute',
  'uxm.favouritesIntro':
      'Favorites get part of the tribute every year for as long as you are '
      'Kaiser. Everyone sees the shares.',
  'uxm.favouritesWhen':
      'Applies from Anno {from}, first payment in Anno {paid}.',
  'uxm.favouritesKeep': 'You keep {percent}%',
  'uxm.favouritesKeepTaler': 'You keep {percent}%, about {n} T a year',
  'uxm.favouriteShare': '{percent}%',
  'uxm.favouriteShareTaler': '{percent}% · about {n} T',
  'uxm.favouriteShareChange': '{before}% → {percent}%',
  'uxm.favouriteFrom': 'new share from Anno {year}',
  'uxm.favouriteReceived': 'Received in {years} years: {n} T',
  'uxm.favouriteElectors': 'Electors',
  'uxm.otherRealms': 'Other realms',
  'uxm.favouritesSave': 'Confirm',
  'uxm.landfrieden': 'Imperial Peace',
  'uxm.landfriedenNone': 'There is no Imperial Peace at the moment.',
  'uxm.landfriedenAhead':
      'Imperial Peace from Anno {from} until the end of Anno {until}.',
  'uxm.landfriedenNow':
      'Imperial Peace until the end of Anno {until}. Whoever starts a war '
      'among Christians pays popularity as if for two wars and can be '
      'outlawed.',
  'uxm.landfriedenProclaim': 'Proclaim Imperial Peace',
  'uxm.landfriedenProclaimSubtitle': '{years} years, −{pop} popularity a year',
  'uxm.landfriedenConfirm':
      'From Anno {from} until the end of Anno {until} every Christian who '
      'attacks a Christian pays popularity as if for two wars. You may outlaw '
      'them.\n\n'
      'You pay {pop} popularity a year and cannot take the peace back. If you '
      'break it yourself, it ends and the Electors may demand your deposition '
      'at once.\n\n'
      'The next one is not possible before Anno {next}.',
  'uxm.outlawUntil': 'Outlawed until the end of Anno {year}',
  'uxm.demandDeposition': 'Demand deposition',
  'uxm.demandDepositionSubtitle': 'The Electors vote on it',
  'uxm.depositionIntro':
      'More yes than no votes, and Kaiser {name} loses the crown. You vote '
      'yes. If it fails, no one can demand it again for {years} years.',
  'uxm.depositionNoTargets': 'There is no other Elector you can bribe.',
  'uxm.demandConfirm': 'Bribe and demand',
  'uxm.demandConfirmNoGifts': 'Demand without bribes',
  'uxm.demandSent': 'Demand made. Some votes are still missing',
  'uxm.chipHeir': 'Heir',
  'uxm.chipMarriageable': 'can marry',
  // --- Info ---
  'uxm.myRealm': 'My realm',
  'uxm.groupLookUp': 'Look up',
  'uxm.foodStore': 'Stored grain / cattle',
  'uxm.army': 'Army',
  'uxm.fields': 'Grain fields / Pastures',
  'uxm.fieldsDevastated': '({n} devastated)',
  'uxm.weariness': 'War weariness {n}',
  'uxm.wearinessEffect':
      'Popularity only recovers up to {max}. Low taxes do not help. '
      'Drops by 1 after {years} years of peace in a row.',
  'uxm.eventFeedSubtitle': 'What happened in your realm and the land',
  'uxm.settlementsSubtitle': 'Tap to jump to a settlement',
  'uxm.noSettlements': 'No settlement yet. Villages you found appear here.',
  'uxm.dynastiesBySize': 'Realms by size',
  // --- Chronicle filters ---
  'uxm.filterRelevant': 'Important',
  'uxm.filterMine': 'My realm',
  'uxm.filterWars': 'Wars',
  'uxm.filterDynasty': 'Dynasty',
  'uxm.filterWorld': 'World',
  'uxm.filterAll': 'All',
  'uxm.feedEmptyRelevant':
      'Nothing important yet. What concerns your realm appears here.',
  'uxm.feedEmptyMine': 'Your own deeds appear here: buildings, sales, troops.',
  'uxm.feedEmptyWars':
      'No war yet. Declarations, battles and peace appear here.',
  'uxm.feedEmptyDynasty': 'Weddings, births and deaths appear here.',
  'uxm.feedEmptyWorld':
      'Imperial elections, plagues and other events across the land appear '
      'here.',
  'uxm.feedEmptyAll': 'No events yet. They appear from the first round on.',
  // --- Tile sheet ---
  'uxm.tileHead': '{owner} · tile {coords}',
  'uxm.noOwner': 'Unclaimed',
  'uxm.oneMove': '1 move',
  'uxm.moves': '{n} {n|move|moves}',
  'uxm.groupBuild': 'Build',
  'uxm.groupHere': 'Here',
  'uxm.demolishTitle': 'Demolish {building}',
  'uxm.demolishBody': 'Costs {cost} T. The tile is empty afterwards.',
  'uxm.demolish': 'Demolish',
  'uxm.foundVillage': 'Found village',
  // --- Family tree ---
  'uxm.toMe': 'To me',
};
