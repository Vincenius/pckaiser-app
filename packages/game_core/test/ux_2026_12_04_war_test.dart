import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'war_test.dart' show completePreparation;

/// UX test round 2026-12-04: bookkeeping around wars, elections and
/// marriages — new events and messages, no rule change.
GameState _game(
    {List<int> humans = const [1, 2], Ruleset ruleset = Ruleset.modern}) {
  final state = startGame(
          newGame(GameSetup(
            humans: [
              for (final slot in humans)
                HumanPlayerSetup(
                    founderName: 'M$slot',
                    gender: 0,
                    countrySlot: slot,
                    dorfName: 'D$slot'),
            ],
            reformationYear: 1020,
            ottomanYear: 1040,
            seed: 2026,
            ruleset: ruleset,
          )),
          Rng(7))
      .state;
  state.year = 1010;
  return state;
}

/// Arms [slots] with one unit each and gives slot 2 a tile next to slot 1.
void _armAndBorder(GameState state, List<int> slots) {
  for (final slot in slots) {
    final realm = state.realm(slot);
    realm.treasury = 10000;
    realm.troops.add(Troop(
      name: 'Heer$slot',
      men: 50,
      troopClass: TroopClass.infanterie,
      quality: TroopQuality.regular,
      garrisonCounted: false,
      x: realm.capitalX,
      y: realm.capitalY,
    ));
  }
  final map = state.map;
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      if (map.ownerAt(x, y) != World.niemand || map.isWaterAt(x, y)) continue;
      for (final (dx, dy) in const [(-1, 0), (1, 0), (0, 1), (0, -1)]) {
        if (map.inBounds(x + dx, y + dy) && map.ownerAt(x + dx, y + dy) == 1) {
          map.owner[map.index(x, y)] = 2;
          state.realm(2).tileCount[Building.none]++;
          return;
        }
      }
    }
  }
}

void main() {
  test('an AI finalist bribing a human elector tells the elector', () {
    var told = 0;
    for (var seed = 1; seed < 40; seed++) {
      final state = _game(humans: [1]);
      final finalist = state.realm(3).rulerId!;
      final rival = state.realm(4).rulerId!;
      final elector = state.realm(1).rulerId!;
      state.realm(3).treasury = 5000;
      state.realm(4).treasury = 0;
      state.activeElection = ActiveElection(
        office: Office.kaiser,
        finalistIds: [finalist, rival],
        electorIds: [elector],
      );
      final before = state.realm(1).treasury;
      final events = <GameEvent>[];
      advanceElection(state, Rng(seed), events);
      final gained = state.realm(1).treasury - before;
      final notes = events.where((e) => e.type == 'bribeReceived').toList();
      if (gained == 0) {
        expect(notes, isEmpty);
        continue;
      }
      told++;
      expect(notes, hasLength(1));
      expect(notes.single.slot, 1);
      expect(notes.single.visibility, EventVisibility.owner);
      expect(notes.single.payload['amount'], gained);
      expect(notes.single.payload['name'], state.persons[finalist]!.name);
    }
    expect(told, greaterThan(0), reason: 'some seed must bribe');
  });

  test('an AI that refuses peace says so to the human side', () {
    final state = _game(humans: [1]);
    _armAndBorder(state, [1, 2]);
    startWar(state, 1, 2, Rng(1));
    completePreparation(state);
    final war = state.activeWar!;
    expect(war.phase, WarPhase.rounds);
    applyActionInPlace(state, WarPeaceWish(slot: 1, wantsPeace: true), Rng(1));
    final events = <GameEvent>[];
    endWarRoundFor(state, 1, Rng(3), events);
    // An AI defender with equal forces and an attacker without points
    // has no reason to agree (war-end rules).
    expect(state.activeWar, isNotNull);
    final refusal = events.singleWhere((e) => e.type == 'peaceDeclined');
    expect(refusal.slot, 2);
    expect(refusal.participants, [1]);
  });

  group('a troopless human side', () {
    late GameState state;

    setUp(() {
      state = _game();
      _armAndBorder(state, [1, 2]);
      startWar(state, 1, 2, Rng(1));
      completePreparation(state);
      state.realm(2).troops.clear();
      state.rebuildTroopMarkers();
    });

    test('is skipped at once without askTroopless (online)', () {
      endWarRoundFor(state, 1, Rng(3), []);
      final war = state.activeWar;
      expect(war == null || warActingSlot(state) != 2, isTrue);
    });

    test('is asked once locally, then skipped with its peace wish', () {
      endWarRoundFor(state, 1, Rng(3), [], askTroopless: true);
      final war = state.activeWar!;
      expect(warActingSlot(state), 2, reason: 'the defender is awaited');
      expect(war.trooplessPeace, isEmpty);

      applyActionInPlace(
          state, WarPeaceWish(slot: 2, wantsPeace: true), Rng(1));
      endWarRoundFor(state, 2, Rng(4), [], askTroopless: true);
      expect(state.activeWar!.trooplessPeace[2], isTrue);

      // Next round the attacker ends; the defender is skipped and its wish
      // is repeated for that round.
      expect(warActingSlot(state), 1);
      applyActionInPlace(
          state, WarPeaceWish(slot: 1, wantsPeace: true), Rng(1));
      final events = <GameEvent>[];
      endWarRoundFor(state, 1, Rng(5), events, askTroopless: true);
      expect(events.map((e) => e.type), contains('peaceAgreed'));
    });

    test('survives a JSON round trip', () {
      state.activeWar!.trooplessPeace[2] = true;
      final back = ActiveWar.fromJson(state.activeWar!.toJson());
      expect(back.trooplessPeace, {2: true});
      expect(
          ActiveWar.fromJson({'attackerSlot': 1, 'defenderSlot': 2})
              .trooplessPeace,
          isEmpty);
    });
  });

  test('marriage odds come from the engine constants', () {
    final state = _game(humans: [1]);
    final ai = state.person(state.realm(3).rulerId)!;
    final human = state.person(state.realm(1).rulerId)!;
    expect(marriageAcceptPercent(state, ai), 25);
    expect(marriageAcceptPercent(state, human), isNull);
    expect(commonerAcceptPercent(state), 100);
    expect(commonerAcceptPercent(_game(ruleset: Ruleset.classic)), 25);
  });
}
