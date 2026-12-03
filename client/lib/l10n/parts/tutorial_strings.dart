/// String-table part for the "tutorial" UI area — merged into the app-wide
/// table in `l10n/strings.dart`. Keys are prefixed `tut.`; `{name}`-style
/// placeholders are filled by `tr(key, params)`. Steps that name a menu
/// entry receive it as a param (`tr('commerce')`, `tr('recruit')`, …) so
/// the tutorial can never drift from the live menu wording.
const Map<String, String> tutorialDe = {
  'tut.welcomeTitle': 'Willkommen, Ritter!',
  // {realm} = realmName(1), the tutorial's fixed starting realm.
  'tut.welcomeBody':
      'Du herrschst über {realm}, eines von 30 Reichen. Ziel des '
      'Spiels: Erhebe deine Dynastie vom Ritter zum Kaiser und '
      'werde alleiniger Herrscher des ganzen Landes.\n\n'
      'Die Karte: Ziehe mit dem Finger, zoome mit zwei '
      'Fingern. Die Fahne markiert deinen Königssitz (deine Burg).',
  'tut.statsTitle': 'Deine Werte',
  'tut.statsBody':
      'Oben links steht, welches Reich gerade am Zug ist. Oben rechts siehst '
      'du das aktuelle Jahr (Kalender), deine Taler (Münze), deine '
      'verbleibenden Züge (Hammer) und deine Beliebtheit (Herz). Tippe auf '
      'einen dieser Werte, um alle Werte deines Reichs zu sehen ("Mein '
      'Reich").\n\nBauen und Erweitern auf der Karte kostet einen Zug, '
      'Truppen verlegen ist kostenlos. Die Züge werden jede Runde neu '
      'gewürfelt: je beliebter du beim Volk bist, desto mehr. Der Pfeil '
      'unten rechts macht Aktionen innerhalb des Zuges rückgängig.',
  'tut.buildTitle': 'Bauen & Erweitern',
  'tut.buildBody':
      'Dein Reich wächst, indem du auf freien Feldern neben deinem Gebiet '
      'baust: Kornfelder (100 T) und Weiden (150 T) ernähren das Volk, '
      'Dörfer (1000 T) bringen Einwohner und Steuern, Häfen (700 T) erlauben '
      'Handelsschiffe. Ein Dorf braucht etwa 3 Felder. Hungert dein Volk, '
      'zahlt es weniger Steuern und wird unzufrieden.\n\nIn einem Hafen kannst du auch ein Schiff kaufen '
      '(700 T) und über See steuern (1 Zug pro Feld). Steuerst du ein freies '
      'Landfeld an, gründet das Schiff dort ein Dorf. So kolonisierst du zum '
      'Beispiel Inseln.',
  'tut.buildTask':
      'Tippe ein freies Feld neben deinem Gebiet an und baue '
      'ein Kornfeld oder eine Weide.',
  'tut.tradeBody':
      'Überschüssiges Korn und Vieh verkaufst du auf dem Markt. Die Preise '
      'schwanken von Jahr zu Jahr. Mit einem Hafen kannst du außerdem '
      'Handelsschiffe aussenden. Ihr Ertrag kehrt zu Beginn der nächsten '
      'Runde zurück.',
  // {menu} = tr('commerce').
  'tut.tradeTask': 'Öffne unten „{menu}" und verkaufe Korn oder Rinder.',
  'tut.militaryBody':
      'Truppen schützen dein Reich und führen Kriege. Ein Rekrut kostet 5 T, '
      'ein Söldner 50 T. Wie viele du unterbringst, hängt von deinen '
      'Siedlungen ab. Pro Jahr kannst du höchstens 10 % der Bevölkerung '
      'ausheben (mindestens 100 Mann), Söldner unbegrenzt.\n\nDie angezeigte '
      'Stärke entscheidet den Kampf. Ausbilden und Umrüsten erhöhen sie. '
      'Infanterie schlägt Kavallerie, Kavallerie schlägt Artillerie, '
      'Artillerie schlägt Infanterie. Burgen und Paläste stärken ihre '
      'Besatzung.\n\nAushebungen und Kriege kosten Beliebtheit. Ab dem Jahr '
      '1010 kannst du einmal pro Jahr einem Nachbarn den Krieg erklären. '
      'Denselben Nachbarn darfst du danach bis zum Ende des folgenden '
      'Jahres nicht erneut angreifen. Er darf zurückschlagen.',
  // {military} = tr('military'), {recruit} = tr('recruit').
  'tut.militaryTask':
      'Öffne „{military}" → „{recruit}" und stationiere Rekruten am '
      'Königssitz.',
  'tut.espionageBody':
      'Andere Reiche sind verdeckt: Schatzkammer, Truppen und Vorräte siehst '
      'du nur durch Spione (200 T pro Agent). Sie liefern ungefähre Werte. '
      'Mehr Agenten haben bessere Chancen. Ausspionierte Armeen erscheinen '
      'blass auf der Karte (Stand des Spionagejahres).\n\nAttentäter (250 T '
      'pro Agent) können fremde Herrscher beseitigen. Die Spionageabwehr '
      '(100 T pro Mann) schützt dich vor beidem.',
  // {menu} = tr('misc') — the "Dynastie"/"Dynasty" bottom menu.
  'tut.dynastyBody':
      'Unter „{menu}" verwaltest du dein Herrscherhaus: Heirate in fremde '
      'Häuser ein oder bürgerlich. Bürgerliche Ehepartner erben nicht, gemeinsame Kinder '
      'schon. Ohne Erben stirbt deine Dynastie aus und '
      'das Spiel ist für dich verloren. Der „Stammbaum" zeigt dein Haus mit '
      'Krone und Thronfolger. Die Kurfürsten wählen den Kaiser; Titel '
      'steigen mit der Größe deines Reichs.',
  // {endTurn} = tr('endTurn').
  'tut.endTurnBody':
      'Mit „{endTurn}" unten rechts schließt du deinen Zug ab: die anderen '
      'Reiche spielen, ein Jahr vergeht, und Ernte, Steuern und Ereignisse '
      'werden abgerechnet. Sind noch Bauzüge offen, fragt das Spiel vorher '
      'nach. Ungenutzte Züge verfallen. Jeder abgeschlossene Zug wird '
      'automatisch gespeichert, und zu Beginn des nächsten Zuges fasst eine '
      'Übersicht zusammen, was seither geschah.',
  'tut.readyTitle': 'Bereit zur Herrschaft',
  // {info} = tr('info'), {finish} = tr('tut.finish').
  'tut.readyBody':
      'Alles Weitere findest du unter „{info}": Ereignisse, Siedlungen, '
      'Dynastien und die Kaiserchronik. Verlassen kannst du das Spiel '
      'jederzeit über das rote Symbol links in der Leiste unten.\n\nDiese '
      'Übungspartie wird nicht gespeichert. Mit „{finish}" kehrst du zum '
      'Hauptmenü zurück und kannst dein erstes richtiges Spiel starten.',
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
      'You rule {realm}, one of 30 realms. The goal of the game: raise '
      'your dynasty from knight to Kaiser and become sole ruler of the '
      'whole land.\n\n'
      'The map: drag with one finger, zoom with two. The flag marks '
      'your royal seat (your castle).',
  'tut.statsTitle': 'Your stats',
  'tut.statsBody':
      'At the top left you see whose turn it is. At the top right are the '
      'current year (calendar), your Taler (coin), your remaining moves '
      '(hammer) and your popularity (heart). Tap any of them to see all of '
      'your realm\'s stats ("My realm").\n\nBuilding and expanding on the '
      'map costs one move, moving troops is free. Your moves are re-rolled '
      'every round: the more your people love you, the more you get. The '
      'arrow at the bottom right undoes actions within the current turn.',
  'tut.buildTitle': 'Build & expand',
  'tut.buildBody':
      'Your realm grows by building on free tiles next to your territory: '
      'grain fields (100 T) and pastures (150 T) feed the people, villages '
      '(1000 T) bring inhabitants and taxes, harbors (700 T) allow trade '
      'ships. A village needs about 3 fields. Hungry people pay less in '
      'taxes and grow unhappy.\n\nIn a harbor you can also buy a ship (700 T) and steer it '
      'across the sea (1 move per tile). Steer it onto a free land tile and '
      'the ship founds a village there. That is how you colonize islands, '
      'for example.',
  'tut.buildTask':
      'Tap a free tile next to your territory and build a grain field or a '
      'pasture.',
  'tut.tradeBody':
      'Sell surplus grain and cattle at the market. Prices fluctuate from '
      'year to year. With a harbor you can also send trade ships. Their '
      'profit returns at the start of the next round.',
  'tut.tradeTask': 'Open "{menu}" at the bottom and sell grain or cattle.',
  'tut.militaryBody':
      'Troops protect your realm and fight your wars. A recruit costs 5 T, a '
      'Söldner 50 T. How many you can house depends on your settlements. '
      'Each year you can levy at most 10 % of the population (at least 100 '
      'men). Söldner have no such limit.\n\nThe displayed strength decides '
      'the battle. Drilling and retraining raise it. Infantry beats cavalry, '
      'cavalry beats artillery, artillery beats infantry. Castles and '
      'palaces strengthen their garrison.\n\nLevies and wars cost '
      'popularity. From the year 1010 you can declare war on a neighbor once '
      'per year. You may not attack the same neighbor again until the end of '
      'the following year. They may strike back.',
  'tut.militaryTask':
      'Open "{military}" → "{recruit}" and station recruits at your royal '
      'seat.',
  'tut.espionageBody':
      'Other realms are hidden: you only see their treasury, troops and '
      'stores through spies (200 T per agent). Their figures are '
      'approximate. More agents have better odds. Spied-out armies appear '
      'faded on the map (as of the espionage year).\n\nAssassins (250 T per '
      'agent) can remove foreign rulers. Guards (100 T per man) protect you '
      'from both.',
  'tut.dynastyBody':
      'Under "{menu}" you manage your ruling house: marry into foreign '
      'houses or marry a commoner. Commoner spouses do not inherit, but your '
      'children do. Without an heir your dynasty dies out and '
      'the game is lost for you. The "Family tree" shows your house with its '
      'crown and heir. The Electors choose the Kaiser; titles rise with the '
      'size of your realm.',
  'tut.endTurnBody':
      'With "{endTurn}" at the bottom right you complete your turn: the '
      'other realms play, a year passes, and harvest, taxes and events are '
      'settled. With build moves still unspent the game asks first. Unused '
      'moves expire. Every completed turn is saved automatically, and at the '
      'start of your next turn a summary recaps what has happened since.',
  'tut.readyTitle': 'Ready to rule',
  'tut.readyBody':
      'Everything else is under "{info}": events, settlements, dynasties and '
      'the Kaiser chronicle. You can leave the game at any time via the red '
      'icon on the left of the bottom bar.\n\nThis practice game is not '
      'saved. "{finish}" returns you to the main menu, where you can start '
      'your first real game.',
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
