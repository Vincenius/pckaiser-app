import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/home_screen.dart';
import 'package:pckaiser/screens/map_viewer_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/widgets/lobby_game_row.dart';

import 'a_fakes.dart';
import 'shot.dart';

const s04 = '04 Online-Lobby';

String _inHours(int h) =>
    DateTime.now().toUtc().add(Duration(hours: h)).toIso8601String();

const _settings = {
  'map_size': 'gross',
  'turn_timeout_hours': 24,
  'war_round_timeout': 600,
  'ai_difficulty': 'mittel',
  'war_start_year': 1010,
  'reformation_year': 1020,
  'ottoman_year': 1040,
};

Map<String, dynamic> waitingView({
  String id = 'BURGX',
  String creator = 'p1',
  Map<String, dynamic>? settings,
  int? seats,
  String? autoStartAt,
}) => {
  'id': id,
  'status': 'waiting',
  'your_turn': false,
  'creator_id': ?(settings?['template'] == null ? creator : null),
  'seat_cap': 16,
  'seats': ?seats,
  'auto_start_at': ?autoStartAt,
  'players': [
    {
      'player_id': 'p1',
      'display_name': 'Anna',
      'dynasty_index': 5,
      'founder_name': 'Anna',
    },
    {
      'player_id': 'p2',
      'display_name': 'Bernd',
      'dynasty_index': 9,
      'founder_name': 'Bernhard',
    },
    {
      'player_id': 'p3',
      'display_name': 'Clara',
      'dynasty_index': 12,
      'founder_name': 'Clara',
    },
  ],
  'settings': settings ?? _settings,
};

void fillLobby() {
  server
    ..down = false
    ..championship = {
      'year': 2027,
      'joined': 9,
      'seats': 16,
      'joined_by_me': false,
      'starts_at': '2027-11-01T17:00:00Z',
      'match_id': 'WMXXV',
      'settings': {'map_size': 'gross', 'turn_timeout_hours': 24},
    }
    ..myMatches = [
      {
        'id': 'KRONE',
        'status': 'active',
        'your_turn': true,
        'unread_messages': 2,
        'turn_deadline': _inHours(20),
      },
      {
        'id': 'ADLER',
        'status': 'active',
        'your_turn': false,
        'awaited_name': 'Bernd',
        'turn_deadline': _inHours(5),
      },
      {
        'id': 'FEHDE',
        'status': 'active',
        'your_turn': false,
        'awaited_name': 'Clara',
        'war': {
          'attackerSlot': 12,
          'defenderSlot': 5,
          'phase': 'rounds',
          'round': 2,
        },
      },
      {
        'id': 'BURGX',
        'status': 'waiting',
        'joined': 3,
        'is_creator': true,
      },
      {
        'id': 'BLITZ',
        'status': 'waiting',
        'template': 'blitz',
        'joined': 4,
        'seats': 6,
        'auto_start_at': _inHours(2),
      },
      {'id': 'ALTES', 'status': 'finished'},
    ]
    ..publicMatches = [
      {
        'id': 'STAND',
        'joined': 7,
        'seats': 12,
        'auto_start_at': _inHours(3),
        'settings': {..._settings, 'template': 'standard'},
      },
      {
        'id': 'KAISR',
        'joined': 11,
        'seats': 16,
        'auto_start_at': _inHours(26),
        'settings': {
          ..._settings,
          'template': 'kaiserreich',
          'turn_timeout_hours': 168,
        },
      },
      {
        'id': 'OTTOS',
        'joined': 2,
        'creator_name': 'Otto',
        'settings': {..._settings, 'turn_timeout_hours': 48},
      },
      {
        'id': 'LUISE',
        'joined': 1,
        'creator_name': 'Luise',
        'settings': {..._settings, 'turn_timeout_hours': null},
      },
    ]
    ..matchViews = {
      'BURGX': waitingView(),
      'GASTX': waitingView(id: 'GASTX', creator: 'p2'),
      'BLITZ': waitingView(
        id: 'BLITZ',
        settings: {..._settings, 'template': 'blitz', 'map_size': 'klein'},
        seats: 6,
        autoStartAt: _inHours(2),
      ),
      'WMXXV': waitingView(
        id: 'WMXXV',
        settings: {..._settings, 'template': 'championship'},
        seats: 16,
        autoStartAt: '2027-11-01T17:00:00Z',
      ),
      'ALTES': {
        ...waitingView(id: 'ALTES'),
        'status': 'finished',
        'winner': 'p1',
      },
    };
}

Future<void> openLobby(WidgetTester tester) async {
  await tester.pumpWidget(appA(HomeScreen()));
  await settle(tester, rounds: 10);
  await tapText(tester, tr('online'), rounds: 10);
}

Finder get _scroll => find.byType(Scrollable).last;

/// Opens the ⋮ menu of the lobby row titled [title].
Future<void> tapRowMenu(WidgetTester tester, String title) async {
  final row = find.ancestor(
    of: find.text(title),
    matching: find.byType(LobbyGameRow),
  );
  final menu = find.descendant(
    of: row.first,
    matching: find.byTooltip(tr('uxl.moreActions')),
  );
  await tester.ensureVisible(menu);
  await settle(tester);
  await tester.tap(menu);
  await settle(tester);
}

void main() {
  tour('not configured', s04, (tester) async {
    await setUpDevice(tester, online: false);
    server
      ..championship = null
      ..myMatches = []
      ..publicMatches = [];
    await openLobby(tester);
    await shot(
      tester,
      'Online › Noch kein Profil',
      note: 'Erster Besuch: Online-Spiel erklärt, Spielername wählen',
    );
    await tapText(tester, tr('online.choosePlayerName'));
    await tester.enterText(find.byType(TextField).last, 'Anna');
    await settle(tester);
    await shot(
      tester,
      'Online › Server und Name',
      note: 'Serveradresse (nur ohne fest eingebaute Adresse) und Spielername',
    );
    await tapText(tester, tr('online.connect'), rounds: 10);
    await shot(
      tester,
      'Online › Lobby leer',
      note: 'Angemeldet, noch keine Partien und keine offenen Spiele',
    );
  });

  tour('lobby', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await shot(
      tester,
      'Online › Lobby',
      note: 'Eigene Partien: am Zug (2 ungelesene Nachrichten), wartend, im Krieg, Raum, beendet',
    );
    await tester.scrollUntilVisible(
      find.text(tr('online.officialGames')),
      300,
      scrollable: _scroll,
    );
    await tester.drag(_scroll, const Offset(0, -150));
    await settle(tester);
    await shot(
      tester,
      'Online › Lobby › Offizielle & öffentliche Partien',
      note: 'Vom Server betriebene Räume (Standard, Kaiserreich) und offene Partien anderer Spieler',
    );
    await tester.drag(_scroll, const Offset(0, 3000));
    await settle(tester);
    // Leave / delete sit in each row's ⋮ menu (first row: your turn).
    await tapRowMenu(tester, tr('uxl.yourTurn'));
    await tapText(tester, tr('online.leaveGame'), last: true);
    await shot(
      tester,
      'Online › Partie verlassen?',
      note: 'Beim Verlassen einer laufenden Partie übernimmt der Computer das Reich',
    );
    await tapText(tester, tr('cancel'));
    await tapRowMenu(tester, tr('online.waitingJoined', {'n': 3}));
    await tapText(tester, tr('online.deleteGame'), last: true);
    await shot(
      tester,
      'Online › Wartende Partie löschen?',
      note: 'Als Gastgeber einer noch nicht gestarteten Partie',
    );
    await tapText(tester, tr('cancel'));
  });

  tour('lobby error', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await tester.pumpWidget(appA(HomeScreen()));
    await settle(tester, rounds: 10);
    server.down = true;
    await tapText(tester, tr('online'), rounds: 10);
    await shot(
      tester,
      'Online › Server nicht erreichbar',
      note: 'Lobby mit Verbindungsfehler und Wiederholen-Knopf',
    );
  });

  tour('host setup', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await tapText(tester, tr('online.newMatch'), rounds: 6);
    await shot(
      tester,
      'Online › Neue Partie',
      note: 'Partie-Einstellungen und eigenes Reich (Name vorbelegt)',
    );
    await tester.scrollUntilVisible(
      find.text(tr('online.visibility')),
      250,
      scrollable: _scroll,
    );
    await settle(tester);
    await shot(
      tester,
      'Online › Neue Partie › Zeitlimit & Sichtbarkeit',
      note: 'Zug-Zeitlimit, privat (nur mit Code) oder öffentlich, Zugzeit im Krieg',
    );
    await tapText(tester, tr('online.public'));
    await tester.scrollUntilVisible(
      find.text(tr('setup.advancedOptions')),
      250,
      scrollable: _scroll,
    );
    await tapText(tester, tr('setup.advancedOptions'));
    await tester.scrollUntilVisible(
      find.text(tr('setup.aiStrengthLabel')),
      250,
      scrollable: _scroll,
    );
    await tester.drag(_scroll, const Offset(0, -200));
    await settle(tester);
    await shot(
      tester,
      'Online › Neue Partie › Erweiterte Optionen',
      note: 'Kartengröße, Reiche, Computergegner, Ereignis-Jahre',
    );
  });

  tour('join by code', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await tapText(tester, tr('online.joinByCode'), rounds: 6);
    await shot(
      tester,
      'Online › Mit Code beitreten',
      note: 'Raumcode (5 Buchstaben) eingeben, dann eigenes Reich wählen',
    );
    await tester.enterText(find.byType(TextField).first, 'BURGX');
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tester.tap(find.byIcon(Icons.arrow_drop_down).first);
    await settle(tester);
    await shot(
      tester,
      'Online › Mit Code beitreten › Land wählen',
      note: 'Auswahlblatt mit Wappen und Suche; belegte Länder bleiben gelistet, gesperrt mit Grund',
    );
  });

  tour('join public', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await tester.scrollUntilVisible(
      find.text(tr('online.publicGames')),
      300,
      scrollable: _scroll,
    );
    await tester.drag(_scroll, const Offset(0, -200));
    await settle(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, tr('online.join')).last);
    await settle(tester, rounds: 6);
    await shot(
      tester,
      'Online › Öffentlichem Spiel beitreten',
      note: 'Nur das eigene Reich wählen: Name, Geschlecht, Land, Dorf und Farbe',
    );
  });

  Future<void> openMatch(WidgetTester tester, String title) async {
    await tester.scrollUntilVisible(find.text(title), 200, scrollable: _scroll);
    await tapText(tester, title, rounds: 10);
  }

  tour('waiting room host', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await openMatch(tester, tr('online.waitingJoined', {'n': 3}));
    await shot(
      tester,
      'Online › Warteraum (Gastgeber)',
      note: 'Einstellungen, Raumcode zum Teilen, Mitspieler; Gastgeber startet die Partie',
    );
    // Deleting sits in the app bar's ⋮ menu.
    await tester.tap(find.byTooltip(tr('uxl.moreActions')).last);
    await settle(tester);
    await tapText(tester, tr('online.deleteGame'), last: true);
    await shot(
      tester,
      'Online › Warteraum › Partie löschen?',
      note: 'Der Gastgeber löscht eine noch nicht gestartete Partie',
    );
    await tapText(tester, tr('cancel'));
  });

  tour('waiting room guest', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    server.myMatches = [
      {'id': 'GASTX', 'status': 'waiting', 'joined': 3, 'is_creator': false},
    ];
    await openLobby(tester);
    await openMatch(tester, tr('online.waitingJoined', {'n': 3}));
    await tester.drag(_scroll, const Offset(0, -800));
    await settle(tester);
    await shot(
      tester,
      'Online › Warteraum (Mitspieler)',
      note: 'Als Gast: warten, bis der Gastgeber die Partie startet',
    );
  });

  tour('waiting room official', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await openMatch(
      tester,
      '${tr('online.roomBlitz')} · ${tr('online.seatsOf', {'n': 4, 'max': 6})}',
    );
    await shot(
      tester,
      'Online › Warteraum offizieller Raum',
      note: 'Blitz-Raum: startet, wenn voll oder wenn die Frist abläuft',
    );
  });

  tour('waiting room championship', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    server.myMatches = [
      {
        'id': 'WMXXV',
        'status': 'waiting',
        'template': 'championship',
        'joined': 9,
        'seats': 16,
        'auto_start_at': '2027-11-01T17:00:00Z',
      },
    ];
    server.championship = {...?server.championship, 'joined_by_me': true};
    await openLobby(tester);
    await shot(
      tester,
      'Online › Lobby mit WM-Anmeldung',
      note: 'Für die Weltmeisterschaft angemeldet',
    );
    await openMatch(
      tester,
      '${tr('championship.title')} · ${tr('online.seatsOf', {'n': 9, 'max': 16})}',
    );
    await shot(
      tester,
      'Online › Warteraum Weltmeisterschaft',
      note: 'Startet am festen Termin (1. November, 18 Uhr)',
    );
  });

  tour('finished match', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    await openLobby(tester);
    await openMatch(tester, tr('online.finished'));
    await shot(
      tester,
      'Online › Beendete Partie',
      note: 'Partie vorbei: Sieg',
    );
  });

  tour('update required', s04, (tester) async {
    await setUpDevice(tester);
    fillLobby();
    final state = freshGame(slots: [5, 9]);
    server.matchViews['KRONE'] = {
      'id': 'KRONE',
      'status': 'active',
      'your_turn': true,
      'your_slot': 5,
      'update_required': true,
      'server_app_version': '1.0.2',
      'awaited_player_id': 'p1',
      'awaited_slot': 5,
      'creator_id': 'p1',
      'players': [
        {
          'player_id': 'p1',
          'display_name': 'Anna',
          'dynasty_index': 5,
          'controlled_slots': [5],
        },
        {
          'player_id': 'p2',
          'display_name': 'Bernd',
          'dynasty_index': 9,
          'controlled_slots': [9],
        },
      ],
      'settings': _settings,
      'state': gc.visibleStateFor(state, 5).toJson(),
    };
    await openLobby(tester);
    await openMatch(tester, tr('uxl.yourTurn'));
    await shot(
      tester,
      'Online › Update erforderlich',
      note: 'Der Server läuft auf einer neueren Version: erst aktualisieren, dann weiterspielen',
    );
  });

  tour('map viewer', s04, (tester) async {
    await setUpDevice(tester);
    final state = playTurns(freshGame(slots: [5, 9]), 10);
    final session = LocalGameSession('viewer', gc.visibleStateFor(state, 5), saves);
    await tester.pumpWidget(
      appA(
        MapViewerScreen(
          session: session,
          viewerSlot: 5,
          waitingFor: 'Bernd (${realmName(9)}) ${tr('onlineIsPlaying')}',
        ),
      ),
    );
    await waitForMap(tester);
    await settle(tester, rounds: 6);
    await shot(
      tester,
      'Online › Karte ansehen (nicht am Zug)',
      note: 'Nur-Lese-Ansicht von Reich und Karte, während ein anderer Spieler zieht',
    );
  });
}
