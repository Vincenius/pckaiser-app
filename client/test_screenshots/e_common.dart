// Fork E helpers: an in-memory "server" over game_core for online shots.
import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';
import 'package:pckaiser/screens/online_match_screen.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/online_service.dart';

/// A seat of the match: player id, display name, controlled realms.
class Seat {
  Seat(this.id, this.name, this.slots, {this.idle = 0});
  final String id;
  final String name;
  List<int> slots;
  int idle;
}

/// The online server, played by the test: holds the full state and
/// answers each request with the caller's filtered view.
class FakeServer implements ApiClient {
  FakeServer(this.master, this.seats, {required this.me});

  gc.GameState master;
  final List<Seat> seats;
  String me;
  ApiError? error;
  bool updateRequired = false;
  String status = 'active';
  String? winner;
  DateTime? deadline = DateTime.now().toUtc().add(
    const Duration(hours: 17, minutes: 42),
  );
  String creator = 'p1';
  Map<String, dynamic> settings = {
    'turn_timeout_hours': 24,
    'war_round_timeout': 600,
    'reformation_year': 1020,
    'ottoman_year': 1040,
    'war_start_year': 1000,
    'ai_difficulty': 'mittel',
    'map_size': 'gross',
  };

  Seat get mine => seats.firstWhere((s) => s.id == me);
  /// Former realm of an eliminated seat.
  int fallbackSlot = 5;
  int get mySlot => mine.slots.isEmpty ? fallbackSlot : mine.slots.first;

  /// The realm whose input the match awaits.
  int awaitedSlot() {
    if (master.activeWar != null) {
      final acting = gc.warActingSlot(master);
      if (acting != null) return acting;
    }
    return master.currentPlayer;
  }

  Seat? seatOf(int slot) {
    for (final s in seats) {
      if (s.slots.contains(slot)) return s;
    }
    return null;
  }

  Map<String, dynamic> view() {
    final awaited = awaitedSlot();
    final awaitedSeat = seatOf(awaited);
    final visible = gc.visibleStateFor(master, mySlot);
    return {
      'id': 'K7Q2M',
      'status': status,
      'your_turn': status == 'active' && awaitedSeat?.id == me,
      'your_slot': mySlot,
      'creator_id': creator,
      'awaited_player_id': awaitedSeat?.id,
      'awaited_slot': awaited,
      'turn_deadline': deadline?.toIso8601String(),
      'update_required': updateRequired,
      if (updateRequired) 'server_app_version': '1.0.3',
      'winner': winner,
      'settings': settings,
      'players': [
        for (final s in seats)
          {
            'player_id': s.id,
            'display_name': s.name,
            'dynasty_index': s.slots.isEmpty ? 0 : s.slots.first,
            'controlled_slots': s.slots,
            'idle_turns': s.idle,
          },
      ],
      'state': visible.toJson(),
    };
  }

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async {
    if (error case final e?) throw e;
    return view();
  }

  @override
  Future<Map<String, dynamic>> matchChange(
    String matchId,
    String playerId, {
    required int since,
  }) async => view();

  @override
  Future<Map<String, dynamic>> submitAction({
    required String matchId,
    required String playerId,
    required Map<String, dynamic> action,
  }) async {
    final a = gc.PlayerAction.fromJson(action);
    final rng = gc.Rng(master.rngSeed);
    final next = master.copy();
    final events = <gc.GameEvent>[];
    if (a is gc.WarEndRound) {
      gc.endWarRoundFor(next, a.slot, rng, events, askTroopless: true);
      next.events.addAll(events);
    } else {
      try {
        events.addAll(gc.applyActionInPlace(next, a, rng));
        next.events.addAll(events);
      } on gc.ActionException catch (e) {
        throw ApiError(422, e.message);
      }
      if ((a is gc.ResolveDecision || a is gc.WarPrepPlan) &&
          next.activeWar?.phase == gc.WarPhase.preparation) {
        final more = <gc.GameEvent>[];
        gc.resolveWarPreparation(next, rng, more);
        next.events.addAll(more);
      }
    }
    next.rngSeed = rng.seed;
    master = next;
    return {...view(), 'events': events.map((e) => e.toJson()).toList()};
  }

  @override
  Future<Map<String, dynamic>> endTurn({
    required String matchId,
    required String playerId,
    required int turnYear,
    required int turnSlot,
  }) async {
    final ended = gc.completeTurn(master, gc.Rng(master.rngSeed));
    master = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
    return view();
  }

  @override
  Future<Map<String, dynamic>> leaveMatch({
    required String matchId,
    required String playerId,
  }) async => {};

  // --- messages ---------------------------------------------------------
  bool blocked = false;
  int unread = 2;
  final List<Map<String, dynamic>> thread = [
    {
      'id': 1,
      'mine': false,
      'text': 'Hallo Anna! Wollen wir ein Bündnis gegen Bayern schließen?',
      'at': '2026-12-03T10:00:00Z',
    },
    {
      'id': 2,
      'mine': true,
      'text': 'Gern – aber nur, wenn du mir 300 Taler schickst.',
      'at': '2026-12-03T10:04:00Z',
    },
    {
      'id': 3,
      'mine': false,
      'text': 'Abgemacht. Kommt nächste Runde.',
      'at': '2026-12-03T10:12:00Z',
    },
  ];
  final List<Map<String, dynamic>> group = [
    {
      'id': 7,
      'mine': false,
      'text': 'Wer greift als Nächstes an?',
      'at': '2026-12-03T09:00:00Z',
      'ref': 'r3',
      'name': 'Clara',
      'slot': 3,
    },
    {
      'id': 8,
      'mine': true,
      'text': 'Ich jedenfalls nicht.',
      'at': '2026-12-03T09:05:00Z',
    },
  ];

  @override
  Future<Map<String, dynamic>> inbox(String matchId, String playerId) async {
    if (error case final e?) throw e;
    return {
      'unread': unread,
      'group': {
        'ref': 'all',
        'players': seats.length,
        'unread': 0,
        'last': 'Wer greift als Nächstes an?',
        'last_at': '2026-12-03T09:00:00Z',
        'last_name': 'Clara',
      },
      'contacts': [
        for (final (i, s) in seats.where((s) => s.id != me).indexed)
          {
            'ref': 'r${s.id}',
            'name': s.name,
            'slot': s.slots.isEmpty ? 0 : s.slots.first,
            'order': i + 1,
            'unread': i == 0 ? unread : 0,
            'blocked': false,
            'last': i == 0 ? 'Abgemacht. Kommt nächste Runde.' : null,
            'last_at': i == 0 ? '2026-12-03T10:12:00Z' : null,
          },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> conversation(
    String matchId,
    String playerId,
    String ref,
  ) async {
    if (ref == 'all') {
      return {
        'blocked': false,
        'group': true,
        'players': seats.length,
        'messages': group,
      };
    }
    unread = 0;
    return {'blocked': blocked, 'messages': [...thread]};
  }

  @override
  Future<Map<String, dynamic>> sendMessage({
    required String matchId,
    required String playerId,
    required String ref,
    required String text,
  }) async {
    final list = ref == 'all' ? group : thread;
    list.add({
      'id': list.length + 10,
      'mine': true,
      'text': text,
      'at': '2026-12-03T10:20:00Z',
    });
    return conversation(matchId, playerId, ref);
  }

  @override
  Future<Map<String, dynamic>> blockPlayer({
    required String matchId,
    required String playerId,
    required String ref,
    required bool blocked,
  }) async {
    this.blocked = blocked;
    return conversation(matchId, playerId, ref);
  }

  @override
  Future<Map<String, dynamic>> reportPlayer({
    required String matchId,
    required String playerId,
    required String ref,
    required String reason,
    required String comment,
    int? messageId,
  }) async => {'reported': true};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeService implements OnlineService {
  FakeService(this.server);
  final FakeServer server;
  @override
  ApiClient get api => server;
  @override
  String? get playerId => server.me;
  @override
  String? get displayName => server.mine.name;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A modern game with human seats on [slots], war allowed from the start.
gc.GameState onlineGame(List<int> slots, {int seed = 7, int years = 0}) {
  const names = [
    'Anna', 'Bernd', 'Clara', 'Dieter', 'Emil', 'Frida', 'Gustav', 'Hanna',
  ];
  var state = gc.newGame(
    gc.GameSetup(
      humans: [
        for (final (i, slot) in slots.indexed)
          gc.HumanPlayerSetup(
            founderName: names[i],
            gender: i.isEven ? 1 : 0,
            countrySlot: slot,
            dorfName: '${names[i]}dorf',
          ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      warStartYear: 1000,
      seed: seed,
    ),
  );
  state = gc.startGame(state, gc.Rng(state.rngSeed)).state;
  if (state.dynasty(state.currentPlayer).status != gc.DynastyStatus.human) {
    state = gc.advanceUntilHuman(state, gc.Rng(state.rngSeed)).state;
  }
  for (var i = 0; i < years * slots.length && state.activeWar == null; i++) {
    final ended = gc.completeTurn(state, gc.Rng(state.rngSeed));
    if (ended.state.activeWar != null) break;
    state = gc.advanceUntilHuman(ended.state, gc.Rng(ended.state.rngSeed)).state;
  }
  state.pendingDecisions.clear();
  return state;
}

/// Opens the match screen of [server] for its current `me`.
Widget matchScreen(FakeServer server) =>
    OnlineMatchScreen(service: FakeService(server), matchId: 'K7Q2M');

/// Waits until a Flame map (any) has loaded.
Future<MapGame?> waitForAnyMap(WidgetTester tester) async {
  MapGame? game;
  for (var i = 0; i < 600 && (game == null || !game.isLoaded); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    final widgets = find.byType(GameWidget<MapGame>).evaluate();
    if (widgets.isNotEmpty) {
      game = (widgets.first.widget as GameWidget<MapGame>).game;
    }
  }
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return game;
}

/// Closes open dialogs by tapping the last button INSIDE the top-most
/// dialog (never something underneath while it fades out).
Future<void> closeDialogs(WidgetTester tester, {int max = 15}) async {
  for (var i = 0; i < max; i++) {
    for (var r = 0; r < 6; r++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final dialogs = find.byType(Dialog);
    if (dialogs.evaluate().isEmpty) return;
    final buttons = find.descendant(
      of: dialogs.last,
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );
    if (buttons.evaluate().isEmpty) return;
    await tester.tap(buttons.last, warnIfMissed: false);
  }
}
