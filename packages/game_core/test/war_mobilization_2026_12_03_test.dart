import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Fair start of human-vs-human wars (2026-12-03, user request): a defender
/// who has not moved this year gets its upkeep before the war, and both
/// sides may mobilize during the preparation window.
void main() {
  test('a defender still to move gets its upkeep early, and only once', () {
    final state = _game(currentPlayer: 1);
    final defender = state.realm(2)
      ..recruitedThisTurn = 80
      ..treasury = 1000;
    final events = <GameEvent>[];
    startWar(state, 1, 2, Rng(1), events: events);

    expect(events.where((e) => e.type == 'turnUpkeep' && e.slot == 2),
        hasLength(1));
    expect(defender.treasury, isNot(1000));
    expect(defender.recruitedThisTurn, 0, reason: 'a fresh levy');

    state.activeWar = null;
    state.pendingDecisions.clear();
    defender.recruitedThisTurn = 30;
    final treasury = defender.treasury;
    final turn = completeTurn(state, Rng(2));
    expect(turn.state.currentPlayer, 2);
    expect(turn.events.where((e) => e.type == 'turnUpkeep' && e.slot == 2),
        isEmpty);
    expect(turn.state.realm(2).treasury, treasury);
    expect(turn.state.realm(2).recruitedThisTurn, 30,
        reason: 'the levy of the year is not granted twice');

    // Next year everything is normal again.
    final next = turn.state..year += 1;
    next.currentPlayer = 1;
    expect(
        completeTurn(next, Rng(3))
            .events
            .where((e) => e.type == 'turnUpkeep' && e.slot == 2),
        hasLength(1));
  });

  test('a second attacker in the same year brings no second income', () {
    final state = _game(currentPlayer: 1);
    startWar(state, 1, 2, Rng(1));
    state.activeWar = null;
    state.pendingDecisions.clear();
    final defender = state.realm(2)..recruitedThisTurn = 30;
    final treasury = defender.treasury;
    final events = <GameEvent>[];
    startWar(state, 1, 2, Rng(2), events: events);
    expect(events.where((e) => e.type == 'turnUpkeep'), isEmpty);
    expect(defender.treasury, treasury);
    expect(defender.recruitedThisTurn, 30);
  });

  test('a defender that already moved gets nothing early', () {
    final state = _game(currentPlayer: 2);
    state.realm(1).recruitedThisTurn = 80;
    final events = <GameEvent>[];
    startWar(state, 2, 1, Rng(1), events: events);
    expect(events.where((e) => e.type == 'turnUpkeep'), isEmpty);
    expect(state.realm(1).recruitedThisTurn, 80);
    expect(state.realm(1).earlyUpkeepYear, 0);
  });

  test('wars against the computer and classic games are unchanged', () {
    final ai = _game(currentPlayer: 1);
    ai.dynasty(2).status = DynastyStatus.ai;
    startWar(ai, 1, 2, Rng(1));
    expect(ai.realm(2).earlyUpkeepYear, 0);
    expect(mayMobilize(ai, 1), isFalse);

    final classic = _game(currentPlayer: 1, ruleset: Ruleset.classic);
    startWar(classic, 1, 2, Rng(1));
    expect(classic.realm(2).earlyUpkeepYear, 0);
    expect(classic.activeWar!.phase, WarPhase.preparation);
    expect(() => applyAction(classic, _hire(2), Rng(1)),
        throwsA(isA<ActionException>()));
  });

  test('both sides mobilize until the rounds begin', () {
    final state = _game(currentPlayer: 1);
    startWar(state, 1, 2, Rng(1));
    for (final slot in [1, 2]) {
      applyActionInPlace(state, _hire(slot), Rng(1));
      applyActionInPlace(
          state, ReinforceTroop(slot: slot, unitIndex: 0, men: 5), Rng(1));
      applyActionInPlace(
          state,
          RecruitTroops(
              slot: slot,
              men: 10,
              troopClass: TroopClass.infanterie,
              name: 'Neu'),
          Rng(1));
      final own = state.realm(slot).troops.length - 1;
      applyActionInPlace(
          state, DrillTroop(slot: slot, unitIndex: own), Rng(1));
      applyActionInPlace(
          state,
          TrainTroop(
              slot: slot, unitIndex: own, troopClass: TroopClass.kavallerie),
          Rng(1));
    }
    expect(state.realm(1).troops.last.stance, TroopStance.attack);
    expect(state.realm(2).troops.last.stance, TroopStance.holdPosition);

    // Merging, disbanding and renaming stay closed.
    expect(() => applyAction(state, DisbandTroop(slot: 2, unitIndex: 0), Rng(1)),
        throwsA(isA<ActionException>()));
    // A relocation in the window is where the unit returns to.
    final map = state.map;
    final (x, y) = _ownTile(state, 2);
    applyActionInPlace(
        state, MoveTroop(slot: 2, unitIndex: 0, x: x, y: y), Rng(1));
    expect(map.ownerAt(x, y), 2);

    beginWarRounds(state, Rng(1));
    final war = state.activeWar!;
    for (final slot in [1, 2]) {
      final troops = state.realm(slot).troops;
      expect(war.snapshots[slot], hasLength(troops.length));
      expect(war.movesLeft[slot], hasLength(troops.length));
    }
    expect((war.snapshots[2]!.first.x, war.snapshots[2]!.first.y), (x, y));
    expect(() => applyAction(state, _hire(2), Rng(1)),
        throwsA(isA<ActionException>()));
  });

  test('an open gift arrives when the rounds begin, with starting orders', () {
    final state = _game(currentPlayer: 1);
    state.pendingDecisions.add(PendingDecision(
      id: 'gift',
      type: 'troopTransfer',
      decidingSlot: 1,
      payload: {
        'sourceSlot': 3,
        'sourceTroop': (Troop(
          id: state.nextUnitId++,
          name: 'Geschenk',
          men: 10,
          troopClass: TroopClass.infanterie,
          quality: TroopQuality.soeldner,
          garrisonCounted: false,
          x: 0,
          y: 0,
        )..plunderedThisRound = true)
            .toJson(),
      },
    ));
    startWar(state, 1, 2, Rng(1));
    expect(state.pendingDecisions.map((d) => d.id), contains('gift'));
    beginWarRounds(state, Rng(1));
    expect(state.pendingDecisions.map((d) => d.id), isNot(contains('gift')));
    final gift = state.realm(1).troops.singleWhere((t) => t.name == 'Geschenk');
    expect(gift.stance, TroopStance.attack);
    expect(gift.plunderedThisRound, isFalse);
  });

  test('earlyUpkeepYear survives save and load', () {
    final state = _game(currentPlayer: 1);
    startWar(state, 1, 2, Rng(1));
    expect(GameState.fromJson(state.toJson()).realm(2).earlyUpkeepYear, 1010);
    expect(state.copy().realm(2).earlyUpkeepYear, 1010);
  });
}

HireSoeldner _hire(int slot) => HireSoeldner(slot: slot, men: 10, name: 'S');

(int, int) _ownTile(GameState state, int slot) {
  final realm = state.realm(slot);
  for (var y = 0; y < state.map.height; y++) {
    for (var x = 0; x < state.map.width; x++) {
      if (state.map.ownerAt(x, y) == slot &&
          !state.map.isWaterAt(x, y) &&
          (x, y) != (realm.capitalX, realm.capitalY)) {
        return (x, y);
      }
    }
  }
  throw StateError('no tile');
}

GameState _game({
  required int currentPlayer,
  Ruleset ruleset = Ruleset.modern,
}) {
  final state = startGame(
    newGame(GameSetup(
      humans: [
        for (final slot in [1, 2])
          HumanPlayerSetup(
              founderName: 'Mensch$slot',
              gender: 0,
              countrySlot: slot,
              dorfName: 'Stadt$slot'),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 2026,
      ruleset: ruleset,
    )),
    Rng(7),
  ).state;
  state.year = 1010;
  state.currentPlayer = currentPlayer;
  for (final slot in [1, 2]) {
    final realm = state.realm(slot);
    realm.treasury = 10000;
    realm.towns.first.troopCapacity = 300;
    realm.troopCapacity = 300;
    realm.troops.add(Troop(
        name: 'Heer$slot',
        men: 100,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.soeldner,
        garrisonCounted: false,
        x: realm.capitalX,
        y: realm.capitalY));
  }
  return state;
}
