/// String-table part for the "events" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `ev.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`.
const Map<String, String> eventsDe = {
  // ---- Feed UI (filters, headers, buttons) ----
  'ev.filterRelevant': 'Wichtig',
  'ev.filterMine': 'Mein Reich',
  'ev.filterWars': 'Kriege',
  'ev.filterDynasty': 'Dynastie',
  'ev.filterWorld': 'Welt',
  'ev.filterAll': 'Alles',
  'ev.noEvents': 'Keine Ereignisse.',
  'ev.anno': 'Anno {year}',
  'ev.continue': 'Weiter',
  'ev.ok': 'OK',
  'ev.recapOwn': 'Dein Reich',
  'ev.recapWorld': 'Aus aller Welt',
  'ev.recapPlayers': 'Mitspieler',
  'ev.recapOtherHouses': 'Hochzeiten und Geburten',

  // ---- Office nouns (identical in both languages, inserted as {office}) ----
  'ev.officeKaiser': 'Kaiser',
  'ev.officeSultan': 'Sultan',

  // ---- Event lines ----
  'ev.turnUpkeep':
      '{realm}: Steuern {tax} T, Ernte '
      '{grainYield}/{livestockYield}, Sold {wages} T',
  'ev.tileClaimed': '{realm} beansprucht ein Feld ({place})',
  'ev.shipBought': '{realm} kauft ein Schiff ({place})',
  'ev.shipColonized': '{realm} kolonisiert per Schiff ein Feld ({place})',
  'ev.buildingBuilt': '{realm} baut: {place}',
  'ev.townFounded': '{realm} gründet {name}',
  'ev.townPromotedMarket':
      'Dem Ort {name} ({realm}) wurde das Marktrecht verliehen',
  'ev.townPromotedTown':
      'Dem Ort {name} ({realm}) wurde das Stadtrecht verliehen',
  'ev.townDied': '{name} ({realm}) ist verlassen',
  'ev.goodsSold': '{realm} verkauft {amount} für {proceeds} T',
  'ev.shipsSent': '{realm} sendet Handelsschiffe aus, Einsatz {invested} T',
  'ev.shipsReturned':
      '{realm}: Handelsschiffe kehren zurück, Erlös {returned} T (Einsatz '
      '{invested} T)',
  'ev.moneySent': '{realm} schickt {amount} T an {target}',
  'ev.capitalRelocated': '{realm} verlegt den Königssitz nach {place}',
  'ev.capitalReseated':
      '{realm} bestimmt nach dem Verlust einen neuen Königssitz: {place}',
  'ev.capitalLost':
      '{realm} hat den Königssitz verloren und darf gratis einen neuen '
      'wählen',
  'ev.wedding': '{a} von {realm} heiratet {b}',
  'ev.spouseOf': '{name} ({realm})',
  'ev.spouseCommoner': '{name} (bürgerlich)',
  'ev.marriageRejectedInvalid':
      '{realm}: die Heirat ist nicht mehr möglich '
      '(einer der Partner ist inzwischen gebunden)\u00A0!',
  'ev.marriageRejected': '{realm}: der Heiratsantrag wurde abgelehnt\u00A0!',
  'ev.marriageRejectedNamed':
      'Heiratsantrag von {proposer} ({from}) an {target} ({to}) abgelehnt',
  'ev.marriageRejectedCommoner':
      '{realm}: bürgerlicher Heiratsantrag von {proposer} abgelehnt',
  'ev.divorce': 'Die Ehe von {a} und {b} wird geschieden (Religion)',
  'ev.parents': '{a} und {b}',
  'ev.birth': '{realm}: {child} ist geboren, Kind von {parent}',
  'ev.birthSon': '{realm}: {child} ist geboren, Sohn von {parent}',
  'ev.birthDaughter': '{realm}: {child} ist geboren, Tochter von {parent}',
  'ev.birthTwins':
      '{realm}: die Zwillinge {child} und {twin} sind geboren, Kinder von '
      '{parent}',
  'ev.personDied':
      '{name} von {realm} ist im Alter von {age} Jahren verstorben ({cause})',
  'ev.succession': '{realm}: Die Weisen erwählen {heir} zum Erben',
  'ev.titlePromoted': '{realm}: neuer Titel {title}',
  'ev.troopsRecruited': '{realm} bildet {men} Rekruten aus',
  'ev.soeldnerHired': '{realm} wirbt {men} Söldner an',
  'ev.troopsTransferred': '{realm} überträgt {men} Soldaten an {target}',
  'ev.troopsReceived': '{realm} erhält {men} Soldaten von {source} ({name})',
  'ev.troopsReturned': '{men} Soldaten ({name}) kommen aus {target} zurück',
  'ev.troopsDeclined':
      '{target} lehnt dein Geschenk ab: {men} Soldaten ({name}) kommen zurück',
  'ev.fieldCampBrokenUp':
      '{realm}: {men} Mann ohne Quartier gehen nach dem Krieg nach Hause',
  'ev.warDeclared': '{realm} erklärt {target} den Krieg!',
  'ev.battle':
      'Schlacht: {attackerUnit} (−{attackerLosses}) '
      'vs {defenderUnit} (−{defenderLosses})',
  'ev.rulerCaptured': '{realm} nimmt den Herrscher von {loser} gefangen!',
  'ev.capitalHeld': '{realm} besetzt den Königssitz von {loser}\u00A0!',
  'ev.warWonConquered':
      '{realm} gewinnt den Krieg und übernimmt das gesamte Reich von '
      '{loser}\u00A0!',
  'ev.warWon': '{realm} gewinnt den Krieg gegen {loser}',
  'ev.warDraw': 'Der Krieg endet unentschieden',
  'ev.peaceAgreed': 'Friedensschluss: der Krieg endet ohne Gebietsänderungen',
  'ev.winterEndsWar':
      'Der Krieg musste wegen des hereinbrechenden Winters beendet werden',
  'ev.warNewsTitle': 'Kriegsnachrichten',
  'ev.warDrawBetween': 'Der Krieg zwischen {a} und {b} endet unentschieden',
  'ev.peaceAgreedBetween':
      '{a} und {b} schließen Frieden. Kein Feld wechselt den Besitzer',
  'ev.winterEndsWarBetween':
      'Der Winter beendet den Krieg zwischen {a} und {b}',
  'ev.peaceWish': '{realm} wünscht ein Ende des Krieges',
  'ev.peaceDeclined': '{realm} lehnt Frieden ab, der Krieg geht weiter',
  'ev.tileConquered': '{realm} erobert {place} von {from}',
  'ev.plunder': '{realm} plündert {place}, Opfer: {victim}',
  'ev.claimPaidOut': '{realm} erhält {amount} T Kriegsentschädigung von {from}',
  'ev.realmOverrun': '{realm} hat sein gesamtes Land verloren\u00A0!',
  'ev.humansDefeated':
      'Keine menschliche Dynastie hält mehr die Macht. Das Spiel ist aus',
  'ev.playerLeft':
      '{realm}: der Spieler hat die Partie verlassen. Der Computer übernimmt',
  'ev.playerKicked':
      '{realm}: der Spieler wurde wegen Inaktivität ersetzt. Der Computer '
      'übernimmt',
  'ev.forcedMarriage': '{victor} erzwingt die Heirat mit {spouse}',
  'ev.forcedAbdication': '{name} muss abdanken\u00A0!',
  'ev.execution': '{name} wird hingerichtet\u00A0!!!',
  'ev.realmsMerged': '{realm} übernimmt {source}',
  'ev.realmTransferred': '{source} übergibt sein Reich an {realm}',
  'ev.tileTransferred': '{from} übergibt {place} an {realm}',
  'ev.crowned': '{name} von {realm} wird {office}',
  'ev.electionStartedKaiser': 'Kaiserwahl: die Wahl beginnt',
  'ev.electionStartedSultan': 'Sultanswahl: die Wahl beginnt',
  'ev.electionTie':
      'Die Wahl endet mit Stimmengleichstand{votes}: der Thron bleibt ein '
      'Jahr leer, dann wird neu gewählt',
  'ev.interregnum': 'Interregnum: der Thron bleibt unbesetzt',
  'ev.bribeReceived':
      '{name} hat dir {amount} T zugesteckt, damit du für ihn stimmst',
  'ev.tributeCollectedSultan':
      '{realm} plündert den Sultansschatz: +{amount} T',
  'ev.tributeCollectedKaiser': '{realm} plündert den Kronschatz: +{amount} T',
  'ev.electionAheadKaiser':
      'Kaiserwahl Anno {year}: {a} ({aRealm}) gegen {b} ({bRealm}). Bis '
      'dahin wird verhandelt',
  'ev.electionAheadSultan':
      'Sultanswahl Anno {year}: {a} ({aRealm}) gegen {b} ({bRealm}). Bis '
      'dahin wird verhandelt',
  'ev.bribeReceivedDepose':
      '{name} hat dir {amount} T zugesteckt, damit du den Kaiser absetzt',
  'ev.bribeReceivedKeep':
      '{name} hat dir {amount} T zugesteckt, damit du zum Kaiser hältst',
  'ev.landfriedenProclaimed':
      'Kaiser {name} ruft den Landfrieden aus: Anno {from} bis {until}',
  'ev.landfriedenEnded': 'Der Landfrieden ist vorbei',
  'ev.landfriedenBroken':
      '{name} ({realm}) bricht den Landfrieden und greift {target} an',
  'ev.landfriedenBrokenKaiser':
      'Kaiser {name} bricht seinen Landfrieden und greift {target} an. Der '
      'Landfrieden endet, die Kurfürsten dürfen sofort seine Absetzung '
      'beantragen',
  'ev.outlawed':
      'Kaiser {name} ächtet {realm} bis Ende Anno {until}. Ein Angriff darauf '
      'kostet keine Beliebtheit',
  'ev.breachPardoned':
      'Kaiser {name} begnadigt {realm} für den Bruch des Landfriedens',
  'ev.dramaOutlawedTitle': 'Du bist geächtet\u00A0!',
  'ev.dramaOutlawedBody':
      'Kaiser {name} ächtet dich bis Ende Anno {until}. Bis dahin darf dich '
      'jeder angreifen, ohne Beliebtheit zu verlieren. Verliert er die Krone, endet '
      'die Acht.',
  'ev.favouritesSet':
      'Kaiser {name} vergibt ab nächstem Jahr Anteile am Tribut: {shares}',
  'ev.favouritesCleared':
      'Kaiser {name} behält ab nächstem Jahr den ganzen Tribut',
  'ev.favouriteShare': '{realm} {percent} %',
  'ev.favouritePaid': 'Dein Anteil am Tribut von Kaiser {name}: +{amount} T',
  'ev.depositionDemanded':
      '{name} ({realm}) will Kaiser {kaiser} absetzen. Die Kurfürsten '
      'stimmen ab',
  'ev.depositionFailed': 'Kaiser {name} bleibt im Amt',
  'ev.kaiserDeposed': 'Die Kurfürsten setzen Kaiser {name} ({realm}) ab',
  'ev.dramaDeposedYouTitle': 'Du bist abgesetzt\u00A0!',
  'ev.dramaDeposedYouBody':
      'Die Kurfürsten nehmen {name} die Krone. Dein Reich behältst du, bei '
      'der nächsten Wahl darfst du nicht antreten.',
  'ev.dramaDeposedOtherTitle': 'Der Kaiser ist abgesetzt\u00A0!',
  'ev.dramaDeposedOtherBody':
      'Die Kurfürsten nehmen {name} von {realm} die Krone.',
  'ev.newKurfuerst': '{name} ({realm}) wird Kurfürst',
  'ev.kurfuerstStripped': '{name} verliert die Kurfürstenwürde',
  'ev.officeHolderDied': 'Der Amtsinhaber ist verstorben',
  'ev.assassination':
      '{victim} von {realm} wird hinterhältig ermordet\u00A0!!!',
  'ev.assassinationSucceeded':
      'Deine Attentäter haben {victim} in {target} ermordet',
  'ev.assassinationFailed':
      'Anschlag auf {victim} vereitelt. Auftraggeber: {sponsor}',
  'ev.assassinsDispatched':
      '{realm} entsendet {agents} Attentäter nach {target}',
  'ev.intelGathered': '{realm}: Spionagebericht über {target} liegt vor',
  'ev.missionFailedCaught':
      'Spione in {target} gefangengenommen. Einer gesteht unter Folter, aus '
      '{realm} geschickt worden zu sein\u00A0!!!',
  'ev.missionFailed': '{realm}: Spionagemission in {target} gescheitert',
  'ev.religionChanged': '{realm} wechselt die Religion',
  'ev.religionChangedPopularity':
      '{realm} wechselt die Religion (−{popularityLost} Beliebtheit)',
  'ev.dynastyConverted': '{realm}: die Dynastie konvertiert',
  'ev.dynastyExtinct': '{realm}: die Dynastie ist erloschen',
  'ev.dynastyExtinctNewHouse':
      '{realm}: die Dynastie ist erloschen, {newRuler} gründet ein neues Haus',
  'ev.dynastyExtinctNewHouseHuman':
      '{realm}: die Dynastie ist erloschen, {newRuler} gründet ein neues '
      'Haus. Der Spieler verliert die Kontrolle über das Reich\u00A0!',
  'ev.realmInherited': 'Durch Erbfolge fällt {realms} an {heir} von {realm}',
  'ev.islamicSuccessionCrisis':
      '{realm}: Erbfolgekrise, {heir} setzt sich durch',
  'ev.islamicSuccessionCrisisHuman':
      '{realm}: Erbfolgekrise, {heir} setzt sich durch; der Spieler verliert '
      'die Kontrolle über das Reich\u00A0!',
  'ev.internalStrife': '{realm}: Umsturz, {newRuler} ergreift die Macht',
  'ev.peasantRevolt':
      '{realm}: Bauernaufstand. {men} Soldaten desertieren, {people} '
      'Einwohner kommen um, {taler} T werden geplündert',
  'ev.internalStrifeHuman':
      '{realm}: Umsturz, {newRuler} ergreift die Macht; der Spieler '
      'verliert die Kontrolle über das Reich\u00A0!',
  'ev.seatLost':
      'Durch Erbfolge fällt {realm} an ein fremdes Herrscherhaus. Der '
      'Spieler verliert die Kontrolle über das Reich\u00A0!',
  'ev.seatLostHeir':
      'Durch Erbfolge fällt {realm} an ein fremdes Herrscherhaus ({heir}). '
      'Der Spieler verliert die Kontrolle über das Reich\u00A0!',
  'ev.bankruptcy': '{realm} ist bankrott ({debt} T Schulden)\u00A0!',
  'ev.bankruptcyHuman':
      '{realm} ist bankrott ({debt} T Schulden)\u00A0! '
      'Der Spieler verliert das Reich an ein neues Herrscherhaus\u00A0!',
  'ev.debtWarning':
      '{realm} steckt tief in Schulden ({debt} T). Noch {turnsLeft} Züge bis '
      'zum Staatsbankrott\u00A0!',
  'ev.debtWarningOne':
      '{realm} steckt tief in Schulden ({debt} T). Noch {turnsLeft} Zug bis '
      'zum Staatsbankrott\u00A0!',
  'ev.merchantFounder': 'Der Kaufmann {name} gründet eine neue Dynastie',
  'ev.totalExtinction': 'Alle Dynastien sind erloschen. Das Land verfällt',
  'ev.earthquake': 'Ein verheerendes Erdbeben verwüstet das Reich',
  'ev.disease': 'Die {name} geht um!',
  'ev.reformation': 'Die Reformation! ',
  'ev.ottomanInvasion':
      'Die Osmanen erreichen {realm}: Das Reich tritt zum Islam über, die '
      'Janitscharen ({men} Mann) beziehen den Königssitz!',
  'ev.janissariesDisbanded':
      'Die Janitscharen von {realm} lösen sich auf. Einem neuen Herrn dienen '
      'sie nicht.',
  'ev.buildingDemolished': '{realm} reißt ab: {place}',
  'ev.gameWon': '{realm} ist der alleinige Herrscher des ganzen Landes!',
  'ev.gameDraw': 'Alle Dynastien sind erloschen. Das Land bleibt herrenlos',

  // ---- Drama popups ----
  'ev.dramaAssassinationTitle': 'Attentat\u00A0!!!',
  'ev.dramaAssassinationBody':
      '{victim} wurde von gedungenen Mördern ermordet\u00A0!',
  'ev.dramaAssassinationSucceededTitle': 'Attentat erfolgreich\u00A0!',
  'ev.dramaAssassinationSucceededBody':
      'Deine Attentäter haben {victim} in {target} ermordet. Niemand ahnt, '
      'wer den Auftrag gab.',
  'ev.dramaAssassinationFoiledTitle': 'Attentat vereitelt\u00A0!',
  'ev.dramaAssassinationFoiledBody':
      'Ein Anschlag auf {victim} ist fehlgeschlagen\u00A0!',
  'ev.dramaAssassinationFoiledBodyCaught':
      'Ein Anschlag auf {victim} ist fehlgeschlagen\u00A0!\n'
      'Die gefassten Attentäter gestehen unter Folter: '
      'der Auftrag kam aus {sponsor}\u00A0!',
  'ev.dramaAssassinationFailedTitle': 'Anschlag fehlgeschlagen',
  'ev.dramaAssassinationFailedBody':
      'Deine Attentäter haben {victim} nicht erwischt.',
  'ev.dramaAssassinationFailedBodyCaught':
      'Deine Attentäter haben {victim} nicht erwischt und wurden gefasst\u00A0! '
      'Dein Auftrag ist nun bekannt\u00A0!',
  'ev.dramaCrownedYouTitle': 'Du bist {office}\u00A0!',
  'ev.dramaCrownedYouBody': '{name} wird zum {office} gekrönt\u00A0!',
  'ev.dramaCrownedYouBodyAcclaimed':
      '{name} wird ohne Gegenstimme zum {office} gekrönt\u00A0!',
  'ev.votesTie': ' ({n}:{n})',
  'ev.votesSuffix': ' ({for}:{against} Stimmen)',
  'ev.votesLine': 'Stimmen: {for} zu {against}',
  'ev.dramaProposalAcceptedTitle': 'Antrag angenommen',
  'ev.dramaProposalAcceptedBody':
      '{b} nimmt den Antrag an. {a} und {b} sind verheiratet.',
  'ev.dramaProposalRejectedTitle': 'Antrag abgelehnt',
  'ev.dramaProposalRejectedBody':
      '{target} ({realm}) lehnt den Antrag von {proposer} ab.',
  'ev.dramaCrownedOtherTitle': 'Ein neuer {office}\u00A0!',
  'ev.dramaCrownedOtherBody':
      '{name} von {realm} wird zum {office} gekrönt\u00A0!',
  'ev.dramaCrownedOtherBodyAcclaimed':
      '{name} von {realm} wird ohne Gegenstimme zum {office} gekrönt\u00A0!',
  'ev.dramaInheritanceTitle': 'Erbschaft\u00A0!',
  'ev.dramaInheritanceBody':
      'Nach dem Tod von {deceased} fällt {realms} durch Erbfolge an {heir}. '
      'Das Reich gehört nun deinem Haus, du führst es ab sofort mit\u00A0!',
  'ev.dramaRealmLostTitle': 'Reich verloren\u00A0!',
  'ev.dramaRealmOverrunYouBody':
      'Dein Reich wurde im Krieg vollständig überrannt. Du hast all dein '
      'Land verloren\u00A0!',
  'ev.dramaRealmFallenTitle': 'Ein Reich ist gefallen\u00A0!',
  'ev.dramaRealmOverrunOtherBody':
      '{realm} wurde im Krieg vollständig überrannt '
      'und hat sein gesamtes Land verloren\u00A0!',
  'ev.dramaRulerCapturedTitle': 'Herrscher gefangen\u00A0!',
  'ev.dramaRulerCapturedBody':
      '{realm} nimmt den Herrscher von {loser} gefangen\u00A0!',
  'ev.dramaRulerCapturedBodyNamed':
      '{realm} nimmt den Herrscher von {loser} ({ruler}) gefangen\u00A0!',
  'ev.dramaInternalStrifeYouBody':
      'Umsturz in {realm}: die Zustimmung deines Volkes ist unter 20 '
      'gefallen. {newRuler} ergreift die Macht\u00A0! Du hast die Kontrolle über '
      'das Reich verloren; der Computer regiert es fortan.',
  'ev.dramaInternalStrifeTitle': 'Umsturz\u00A0!',
  'ev.dramaInternalStrifeOtherBody':
      '{realm}: die Zustimmung fiel unter 20. {newRuler} entthront den '
      'Spieler und ergreift die Macht\u00A0!',
  'ev.dramaPeasantRevoltTitle': 'Bauernaufstand\u00A0!',
  'ev.dramaPeasantRevoltBody':
      'Die Zustimmung deines Volkes ist unter 20 gefallen. Die Bauern '
      'erheben sich\u00A0! {men} Soldaten desertieren, {people} Einwohner kommen '
      'um, {taler} T werden geplündert. Der Aufstand verebbt, doch solange '
      'du Krieg führst oder dein Volk hungert, erheben sie sich wieder.',
  'ev.dramaBankruptcyYouBody':
      'Dein Reich {realm} ist bankrott ({debt} T Schulden). Die Gläubiger '
      'übergeben es einem neuen Herrscherhaus. Du hast die Kontrolle über '
      'das Reich verloren.',
  'ev.dramaBankruptcyTitle': 'Staatsbankrott\u00A0!',
  'ev.dramaBankruptcyOtherBody':
      '{realm} ist bankrott ({debt} T Schulden). Der Spieler verliert das '
      'Reich an ein neues Herrscherhaus\u00A0!',
  'ev.dramaIslamicCrisisYouBody':
      'Erbfolgekrise in {realm}: {heir} kann als Frau kein muslimisches '
      'Reich führen. Das Reich fällt unter Computer-Kontrolle. Du hast die '
      'Kontrolle verloren.',
  'ev.dramaIslamicCrisisTitle': 'Erbfolgekrise\u00A0!',
  'ev.dramaIslamicCrisisOtherBody':
      '{realm}: {heir} setzt sich durch. Der Spieler verliert die Kontrolle '
      'über das Reich\u00A0!',
  'ev.dramaSeatLostYouBody':
      'Durch Erbfolge ist {realm} an ein fremdes Herrscherhaus gefallen. Du '
      'hast die Kontrolle über das Reich verloren.',
  'ev.dramaSeatLostYouBodyHeir':
      'Durch Erbfolge ist {realm} an ein fremdes Herrscherhaus gefallen '
      '({heir}). Du hast die Kontrolle über das Reich verloren.',
  'ev.dramaSeatLostOtherTitle': 'Reich durch Erbfolge verloren\u00A0!',
  'ev.dramaSeatLostOtherBody':
      'Durch Erbfolge fällt {realm} an ein fremdes Herrscherhaus. Der '
      'Spieler verliert die Kontrolle über das Reich\u00A0!',
  'ev.dramaSeatLostOtherBodyHeir':
      'Durch Erbfolge fällt {realm} an ein fremdes Herrscherhaus ({heir}). '
      'Der Spieler verliert die Kontrolle über das Reich\u00A0!',
  'ev.dramaPlayerKickedTitle': 'Spieler ersetzt',
  'ev.dramaPlayerKickedBody':
      'Der Spieler von {realm} wurde wegen Inaktivität aus der Partie '
      'entfernt. Der Computer übernimmt das Reich.',
  'ev.dramaDefaultTitle': 'Nachricht',
};

const Map<String, String> eventsEn = {
  // ---- Feed UI (filters, headers, buttons) ----
  'ev.filterRelevant': 'Important',
  'ev.filterMine': 'My realm',
  'ev.filterWars': 'Wars',
  'ev.filterDynasty': 'Dynasty',
  'ev.filterWorld': 'World',
  'ev.filterAll': 'All',
  'ev.noEvents': 'No events.',
  'ev.anno': 'Anno {year}',
  'ev.continue': 'Continue',
  'ev.ok': 'OK',
  'ev.recapOwn': 'Your realm',
  'ev.recapWorld': 'Around the world',
  'ev.recapPlayers': 'Other players',
  'ev.recapOtherHouses': 'Weddings and births',

  // ---- Office nouns (identical in both languages, inserted as {office}) ----
  'ev.officeKaiser': 'Kaiser',
  'ev.officeSultan': 'Sultan',

  // ---- Event lines ----
  'ev.turnUpkeep':
      '{realm}: taxes {tax} T, harvest '
      '{grainYield}/{livestockYield}, wages {wages} T',
  'ev.tileClaimed': '{realm} claims a tile ({place})',
  'ev.shipBought': '{realm} buys a ship ({place})',
  'ev.shipColonized': '{realm} colonizes a tile by ship ({place})',
  'ev.buildingBuilt': '{realm} builds: {place}',
  'ev.townFounded': '{realm} founds {name}',
  'ev.townPromotedMarket': '{name} ({realm}) has been granted market rights',
  'ev.townPromotedTown': '{name} ({realm}) has been granted town rights',
  'ev.townDied': '{name} ({realm}) lies abandoned',
  'ev.goodsSold': '{realm} sells {amount} for {proceeds} T',
  'ev.shipsSent': '{realm} sends out trade ships, stake {invested} T',
  'ev.shipsReturned':
      '{realm}: trade ships return, proceeds {returned} T (stake {invested} '
      'T)',
  'ev.moneySent': '{realm} sends {amount} T to {target}',
  'ev.capitalRelocated': '{realm} moves its royal seat to {place}',
  'ev.capitalReseated':
      '{realm} chooses a new royal seat after the loss: {place}',
  'ev.capitalLost':
      '{realm} has lost its royal seat and may choose a new one for free',
  'ev.wedding': '{a} of {realm} marries {b}',
  'ev.spouseOf': '{name} ({realm})',
  'ev.spouseCommoner': '{name} (commoner)',
  'ev.marriageRejectedInvalid':
      '{realm}: the marriage is no longer possible '
      '(one of the partners is now bound)!',
  'ev.marriageRejected': '{realm}: the marriage proposal was rejected!',
  'ev.marriageRejectedNamed':
      'Marriage proposal from {proposer} ({from}) to {target} ({to}) '
      'rejected',
  'ev.marriageRejectedCommoner':
      "{realm}: {proposer}'s proposal to a commoner was rejected",
  'ev.divorce': 'The marriage of {a} and {b} is dissolved (religion)',
  'ev.parents': '{a} and {b}',
  'ev.birth': '{realm}: {child} is born, child of {parent}',
  'ev.birthSon': '{realm}: {child} is born, son of {parent}',
  'ev.birthDaughter': '{realm}: {child} is born, daughter of {parent}',
  'ev.birthTwins':
      '{realm}: the twins {child} and {twin} are born, children of {parent}',
  'ev.personDied': '{name} of {realm} has died at the age of {age} ({cause})',
  'ev.succession': '{realm}: the elders choose {heir} as heir',
  'ev.titlePromoted': '{realm}: new title {title}',
  'ev.troopsRecruited': '{realm} recruits {men} men',
  'ev.troopsTransferred': '{realm} transfers {men} soldiers to {target}',
  'ev.troopsReceived': '{realm} receives {men} soldiers from {source} ({name})',
  'ev.troopsReturned': '{men} soldiers ({name}) come back from {target}',
  'ev.troopsDeclined':
      '{target} declines your gift: {men} soldiers ({name}) come back',
  'ev.fieldCampBrokenUp':
      '{realm}: {men} men without quarters go home after the war',
  'ev.soeldnerHired': '{realm} hires {men} Söldner',
  'ev.warDeclared': '{realm} declares war on {target}!',
  'ev.battle':
      'Battle: {attackerUnit} (−{attackerLosses}) '
      'vs {defenderUnit} (−{defenderLosses})',
  'ev.rulerCaptured': '{realm} captures the ruler of {loser}!',
  'ev.capitalHeld': '{realm} occupies the royal seat of {loser}!',
  'ev.warWonConquered':
      '{realm} wins the war and takes over the entire realm of {loser}!',
  'ev.warWon': '{realm} wins the war against {loser}',
  'ev.warDraw': 'The war ends in a draw',
  'ev.peaceAgreed': 'Peace is made: the war ends without territorial changes',
  'ev.winterEndsWar': 'The war had to end with the onset of winter',
  'ev.warNewsTitle': 'War news',
  'ev.warDrawBetween': 'The war between {a} and {b} ends in a draw',
  'ev.peaceAgreedBetween': '{a} and {b} make peace. No land changes hands',
  'ev.winterEndsWarBetween': 'Winter ends the war between {a} and {b}',
  'ev.peaceWish': '{realm} wishes for an end to the war',
  'ev.peaceDeclined': '{realm} refuses peace, the war goes on',
  'ev.tileConquered': '{realm} conquers {place} from {from}',
  'ev.plunder': '{realm} plunders {place}, victim: {victim}',
  'ev.claimPaidOut':
      '{realm} receives {amount} T in war reparations from {from}',
  'ev.realmOverrun': '{realm} has lost all of its land!',
  'ev.humansDefeated':
      'No human dynasty holds power any longer. The game is over',
  'ev.playerLeft':
      '{realm}: the player has left the game. The computer takes over',
  'ev.playerKicked':
      '{realm}: the player was replaced for inactivity. The computer takes '
      'over',
  'ev.forcedMarriage': '{victor} forces a marriage with {spouse}',
  'ev.forcedAbdication': '{name} must abdicate!',
  'ev.execution': '{name} is executed!!!',
  'ev.realmsMerged': '{realm} takes over {source}',
  'ev.realmTransferred': '{source} hands its realm over to {realm}',
  'ev.tileTransferred': '{from} transfers {place} to {realm}',
  'ev.crowned': '{name} of {realm} becomes {office}',
  'ev.electionStartedKaiser': 'Kaiser election: the vote begins',
  'ev.electionStartedSultan': 'Sultan election: the vote begins',
  'ev.electionTie':
      'The election ends in a tied vote{votes}: the throne stays empty for a '
      'year, then a new vote is held',
  'ev.interregnum': 'Interregnum: the throne remains vacant',
  'ev.bribeReceived': '{name} slipped you {amount} T to win your vote',
  'ev.tributeCollectedSultan':
      "{realm} plunders the Sultan's treasury: +{amount} T",
  'ev.tributeCollectedKaiser':
      '{realm} plunders the crown treasury: '
      '+{amount} T',
  'ev.electionAheadKaiser':
      'Kaiser election in Anno {year}: {a} ({aRealm}) against {b} '
      '({bRealm}). Until then they negotiate',
  'ev.electionAheadSultan':
      'Sultan election in Anno {year}: {a} ({aRealm}) against {b} '
      '({bRealm}). Until then they negotiate',
  'ev.bribeReceivedDepose':
      '{name} slipped you {amount} T to depose the Kaiser',
  'ev.bribeReceivedKeep':
      '{name} slipped you {amount} T to stand by the Kaiser',
  'ev.landfriedenProclaimed':
      'Kaiser {name} proclaims the Imperial Peace: Anno {from} to {until}',
  'ev.landfriedenEnded': 'The Imperial Peace is over',
  'ev.landfriedenBroken':
      '{name} ({realm}) breaks the Imperial Peace and attacks {target}',
  'ev.landfriedenBrokenKaiser':
      'Kaiser {name} breaks his own Imperial Peace and attacks {target}. The '
      'peace ends, and the Electors may demand his deposition at once',
  'ev.outlawed':
      'Kaiser {name} outlaws {realm} until the end of Anno {until}. Attacking '
      'it costs no popularity',
  'ev.breachPardoned':
      'Kaiser {name} pardons {realm} for breaking the Imperial Peace',
  'ev.dramaOutlawedTitle': 'You are outlawed!',
  'ev.dramaOutlawedBody':
      'Kaiser {name} outlaws you until the end of Anno {until}. Until then '
      'anyone can attack you without losing popularity. If he loses the '
      'crown, the ban ends.',
  'ev.favouritesSet':
      'From next year Kaiser {name} grants shares of the tribute: {shares}',
  'ev.favouritesCleared':
      'From next year Kaiser {name} keeps the whole tribute',
  'ev.favouriteShare': '{realm} {percent}%',
  'ev.favouritePaid':
      'Your share of the tribute from Kaiser {name}: +{amount} T',
  'ev.depositionDemanded':
      '{name} ({realm}) wants to depose Kaiser {kaiser}. The Electors vote',
  'ev.depositionFailed': 'Kaiser {name} stays in office',
  'ev.kaiserDeposed': 'The Electors depose Kaiser {name} ({realm})',
  'ev.dramaDeposedYouTitle': 'You have been deposed!',
  'ev.dramaDeposedYouBody':
      'The Electors take the crown from {name}. You keep your realm but '
      'cannot run in the next election.',
  'ev.dramaDeposedOtherTitle': 'The Kaiser has been deposed!',
  'ev.dramaDeposedOtherBody':
      'The Electors take the crown from {name} of {realm}.',
  'ev.newKurfuerst': '{name} ({realm}) becomes Elector',
  'ev.kurfuerstStripped': '{name} is stripped of the electoral dignity',
  'ev.officeHolderDied': 'The office holder has died',
  'ev.assassination': '{victim} of {realm} is treacherously murdered!!!',
  'ev.assassinationSucceeded':
      'Your assassins have murdered {victim} in {target}',
  'ev.assassinationFailed': 'Attempt on {victim} foiled. Sponsor: {sponsor}',
  'ev.assassinsDispatched': '{realm} dispatches {agents} assassins to {target}',
  'ev.intelGathered': '{realm}: spy report on {target} has arrived',
  'ev.missionFailedCaught':
      'Spies caught in {target}. One confesses under torture to having been '
      'sent from {realm}!!!',
  'ev.missionFailed': '{realm}: spy mission in {target} has failed',
  'ev.religionChanged': '{realm} changes its religion',
  'ev.religionChangedPopularity':
      '{realm} changes its religion (−{popularityLost} popularity)',
  'ev.dynastyConverted': '{realm}: the dynasty converts',
  'ev.dynastyExtinct': '{realm}: the dynasty has died out',
  'ev.dynastyExtinctNewHouse':
      '{realm}: the dynasty has died out, {newRuler} founds a new house',
  'ev.dynastyExtinctNewHouseHuman':
      '{realm}: the dynasty has died out, {newRuler} founds a new house. The '
      'player loses control of the realm!',
  'ev.realmInherited': 'By succession, {realms} falls to {heir} of {realm}',
  'ev.islamicSuccessionCrisis': '{realm}: succession crisis, {heir} prevails',
  'ev.islamicSuccessionCrisisHuman':
      '{realm}: succession crisis, {heir} prevails; the player loses control '
      'of the realm!',
  'ev.internalStrife': '{realm}: popular uprising, {newRuler} seizes power',
  'ev.peasantRevolt':
      '{realm}: peasant revolt. {men} soldiers desert, {people} inhabitants '
      'perish, {taler} T are plundered',
  'ev.internalStrifeHuman':
      '{realm}: popular uprising, {newRuler} seizes power; the player loses '
      'control of the realm!',
  'ev.seatLost':
      'By succession, {realm} falls to a foreign ruling house. The player '
      'loses control of the realm!',
  'ev.seatLostHeir':
      'By succession, {realm} falls to a foreign ruling house ({heir}). The '
      'player loses control of the realm!',
  'ev.bankruptcy': '{realm} is bankrupt ({debt} T of debt)!',
  'ev.bankruptcyHuman':
      '{realm} is bankrupt ({debt} T of debt)! '
      'The player loses the realm to a new ruling house!',
  'ev.debtWarning':
      '{realm} is deep in debt ({debt} T). {turnsLeft} more turns until '
      'state bankruptcy!',
  'ev.debtWarningOne':
      '{realm} is deep in debt ({debt} T). {turnsLeft} more turn until state '
      'bankruptcy!',
  'ev.merchantFounder': 'The merchant {name} founds a new dynasty',
  'ev.totalExtinction': 'All dynasties have died out. The land falls to ruin',
  'ev.earthquake': 'A devastating earthquake ravages the realm',
  'ev.disease': 'The {name} is spreading!',
  'ev.reformation': 'The Reformation!',
  'ev.ottomanInvasion':
      'The Ottomans reach {realm}: the realm converts to Islam, the '
      'Janissaries ({men} men) garrison the royal seat!',
  'ev.janissariesDisbanded':
      'The Janissaries of {realm} disband. They serve no new master.',
  'ev.buildingDemolished': '{realm} demolishes: {place}',
  'ev.gameWon': '{realm} is the sole ruler of the whole land!',
  'ev.gameDraw':
      'All dynasties have died out. The land remains without a master',

  // ---- Drama popups ----
  'ev.dramaAssassinationTitle': 'Assassination!!!',
  'ev.dramaAssassinationBody': '{victim} has been murdered by hired killers!',
  'ev.dramaAssassinationSucceededTitle': 'Assassination successful!',
  'ev.dramaAssassinationSucceededBody':
      'Your assassins have murdered {victim} in {target}. No one suspects '
      'who gave the order.',
  'ev.dramaAssassinationFoiledTitle': 'Assassination foiled!',
  'ev.dramaAssassinationFoiledBody': 'An attempt on {victim} has failed!',
  'ev.dramaAssassinationFoiledBodyCaught':
      'An attempt on {victim} has failed!\n'
      'The captured assassins confess under torture: '
      'the order came from {sponsor}!',
  'ev.dramaAssassinationFailedTitle': 'Attempt failed',
  'ev.dramaAssassinationFailedBody': 'Your assassins did not get to {victim}.',
  'ev.dramaAssassinationFailedBodyCaught':
      'Your assassins did not get to {victim} and were caught! Your order is '
      'now known!',
  'ev.dramaCrownedYouTitle': 'You are {office}!',
  'ev.dramaCrownedYouBody': '{name} is crowned {office}!',
  'ev.dramaCrownedYouBodyAcclaimed':
      '{name} is crowned {office} without a dissenting vote!',
  'ev.votesTie': ' ({n}:{n})',
  'ev.votesSuffix': ' ({for}:{against} votes)',
  'ev.votesLine': 'Votes: {for} to {against}',
  'ev.dramaProposalAcceptedTitle': 'Proposal accepted',
  'ev.dramaProposalAcceptedBody':
      '{b} accepts the proposal. {a} and {b} are married.',
  'ev.dramaProposalRejectedTitle': 'Proposal declined',
  'ev.dramaProposalRejectedBody':
      '{target} ({realm}) declines the proposal from {proposer}.',
  'ev.dramaCrownedOtherTitle': 'A new {office}!',
  'ev.dramaCrownedOtherBody': '{name} of {realm} is crowned {office}!',
  'ev.dramaCrownedOtherBodyAcclaimed':
      '{name} of {realm} is crowned {office} without a dissenting vote!',
  'ev.dramaInheritanceTitle': 'Inheritance!',
  'ev.dramaInheritanceBody':
      'Upon the death of {deceased}, {realms} falls by succession to {heir}. '
      'The realm now belongs to your house, and you rule it from this day on!',
  'ev.dramaRealmLostTitle': 'Realm lost!',
  'ev.dramaRealmOverrunYouBody':
      'Your realm has been completely overrun in the war. You have lost all '
      'your land!',
  'ev.dramaRealmFallenTitle': 'A realm has fallen!',
  'ev.dramaRealmOverrunOtherBody':
      '{realm} has been completely overrun in the war '
      'and has lost all of its land!',
  'ev.dramaRulerCapturedTitle': 'Ruler captured!',
  'ev.dramaRulerCapturedBody': '{realm} captures the ruler of {loser}!',
  'ev.dramaRulerCapturedBodyNamed':
      '{realm} captures the ruler of {loser} ({ruler})!',
  'ev.dramaInternalStrifeYouBody':
      "Popular uprising in {realm}: your people's approval has fallen below "
      '20. {newRuler} seizes power! You have lost control of the realm; the '
      'computer rules it from now on.',
  'ev.dramaInternalStrifeTitle': 'Popular uprising!',
  'ev.dramaInternalStrifeOtherBody':
      '{realm}: approval fell below 20. {newRuler} dethrones the player and '
      'seizes power!',
  'ev.dramaPeasantRevoltTitle': 'Peasant revolt!',
  'ev.dramaPeasantRevoltBody':
      "Your people's approval has fallen below 20. The peasants rise up! "
      '{men} soldiers desert, {people} inhabitants perish, {taler} T are '
      'plundered. The revolt burns itself out, but as long as you keep '
      'warring or let your people starve, they will rise again.',
  'ev.dramaBankruptcyYouBody':
      'Your realm {realm} is bankrupt ({debt} T of debt). The creditors hand '
      'it over to a new ruling house. You have lost control of the realm.',
  'ev.dramaBankruptcyTitle': 'State bankruptcy!',
  'ev.dramaBankruptcyOtherBody':
      '{realm} is bankrupt ({debt} T of debt). The player loses the realm to '
      'a new ruling house!',
  'ev.dramaIslamicCrisisYouBody':
      'Succession crisis in {realm}: as a woman, {heir} cannot rule a Muslim '
      'realm. The realm falls under computer control. You have lost control.',
  'ev.dramaIslamicCrisisTitle': 'Succession crisis!',
  'ev.dramaIslamicCrisisOtherBody':
      '{realm}: {heir} prevails. The player loses control of the realm!',
  'ev.dramaSeatLostYouBody':
      'By succession, {realm} has fallen to a foreign ruling house. You have '
      'lost control of the realm.',
  'ev.dramaSeatLostYouBodyHeir':
      'By succession, {realm} has fallen to a foreign ruling house ({heir}). '
      'You have lost control of the realm.',
  'ev.dramaSeatLostOtherTitle': 'Realm lost by succession!',
  'ev.dramaSeatLostOtherBody':
      'By succession, {realm} falls to a foreign ruling house. The player '
      'loses control of the realm!',
  'ev.dramaSeatLostOtherBodyHeir':
      'By succession, {realm} falls to a foreign ruling house ({heir}). The '
      'player loses control of the realm!',
  'ev.dramaPlayerKickedTitle': 'Player replaced',
  'ev.dramaPlayerKickedBody':
      'The player of {realm} was removed from the game for inactivity. The '
      'computer takes over the realm.',
  'ev.dramaDefaultTitle': 'News',
};
