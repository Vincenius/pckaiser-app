import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Review 2026-12-05 (visibility, dynasty, events, setup, AI).
void main() {
  late GameState state;

  setUp(() {
    state = newGame(GameSetup(
      humans: [
        HumanPlayerSetup(
            founderName: 'Anna', gender: 1, countrySlot: 1, dorfName: 'A'),
        HumanPlayerSetup(
            founderName: 'Berta', gender: 1, countrySlot: 2, dorfName: 'B'),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 5,
    ));
  });

  group('spectator view (a seat that rules no realm any more)', () {
    test('keeps public events and redacts private ones in place', () {
      state.events.addAll([
        GameEvent(
            year: 1012,
            slot: 2,
            type: 'intelGathered',
            visibility: EventVisibility.owner,
            payload: const {'targetSlot': 1, 'treasury': 990}),
        GameEvent(
            year: 1012,
            slot: 2,
            type: 'missionFailed',
            visibility: EventVisibility.participants,
            participants: const [2, 1]),
        GameEvent(
            year: 1012,
            slot: 2,
            type: 'gameWon',
            visibility: EventVisibility.public,
            payload: const {'sourceSlot': 2}),
      ]);

      final view = visibleStateForSpectator(state);
      expect(view.events, hasLength(state.events.length),
          reason: 'redaction keeps the absolute event positions');
      final tail = view.events.sublist(view.events.length - 3);
      expect(tail.map((e) => e.type), ['redacted', 'redacted', 'gameWon'],
          reason: 'without the public game end a lost seat never sees the '
              'match finish');
      expect(tail.first.payload, isEmpty);
      expect(tail.last.payload['sourceSlot'], 2);
      expect(view.rngSeed, 0);
      expect(view.realm(1).treasury, 0, reason: 'every realm stays foreign');
      expect(view.realm(2).treasury, 0);
    });

    test('still strips war losses from a public war summary', () {
      state.events.add(GameEvent(
        year: 1012,
        slot: 2,
        type: 'warWon',
        visibility: EventVisibility.public,
        payload: {
          'loserSlot': 1,
          'summary': {
            'attackerSlot': 2,
            'defenderSlot': 1,
            'battles': 3,
            'attackerMenLost': 40,
            'defenderMenLost': 60,
          },
        },
      ));

      final summary = (visibleStateForSpectator(state).events.last
              .payload['summary'] as Map)
          .cast<String, dynamic>();
      expect(summary['battles'], 3);
      expect(summary.containsKey('attackerMenLost'), isFalse);
      expect(summary.containsKey('defenderMenLost'), isFalse);
    });
  });

  test('an earthquake that razes a devastated field clears its fallow timer',
      () {
    // Like a demolition: a field built on the tile later must not inherit
    // the war devastation of the field the quake destroyed.
    state.year = 1010;
    final map = state.map;
    final field = [
      for (var i = 0; i < map.terrain.length; i++)
        if (map.owner[i] == 1 &&
            (map.building[i] == Building.kornfeld ||
                map.building[i] == Building.weide))
          i,
    ].first;
    map.devastatedUntil[field] = 1015;

    runWorldEvents(state, _QuakeRng(field % map.width, field ~/ map.width),
        <GameEvent>[]);

    expect(map.building[field], Building.none);
    expect(map.owner[field], World.niemand);
    expect(map.devastatedUntil[field], 0);
  });
}

/// Scripted dice: the 1-in-10 earthquake strikes at ([x],[y]) and hits
/// every tile in reach; all other rolls come up 0.
class _QuakeRng extends Rng {
  _QuakeRng(this.x, this.y) : super(1);

  final int x;
  final int y;
  var _calls = 0;

  @override
  int nextInt(int n) {
    final call = _calls++;
    if (call == 0) return 0; // the quake roll
    if (call == 1) return x;
    if (call == 2) return y;
    return n == 2 ? 1 : 0;
  }
}
