/// Localizable, transient player-facing engine messages: [ActionException]
/// texts and validation-reason strings (war-target blockers etc.).
///
/// NOT for strings stored in game state (troop names like 'Söldner',
/// generated person/town names): those are shared state in online games
/// and saved games and must stay identical on every client.
///
/// The German texts are the originals (§23 of ORIGINAL_GAME.md) and must
/// stay EXACTLY as the engine used to throw them.
library;

/// Presentation-only message locale ('de' or 'en'). The client sets it from
/// its UI language; the online server sets it per turn submission to the
/// submitting seat's language (synchronously, right before it applies the
/// action) so a rejection reads in that player's tongue. The engine's
/// deterministic rules never read it except when FORMATTING messages via
/// [coreMessage].
String messageLocale = 'de';

const Map<String, Map<String, String>> _messages = {
  'de': {
    'invalidRealm': 'Ungültiges Reich {slot}\u00A0!',
    'realmVacant': 'Das Reich ist verwaist\u00A0!',
    'noMovesLeft': 'Du hast keine Züge mehr\u00A0!',
    'notEnoughTaler': 'Du hast nicht genügend Taler\u00A0! ({cost} benötigt)',
    'tileOffMap': 'Das Feld liegt außerhalb der Karte\u00A0!',
    'cannotClaimWater': 'Wasser kann nicht beansprucht werden\u00A0!',
    'tileAlreadyOwned': 'Das Feld hat bereits einen Besitzer\u00A0!',
    'tileNotAdjacent': 'Das Feld grenzt nicht an dein Territorium\u00A0!',
    'noSuchShip': 'Dieses Schiff gibt es nicht\u00A0!',
    'buyShipAtOwnHarbor': 'Schiffe werden in einem eigenen Hafen gekauft\u00A0!',
    'shipsOnlyOnWater': 'Schiffe fahren nur auf dem Wasser\u00A0!',
    'notReachableBySea': 'Dieses Feld ist über See nicht erreichbar\u00A0!',
    'shipAlreadyThere': 'Da liegt das Schiff doch schon\u00A0!',
    'shipTooFar':
        'So weit kommt das Schiff nicht mehr. Die Fahrt kostet {distance} '
        'Züge\u00A0!',
    'modernRulesOnly': 'Das gibt es nur im modernen Regelwerk\u00A0!',
    'shipMustBeAdjacent': 'Das Schiff muß direkt neben dem Feld liegen\u00A0!',
    'colonizeFreeLandOnly': 'Kolonisiert wird ein freies Landfeld\u00A0!',
    'villageNeedsName': 'Das Dorf braucht einen Namen\u00A0!',
    'cannotBuildThat': 'Das kann nicht gebaut werden\u00A0!',
    'tileNotYours': 'Das Feld gehört dir nicht\u00A0!',
    'tileAlreadyBuilt': 'Das Feld ist bereits bebaut\u00A0!',
    'wrongTerrain': 'Falsches Gelände für dieses Bauwerk\u00A0!',
    'nothingHere': 'Hier steht doch gar nichts\u00A0!',
    'cannotDemolishTowns': 'Orte können nicht abgerissen werden\u00A0!',
    'notDuringWar': 'Nicht mitten im Krieg\u00A0!',
    'cannotMergeRealms': 'Diese Reiche können nicht zusammengelegt werden\u00A0!',
    'cannotTransferRealm': 'Das Reich kann nicht übertragen werden\u00A0!',
    'cannotTransferTile': 'Das Feld kann nicht übertragen werden\u00A0!',
    'tileNotBorderingTarget':
        'Das Feld grenzt nicht an das andere Reich\u00A0!',
    'tileGiveLimit':
        'Pro Runde kannst du höchstens {n} Felder abgeben\u00A0!',
    'cannotDemolishCapital': 'Der Königssitz kann nicht abgerissen werden\u00A0!',
    'cannotTransferCapital': 'Der Königssitz kann nicht übertragen werden\u00A0!',
    'tileHasTroops': 'Auf dem Feld stehen Truppen\u00A0!',
    'tileHasShips': 'Auf dem Feld liegt ein Schiff\u00A0!',
    'alreadySoldThisTurn': 'Du hast diese Runde schon verkauft\u00A0!!!',
    'notPossible': 'Das geht nicht\u00A0!!!',
    'alreadyInvestedThisTurn': 'Du hast diese Runde schon investiert\u00A0!',
    'invalidTargetRealm': 'Ungültiges Zielreich\u00A0!',
    'alreadyYourSeat': 'Das ist bereits dein Königssitz\u00A0!',
    'seatOnOwnTerritory':
        'Der neue Königssitz muss auf deinem Territorium liegen\u00A0!',
    'seatNeedsSeatBuilding':
        'Der neue Königssitz braucht eine Stadt, Burg oder einen Palast\u00A0!',
    'onlyKaiserOrSultan': 'Nur der Kaiser oder Sultan darf das\u00A0!',
    'onlyElectors': 'Das dürfen nur Kurfürsten\u00A0!',
    'onlyKaiser': 'Das darf nur der Kaiser\u00A0!',
    'noFavourite': 'Dieses Reich kann kein Günstling sein\u00A0!',
    'favouriteShareStep': 'Anteile gehen nur in Schritten von {step}\u00A0%\u00A0!',
    'favouriteShareTotal': 'Mehr als 100\u00A0% kannst du nicht vergeben\u00A0!',
    'landfriedenRunning': 'Der Landfrieden gilt bis Ende Anno {year}\u00A0!',
    'landfriedenTooSoon': 'Erst wieder ab Anno {year} möglich\u00A0!',
    'landfriedenOwnWar': 'Du hast selbst Krieg geführt. Möglich ab Anno {year}\u00A0!',
    'noKaiser': 'Es gibt gerade keinen Kaiser\u00A0!',
    'youAreKaiser': 'Du bist selbst der Kaiser\u00A0!',
    'depositionRunning': 'Die Kurfürsten stimmen schon ab\u00A0!',
    'depositionTooSoon': 'Erst wieder ab Anno {year} möglich\u00A0!',
    'stateTreasuryEmpty': 'Die Staatskasse ist leer\u00A0!',
    'alreadyProposedThisTurn':
        'Diese Person hat diesen Zug schon einen Antrag gestellt\u00A0!',
    'personNotFound': 'Person nicht gefunden\u00A0!',
    'notYourDynasty': 'Diese Person gehört nicht zu deiner Dynastie\u00A0!',
    'awaitingAnswer': 'Hier wird noch auf eine Antwort gewartet\u00A0!',
    'noSuitablePartner': 'Es gibt zur Zeit keinen passenden Partner\u00A0!',
    'decisionNotFound': 'Entscheidung nicht gefunden\u00A0!',
    'decisionNotYours': 'Diese Entscheidung steht dir nicht zu\u00A0!',
    'notEnoughTalerBribe':
        'Du hast nicht genügend Taler für diese Bestechung\u00A0!',
    'voteForCandidate': 'Stimme für einen der Kandidaten\u00A0!',
    'unknownReligion': 'Unbekannte Religion\u00A0!',
    'alreadyYourReligion': 'Das ist bereits deine Religion\u00A0!',
    'reformationNotYet': 'Die Reformation hat noch nicht stattgefunden\u00A0!',
    'islamNotYet': 'Der Islam ist noch nicht verfügbar\u00A0!',
    'noSuchTroop': 'Diese Truppe gibt es nicht\u00A0!',
    'troopCannotTransfer': 'Diese Truppe kann nicht übertragen werden\u00A0!',
    'noRecruitsThisYear':
        'Deine Bevölkerung gibt dieses Jahr keine weiteren Rekruten her\u00A0!',
    'fewRecruitsThisYear':
        'Deine Bevölkerung gibt dieses Jahr nur noch {left} Rekruten her\u00A0!',
    'unknownTroopClass': 'Unbekannte Truppengattung\u00A0!',
    'notEnoughQuarters': 'Nicht genügend Quartiere in deinen Orten\u00A0!',
    'stationOnOwnTerritory':
        'Du musst deine Truppen auf deinem Territorium stationieren\u00A0!',
    'onlyRegularsTrain': 'Nur reguläre Truppen lassen sich ausbilden\u00A0!',
    'troopFullyDrilled': 'Diese Truppe ist bereits voll ausgebildet\u00A0!',
    'troopAlreadyTrained': 'Diese Ausbildung hat die Truppe schon\u00A0!',
    'troopNeedsName': 'Die Truppe braucht einen Namen\u00A0!',
    'unknownTroopStance': 'Unbekannte Truppenhaltung\u00A0!',
    'stanceTargetOnLand': 'Das Marschziel muss ein Landfeld sein\u00A0!',
    'chooseTwoDifferentTroops': 'Wähle zwei verschiedene Truppen\u00A0!',
    'onlySameKindMerge': 'Nur gleichartige Truppen können vereinigt werden\u00A0!',
    'warTooEarly': 'Kriege sind erst ab dem Jahr {year} erlaubt\u00A0!',
    'warAlreadyThisYear': 'Du hast dieses Jahr schon einmal Krieg geführt\u00A0!',
    'notEnoughTroops': 'Du hast nicht genug Truppen\u00A0!',
    'anotherWarActive': 'Es tobt bereits ein anderer Krieg\u00A0!',
    'invalidWarTarget': 'Ungültiges Kriegsziel\u00A0!',
    'realmAlreadyYourRulers': 'Dieses Reich gehört bereits deinem Herrscher\u00A0!',
    'noSharedBorder': 'Du hast keine gemeinsame Grenze\u00A0!',
    'truceActive': 'Waffenruhe bis zum Jahr {year}\u00A0!',
    'notAtWar': 'Du führst keinen Krieg\u00A0!',
    'wrongWarPhase': 'Falsche Kriegsphase\u00A0!',
    'opponentActing': 'Dein Gegner ist gerade am Zug\u00A0!',
    'notDelegated': 'Deine Truppen werden nicht vom Computer geführt\u00A0!',
    'cannotStartWarNow':
        'Sofort beginnen geht nur, wenn dein Gegner den Computer führen lässt\u00A0!',
    'impassable': 'Unpassierbar\u00A0!',
    'impassableNoRoute':
        'Unpassierbar: Dorthin führt weder ein Landweg noch eine Fahrt ab '
            'einem Hafen!',
    'embarkViaHarborOnly':
        'Truppen gehen nur über einen eigenen oder feindlichen '
            'Hafen an Bord\u00A0!',
    'noWarTransitForeignRealms':
        'Durch fremde Reiche darf man im Krieg nicht ziehen\u00A0!',
    'oneTilePerMove': 'Nur ein Feld pro Zug und nicht diagonal\u00A0!',
    'troopCannotMoveThisRound':
        'Diese Truppe kann in dieser Runde nicht weiter ziehen\u00A0!',
    'troopAlreadyThere': 'Da steht die Truppe doch schon\u00A0!',
    'noSeaRouteToTarget':
        'Keine Seeverbindung von einem eigenen oder feindlichen Hafen '
            'zu diesem Ziel\u00A0!',
    'landOnOwnEnemyNeutralCoast':
        'Du kannst nur an eigener, feindlicher oder neutraler Küste landen\u00A0!',
    'plunderOwnLand': 'Wollen sie wirklich ihr eigenes Land plündern\u00A0!',
    'notYourWarEnemy': 'Das gehört nicht deinem Kriegsgegner\u00A0!',
    'noTroopsOnTile': 'Keine Truppen auf diesem Feld\u00A0!',
    'armyAlreadyPlundered': 'Diese Armee hat diese Runde schon geplündert\u00A0!',
    'sideAlreadyPlundered': 'Sie haben diese Runde schon geplündert\u00A0!',
    'onlyVictorClaims': 'Nur der Sieger stellt Ansprüche\u00A0!',
    'notYourEnemy': 'Das gehört nicht deinem Feind\u00A0!',
    'claimTooMuch': 'So viel steht dir nicht zu\u00A0!',
    'annexOnlyBordering':
        'Du kannst dir nur Felder aneignen, die direkt an dein Land '
            'grenzen\u00A0!',
    'tooManySpies': 'So viele Spione würden zu sehr auffallen',
    'assassinsAlreadySent':
        'Deine Attentäter sind dieses Jahr schon dorthin unterwegs\u00A0!',
    'invalidTarget': 'Ungültiges Ziel\u00A0!',
    'guardsNotArmy': 'Das ist keine Spionageabwehr, sondern eine Armee\u00A0!!!',
    'notSoManyGuards': 'So viele Wachen hast du nicht\u00A0!',
    'troopTooWeakToPlunder': 'Diese Truppe ist zum Plündern zu schwach\u00A0!',
    'taxRateOutOfRange': 'Der Steuersatz liegt zwischen {min} % und {max} %\u00A0!',
  },
  'en': {
    'invalidRealm': 'Invalid realm {slot}!',
    'realmVacant': 'That realm has no ruler!',
    'noMovesLeft': 'You have no moves left!',
    'notEnoughTaler': 'You do not have enough Taler! ({cost} needed)',
    'tileOffMap': 'That tile lies outside the map!',
    'cannotClaimWater': 'Water cannot be claimed!',
    'tileAlreadyOwned': 'That tile already has an owner!',
    'tileNotAdjacent': 'That tile does not border your territory!',
    'noSuchShip': 'There is no such ship!',
    'buyShipAtOwnHarbor': 'Ships are bought at one of your own harbors!',
    'shipsOnlyOnWater': 'Ships sail only on water!',
    'notReachableBySea': 'That tile cannot be reached by sea!',
    'shipAlreadyThere': 'The ship is already there!',
    'shipTooFar':
        'The ship cannot sail that far. The voyage costs {distance} moves!',
    'modernRulesOnly': 'Only the modern rules have this!',
    'shipMustBeAdjacent': 'The ship must lie right next to that tile!',
    'colonizeFreeLandOnly': 'Only a free land tile can be colonized!',
    'villageNeedsName': 'The village needs a name!',
    'cannotBuildThat': 'That cannot be built!',
    'tileNotYours': 'That tile is not yours!',
    'tileAlreadyBuilt': 'That tile is already built on!',
    'wrongTerrain': 'Wrong terrain for this building!',
    'nothingHere': 'There is nothing here!',
    'cannotDemolishTowns': 'Settlements cannot be demolished!',
    'notDuringWar': 'Not in the middle of a war!',
    'cannotMergeRealms': 'These realms cannot be merged!',
    'cannotTransferRealm': 'The realm cannot be transferred!',
    'cannotTransferTile': 'This tile cannot be transferred!',
    'tileNotBorderingTarget': 'This tile does not border the other realm!',
    'tileGiveLimit': 'You can give away at most {n} tiles per round!',
    'cannotDemolishCapital': 'The royal seat cannot be demolished!',
    'cannotTransferCapital': 'The royal seat cannot be transferred!',
    'tileHasTroops': 'Troops are stationed on this tile!',
    'tileHasShips': 'A ship is on this tile!',
    'alreadySoldThisTurn': 'You have already sold this round!!!',
    'notPossible': 'That cannot be done!!!',
    'alreadyInvestedThisTurn': 'You have already invested this round!',
    'invalidTargetRealm': 'Invalid target realm!',
    'alreadyYourSeat': 'That is already your royal seat!',
    'seatOnOwnTerritory': 'The new royal seat must lie on your territory!',
    'seatNeedsSeatBuilding':
        'The new royal seat needs a town, castle or palace!',
    'onlyKaiserOrSultan': 'Only the Kaiser or the Sultan may do that!',
    'onlyElectors': 'Only Electors may do that!',
    'onlyKaiser': 'Only the Kaiser may do that!',
    'noFavourite': 'This realm cannot be a favorite!',
    'favouriteShareStep': 'Shares go in steps of {step}% only!',
    'favouriteShareTotal': 'You cannot grant more than 100%!',
    'landfriedenRunning': 'The Imperial Peace lasts until the end of Anno {year}!',
    'landfriedenTooSoon': 'Not possible before Anno {year}!',
    'landfriedenOwnWar': 'You waged war yourself. Possible from Anno {year}!',
    'noKaiser': 'There is no Kaiser at the moment!',
    'youAreKaiser': 'You are the Kaiser yourself!',
    'depositionRunning': 'The Electors are already voting!',
    'depositionTooSoon': 'Not possible before Anno {year}!',
    'stateTreasuryEmpty': 'The state treasury is empty!',
    'alreadyProposedThisTurn':
        'This person has already made a proposal this turn!',
    'personNotFound': 'Person not found!',
    'notYourDynasty': 'This person does not belong to your dynasty!',
    'awaitingAnswer': 'An answer is still awaited here!',
    'noSuitablePartner': 'There is no suitable partner at this time!',
    'decisionNotFound': 'Decision not found!',
    'decisionNotYours': 'This decision is not yours to make!',
    'notEnoughTalerBribe': 'You do not have enough Taler for this bribe!',
    'voteForCandidate': 'Vote for one of the candidates!',
    'unknownReligion': 'Unknown religion!',
    'alreadyYourReligion': 'That is already your religion!',
    'reformationNotYet': 'The Reformation has not yet taken place!',
    'islamNotYet': 'Islam is not yet available!',
    'noSuchTroop': 'There is no such troop!',
    'troopCannotTransfer': 'This troop cannot be transferred!',
    'noRecruitsThisYear': 'Your people can spare no more recruits this year!',
    'fewRecruitsThisYear':
        'Your people can spare only {left} more recruits this year!',
    'unknownTroopClass': 'Unknown troop class!',
    'notEnoughQuarters': 'Not enough quarters in your settlements!',
    'stationOnOwnTerritory':
        'You must station your troops on your own territory!',
    'onlyRegularsTrain': 'Only regular troops can be drilled!',
    'troopFullyDrilled': 'This troop is already fully drilled!',
    'troopAlreadyTrained': 'This troop already has that training!',
    'troopNeedsName': 'The troop needs a name!',
    'unknownTroopStance': 'Unknown troop stance!',
    'stanceTargetOnLand': 'The march target must be a land tile!',
    'chooseTwoDifferentTroops': 'Choose two different troops!',
    'onlySameKindMerge': 'Only troops of the same kind can be united!',
    'warTooEarly': 'Wars are not allowed before the year {year}!',
    'warAlreadyThisYear': 'You have already waged war this year!',
    'notEnoughTroops': 'You do not have enough troops!',
    'anotherWarActive': 'Another war is already raging!',
    'invalidWarTarget': 'Invalid war target!',
    'realmAlreadyYourRulers': 'That realm already belongs to your ruler!',
    'noSharedBorder': 'You share no common border!',
    'truceActive': 'Truce until the year {year}!',
    'notAtWar': 'You are not waging a war!',
    'wrongWarPhase': 'Wrong war phase!',
    'opponentActing': 'Your opponent is making their move!',
    'notDelegated': 'Your troops are not led by the computer!',
    'cannotStartWarNow':
        'You can only start at once while your opponent lets the computer '
            'command!',
    'impassable': 'Impassable!',
    'impassableNoRoute':
        'Impassable: neither a land route nor a crossing from a harbor leads '
            'there!',
    'embarkViaHarborOnly':
        'Troops can only embark through your own or an enemy harbor!',
    'noWarTransitForeignRealms':
        'You may not march through foreign realms in war!',
    'oneTilePerMove': 'Only one tile per move and not diagonally!',
    'troopCannotMoveThisRound':
        'This troop cannot move any further this round!',
    'troopAlreadyThere': 'The troop is already there!',
    'noSeaRouteToTarget':
        'No sea route from your own or an enemy harbor to that '
            'destination!',
    'landOnOwnEnemyNeutralCoast':
        'You can only land on your own, enemy or neutral coast!',
    'plunderOwnLand': 'Do you really wish to plunder your own land!',
    'notYourWarEnemy': 'That does not belong to your war enemy!',
    'noTroopsOnTile': 'No troops on this tile!',
    'armyAlreadyPlundered': 'This army has already plundered this round!',
    'sideAlreadyPlundered': 'You have already plundered this round!',
    'onlyVictorClaims': 'Only the victor makes claims!',
    'notYourEnemy': 'That does not belong to your enemy!',
    'claimTooMuch': 'You are not entitled to that much!',
    'annexOnlyBordering':
        'You can only seize tiles that directly border your own land!',
    'tooManySpies': 'That many spies would draw too much attention',
    'assassinsAlreadySent':
        'Your assassins are already on their way there this year!',
    'invalidTarget': 'Invalid target!',
    'guardsNotArmy': 'That is not counter-espionage, that is an army!!!',
    'notSoManyGuards': 'You do not have that many guards!',
    'troopTooWeakToPlunder': 'This troop is too weak to plunder!',
    'taxRateOutOfRange': 'The tax rate lies between {min}% and {max}%!',
  },
};

/// Formats the message [key] in the current [messageLocale], substituting
/// `{name}` placeholders from [params]. Falls back to German, then to the
/// key itself, so an unknown key can never crash message formatting.
String coreMessage(String key, [Map<String, Object?>? params]) {
  final catalog = _messages[messageLocale] ?? _messages['de']!;
  final text = catalog[key] ?? _messages['de']![key] ?? key;
  return formatTemplate(text, params);
}

/// Substitutes `{name}` placeholders in [template] from [params]. Shared by
/// the engine's [coreMessage] and the client's `tr()` so both catalogs
/// format identically.
String formatTemplate(String template, [Map<String, Object?>? params]) {
  if (params == null) return template;
  var text = template;
  params.forEach((name, value) {
    text = text.replaceAll('{$name}', '$value');
  });
  return text;
}
