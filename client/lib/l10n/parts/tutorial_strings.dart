/// String-table part for the "tutorial" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `tut.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`. Steps that name a menu
/// entry receive it as a param (`tr('commerce')`, `tr('recruit')`, …) so
/// the tutorial can never drift from the live menu wording.
const Map<String, String> tutorialDe = {
  'tut.welcomeTitle': 'Willkommen, Ritter!',
  // {realm} = realmName(1), the tutorial's fixed starting realm.
  'tut.welcomeBody':
      'Du herrschst über {realm}, eines von 30 Reichen. Dein Ziel: Führe '
      'deine Dynastie vom Ritter zum Kaiser.\n\n'
      'Ziehe die Karte mit einem Finger, zoome mit zwei oder mit + und − '
      'am rechten Rand. Die Fahne markiert deinen Königssitz.',
  'tut.statsTitle': 'Deine Werte',
  'tut.statsBody':
      'Oben rechts stehen Jahr, Taler (Geldbörse), übrige Züge (Hammer) '
      'und Beliebtheit (Herz). Tippe darauf, und sie erklären sich. Der '
      'Reichsname oben links bringt dich zurück zu deinem Königssitz.\n\n'
      'Jeder Bau kostet einen Zug. Je beliebter du bist, desto mehr Züge '
      'bekommst du pro Runde. Der Pfeil unten rechts nimmt Aktionen zurück.',
  'tut.buildTitle': 'Bauen & Erweitern',
  'tut.buildBody':
      'Du baust auf freien Feldern neben deinem Gebiet. Kornfeld (100 T) und '
      'Weide (150 T) ernähren das Volk, ein Dorf (1000 T) bringt Einwohner '
      'und Steuern und braucht etwa 3 Felder.\n\n'
      'Für einen Hafen (700 T) tippst du ein Wasserfeld direkt neben deinem '
      'Land an. Dort kaufst du Schiffe, mit denen du Inseln besiedelst.',
  'tut.buildTask':
      'Tippe ein freies Feld neben deinem Gebiet an und baue '
      'ein Kornfeld oder eine Weide.',
  'tut.tradeBody':
      'Überschüssiges Korn und Vieh verkaufst du auf dem Markt. Die Preise '
      'schwanken von Jahr zu Jahr. Mit einem Hafen kannst du außerdem '
      'Handelsschiffe aussenden. Ihr Ertrag kehrt zu Beginn der nächsten '
      'Runde zurück.\n\nBehalte einen Vorrat. Wächst dein Volk und fällt die '
      'Ernte schlecht aus, droht sonst eine Hungersnot.',
  // {menu} = tr('commerce').
  'tut.tradeTask':
      'Öffne unten „{menu}" und verkaufe einen Teil deines Korns oder '
      'deiner Rinder.',
  'tut.militaryBody':
      'Truppen schützen dein Reich. Ein Rekrut kostet 5 T, ein Söldner 50 T. '
      'Wie viele du unterbringst, hängt von deinen Siedlungen ab.\n\n'
      'Infanterie schlägt Kavallerie, Kavallerie schlägt Artillerie, '
      'Artillerie schlägt Infanterie. Ab 1010 darfst du einmal pro Jahr '
      'einem Nachbarn den Krieg erklären.',
  // {military} = tr('military'), {recruit} = tr('recruit').
  'tut.militaryTask':
      'Öffne „{military}" → „{recruit}" und stationiere Rekruten am '
      'Königssitz.',
  'tut.espionageBody':
      'Fremde Reiche sind verdeckt. Spione (200 T pro Agent) melden ungefähr, '
      'was dort in Schatzkammer, Armee und Vorräten steckt. Attentäter '
      '(250 T pro Agent) können fremde Herrscher beseitigen. Die '
      'Spionageabwehr (100 T pro Mann) schützt dich vor beidem.',
  // {menu} = tr('misc') — the "Dynastie"/"Dynasty" bottom menu.
  'tut.dynastyBody':
      'Unter „{menu}" verwaltest du dein Herrscherhaus. Heirate, damit du '
      'Erben bekommst: Ohne Erben stirbt deine Dynastie aus und du hast '
      'verloren. Bürgerliche Ehepartner erben nicht, eure Kinder schon. Die '
      'Kurfürsten wählen den Kaiser.',
  // {endTurn} = tr('endTurn').
  'tut.endTurnBody':
      'Mit „{endTurn}" unten rechts gibst du ab: Die anderen Reiche spielen, '
      'ein Jahr vergeht und das Spiel rechnet Ernte und Steuern ab. '
      'Ungenutzte Züge verfallen. Danach speichert das Spiel.',
  'tut.readyTitle': 'Bereit zur Herrschaft',
  // {info} = tr('info'), {finish} = tr('tut.finish').
  'tut.readyBody':
      'Ereignisse, Siedlungen, Dynastien und die Kaiserchronik findest du '
      'unter „{info}". Über das rote Symbol unten links verlässt du das '
      'Spiel.\n\n'
      'Diese Übungspartie speichert das Spiel nicht. „{finish}" bringt dich '
      'zum Hauptmenü.',
  // Overlay chrome.
  'tut.chip': 'Tutorial {step}/{total}',
  'tut.header': 'Tutorial — Schritt {step} von {total}',
  'tut.minimize': 'Minimieren',
  'tut.skip': 'Überspringen',
  'tut.next': 'Weiter',
  'tut.finish': 'Tutorial abschließen',
  'tut.quitTooltip': 'Tutorial beenden',
  'tut.quitTitle': 'Tutorial beenden?',
  'tut.quitBody':
      'Du kehrst zum Hauptmenü zurück. Die '
      'Übungspartie wird nicht gespeichert.',
  'tut.quitConfirm': 'Beenden',
};

const Map<String, String> tutorialEn = {
  'tut.welcomeTitle': 'Welcome, knight!',
  'tut.welcomeBody':
      'You rule {realm}, one of 30 realms. Your goal: lead your dynasty '
      'from knight to Kaiser.\n\n'
      'Drag the map with one finger, zoom with two or with + and − on the '
      'right edge. The flag marks your royal seat.',
  'tut.statsTitle': 'Your stats',
  'tut.statsBody':
      'At the top right are the year, your Taler (wallet), moves left '
      '(hammer) and popularity (heart). Tap them to see what they mean. '
      'The realm name at the top left takes you back to your royal seat.\n\n'
      'Each build costs one move. The more popular you are, the more moves '
      'you get per round. The arrow at the bottom right takes actions back.',
  'tut.buildTitle': 'Build & expand',
  'tut.buildBody':
      'You build on free tiles next to your territory. Grain fields (100 T) '
      'and pastures (150 T) feed the people, a village (1000 T) brings '
      'inhabitants and taxes and needs about 3 fields.\n\n'
      'For a harbor (700 T), tap a water tile right next to your land. There '
      'you buy ships to settle islands.',
  'tut.buildTask':
      'Tap a free tile next to your territory and build a grain field or a '
      'pasture.',
  'tut.tradeBody':
      'Sell surplus grain and cattle at the market. Prices fluctuate from '
      'year to year. With a harbor you can also send trade ships. Their '
      'profit returns at the start of the next round.\n\nKeep a reserve. If '
      'your population grows and the harvest fails, you risk a famine.',
  'tut.tradeTask':
      'Open "{menu}" at the bottom and sell some of your grain or cattle.',
  'tut.militaryBody':
      'Troops protect your realm. A recruit costs 5 T, a Söldner 50 T. How '
      'many you can house depends on your settlements.\n\n'
      'Infantry beats cavalry, cavalry beats artillery, artillery beats '
      'infantry. From 1010 you may declare war on a neighbor once per year.',
  'tut.militaryTask':
      'Open "{military}" → "{recruit}" and station recruits at your royal '
      'seat.',
  'tut.espionageBody':
      'Other realms are hidden. Spies (200 T per agent) report roughly what '
      'their treasury, army and stores hold. Assassins (250 T per agent) can '
      'remove foreign rulers. Guards (100 T per man) protect you from both.',
  'tut.dynastyBody':
      'Under "{menu}" you manage your ruling house. Marry to get heirs: '
      'without one your dynasty dies out and you lose. Commoner spouses do '
      'not inherit, your children do. The Electors choose the Kaiser.',
  'tut.endTurnBody':
      'With "{endTurn}" at the bottom right you hand over: the other realms '
      'play, a year passes and the game settles harvest and taxes. Unused '
      'moves expire. Then the game saves.',
  'tut.readyTitle': 'Ready to rule',
  'tut.readyBody':
      'Events, settlements, dynasties and the Kaiser chronicle are under '
      '"{info}". The red icon at the bottom left leaves the game.\n\n'
      'The game does not save this practice round. "{finish}" takes you to '
      'the main menu.',
  // Overlay chrome.
  'tut.chip': 'Tutorial {step}/{total}',
  'tut.header': 'Tutorial — step {step} of {total}',
  'tut.minimize': 'Minimize',
  'tut.skip': 'Skip',
  'tut.next': 'Next',
  'tut.finish': 'Finish tutorial',
  'tut.quitTooltip': 'Quit tutorial',
  'tut.quitTitle': 'Quit the tutorial?',
  'tut.quitBody':
      'You will return to the main menu. The practice game is not '
      'saved.',
  'tut.quitConfirm': 'Quit',
};
