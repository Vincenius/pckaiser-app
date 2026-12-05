/// String-table part for the shared redesign pieces (realm picker, confirm dialog) and the map screen: HUD, action bar, warn line, target mode, build mode, end screens — merged into the app-wide table in
/// `l10n/strings.dart`. `{name}`-style placeholders are filled by
/// `tr(key, params)`.
const Map<String, String> uxDe = {
  'ux.transferTilesBody': 'Die Felder gehören danach dem anderen Reich.',
  'ux.transferTilesSummary': '{n} {n|Feld|Felder} → {realm}',
  'ux.warnSheetTitle': 'Warnungen',
  'ux.warnMore': '{n} weitere {n|Warnung|Warnungen}',
  'ux.warnCritical': 'Am Ende dieses Zuges verlierst du dein Reich.',
  'ux.warnOpenCommerce': 'Handel öffnen',
  'ux.warnRemedyUprising':
      'Genug Essen und niedrige Steuern heben die Beliebtheit.',
  'ux.warnBankruptNow': 'Bankrott nach diesem Zug · {t} T',
  'ux.warnRemedyBankrupt':
      'Bring die Schulden noch in diesem Zug unter {limit} T: Waren verkaufen oder Steuern erhöhen.',
  'ux.warnDebtCountdown': 'Schulden · {t} T · Bankrott in {n} {n|Zug|Zügen}',
  'ux.warnRemedyDebt':
      'Deine Grenze sind {limit} T Schulden. Waren verkaufen oder Steuern erhöhen hilft.',
  'ux.warnRemedyHunger':
      'Baue Kornfelder: Tippe ein freies Feld neben deinem Land.',
  'ux.warnRemedyHungerArmy':
      'Deine Soldaten essen mit. Baue Kornfelder oder verkleinere das Heer.',
  'ux.targetTitle': 'Feld auf der Karte wählen',
  'ux.targetHelp': 'Hilfe',
  'ux.understood': 'Verstanden',
  'ux.pickTilesFirst': 'Felder auf der Karte wählen',
  'ux.transferTilesCount': '{n} {n|Feld|Felder} übertragen',
  'ux.dontAskAgain': 'In dieser Partie nicht mehr fragen',
  'ux.buildMore': 'Weitere: {building}',
  'ux.buildModeTitle': '{building} setzen',
  'ux.buildModeHint': 'Tippe Felder an · noch {n} {n|Zug|Züge}',
  'ux.done': 'Fertig',
  'ux.othersMoving': 'Die anderen Reiche ziehen …',
  'ux.drawTitle': 'Unentschieden',
  'ux.endChronicle': 'Chronik',
  'ux.endTitle': 'Titel',
  'ux.endPopulation': 'Einwohner',
  'ux.endTowns': 'Siedlungen',
  'ux.realmSearch': 'Reich suchen',
  'ux.realmOthers': 'Weitere Reiche',
  'ux.realmMore': '{label} ({n})',
  'ux.realmNone': 'Keine Reiche zur Auswahl.',
};

const Map<String, String> uxEn = {
  'ux.transferTilesBody': 'The tiles then belong to the other realm.',
  'ux.transferTilesSummary': '{n} {n|tile|tiles} → {realm}',
  'ux.warnSheetTitle': 'Warnings',
  'ux.warnMore': '{n} more {n|warning|warnings}',
  'ux.warnCritical': 'You lose your realm at the end of this turn.',
  'ux.warnOpenCommerce': 'Open commerce',
  'ux.warnRemedyUprising': 'Enough food and low taxes raise popularity.',
  'ux.warnBankruptNow': 'Bankrupt after this turn · {t} T',
  'ux.warnRemedyBankrupt':
      'Get the debt below {limit} T this turn: sell goods or raise taxes.',
  'ux.warnDebtCountdown': 'Debt · {t} T · bankrupt in {n} {n|turn|turns}',
  'ux.warnRemedyDebt':
      'Your limit is {limit} T of debt. Selling goods or raising taxes helps.',
  'ux.warnRemedyHunger':
      'Build grain fields: tap a free tile next to your land.',
  'ux.warnRemedyHungerArmy':
      'Your soldiers eat too. Build grain fields or shrink the army.',
  'ux.targetTitle': 'Pick a tile on the map',
  'ux.targetHelp': 'Help',
  'ux.understood': 'Got it',
  'ux.pickTilesFirst': 'Pick tiles on the map',
  'ux.transferTilesCount': 'Transfer {n} {n|tile|tiles}',
  'ux.dontAskAgain': "Don't ask again in this game",
  'ux.buildMore': 'More: {building}',
  'ux.buildModeTitle': 'Place {building}',
  'ux.buildModeHint': 'Tap tiles · {n} {n|move|moves} left',
  'ux.done': 'Done',
  'ux.othersMoving': 'The other realms are moving …',
  'ux.drawTitle': 'Draw',
  'ux.endChronicle': 'Chronicle',
  'ux.endTitle': 'Title',
  'ux.endPopulation': 'Population',
  'ux.endTowns': 'Settlements',
  'ux.realmSearch': 'Search realm',
  'ux.realmOthers': 'More realms',
  'ux.realmMore': '{label} ({n})',
  'ux.realmNone': 'No realms to choose from.',
};
