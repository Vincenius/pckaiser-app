import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Player statistics and achievements (2026-12-05): the tracker counts a
/// player's own events once per game, takes one snapshot per in-game year
/// and unlocks achievement tiers from the totals.
void main() {
  const date = '2026-12-05';

  GameState twoHumans({AiDifficulty ai = AiDifficulty.mittel}) => startGame(
          newGame(GameSetup(
            humans: [
              HumanPlayerSetup(
                  founderName: 'Anna', gender: 1, countrySlot: 1, dorfName: ''),
              HumanPlayerSetup(
                  founderName: 'Bert', gender: 0, countrySlot: 2, dorfName: ''),
            ],
            reformationYear: 1020,
            ottomanYear: 1040,
            aiDifficulty: ai,
            seed: 77,
          )),
          Rng(77))
      .state;

  StatsUpdate track(PlayerStats stats, GameState state,
          {int player = 0, StatsContext context = const StatsContext()}) =>
      recordStats(stats, state,
          gameKey: state.gameId,
          seat: StatsSeat.human(player),
          context: context,
          date: date);

  void addEvent(GameState state, int slot, String type,
      [Map<String, dynamic> payload = const {}]) {
    state.events.add(GameEvent(
      year: state.year,
      slot: slot,
      type: type,
      visibility: EventVisibility.public,
      payload: payload,
    ));
  }

  test('counts recruits and reinforcements of the own seat only', () {
    var state = twoHumans();
    state.realm(1).treasury = 100000;
    state.realm(2).treasury = 100000;
    state =
        applyAction(state, HireSoeldner(slot: 1, men: 50, name: 'A'), Rng(1))
            .state;
    final unit = state.realm(1).troops.length - 1;
    state = applyAction(
            state,
            ReinforceTroop(slot: 1, unitIndex: unit, men: 20),
            Rng(state.rngSeed))
        .state;
    final mine = track(PlayerStats(), state).stats;
    expect(mine.counter(StatKey.menRecruited), 70);
    final theirs = track(PlayerStats(), state, player: 1).stats;
    expect(theirs.counter(StatKey.menRecruited), 0);
  });

  test('a game is never counted twice: reloads and copies add nothing', () {
    final state = twoHumans();
    state.realm(1).treasury = 100000;
    final recruited =
        applyAction(state, HireSoeldner(slot: 1, men: 40, name: 'A'), Rng(1))
            .state;
    var stats = track(PlayerStats(), recruited).stats;
    stats = track(stats, recruited).stats;
    // A copied save slot carries the same game id.
    final copy = GameState.fromJson(
        jsonDecode(jsonEncode(recruited.toJson())) as Map<String, dynamic>);
    expect(copy.gameId, recruited.gameId);
    stats = track(stats, copy).stats;
    expect(stats.counter(StatKey.menRecruited), 40);
  });

  test('older saves get a stable id from their terrain', () {
    final json = twoHumans().toJson()..remove('gameId');
    final a = GameState.fromJson(json);
    final b = GameState.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>);
    expect(a.gameId, startsWith('m80x44-'));
    expect(a.gameId, b.gameId);
    expect(GameState.fromJson(a.toJson()).gameId, a.gameId);
  });

  test('a game counts as played after ten years, once', () {
    final state = twoHumans();
    var stats = track(PlayerStats(), state).stats;
    expect(stats.counter(StatKey.gamesPlayed), 0);
    state.year += minYearsForPlayed;
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.gamesPlayed), 1);
    expect(stats.counter(StatKey.yearsPlayed), minYearsForPlayed);
    state.year += 5;
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.gamesPlayed), 1);
  });

  test('a peaceful win unlocks "Erster Sieg" and "Friedensfürst"', () {
    final state = twoHumans();
    var stats = track(PlayerStats(), state).stats;
    addEvent(state, 1, 'gameWon');
    final update = track(stats, state);
    stats = update.stats;
    expect(stats.counter(StatKey.gamesWon), 1);
    expect(stats.counter(StatKey.gamesFinished), 1);
    expect(stats.counter(StatKey.peacefulWins), 1);
    expect(update.unlocked.map((u) => u.key),
        containsAll(['firstWin.1', 'friedensfuerst.1']));
    expect(stats.unlocked['firstWin.1'], date);
    // The loser's view: finished, not won.
    final other = track(PlayerStats(), state, player: 1).stats;
    expect(other.counter(StatKey.gamesFinished), 1);
    expect(other.counter(StatKey.gamesWon), 0);
    // A finished game counts nothing more.
    addEvent(state, 1, 'troopsRecruited', {'men': 500});
    expect(track(stats, state).stats.counter(StatKey.menRecruited), 0);
  });

  test('feat wins need more than the easy AI', () {
    final state = twoHumans(ai: AiDifficulty.leicht);
    addEvent(state, 1, 'gameWon');
    final stats = track(PlayerStats(), state).stats;
    expect(stats.counter(StatKey.gamesWon), 1);
    expect(stats.counter(StatKey.peacefulWins), 0);
  });

  test('"Der letzte Ritter" survives no conversion to Islam (2026-12-06)', () {
    // A King converting to Islam is reset to Scheich (9), numerically above
    // every Christian class: it must not count as never having climbed.
    final state = twoHumans();
    state.realm(1).titleClass = 8;
    var stats = track(PlayerStats(), state).stats;
    expect(stats.counter(StatKey.topTitles), 1);
    switchTitleLadder(state.realm(1), Religion.moslemisch);
    expect(baseTitleClass(state.realm(1).titleClass), 9);
    state.year += 1;
    stats = track(stats, state).stats;
    addEvent(state, 1, 'gameWon');
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.gamesWon), 1);
    expect(stats.counter(StatKey.knightWins), 0);
    expect(stats.counter(StatKey.topTitles), 1);

    // A Scheich who never climbed still earns it.
    final muslim = twoHumans();
    switchTitleLadder(muslim.realm(1), Religion.moslemisch);
    addEvent(muslim, 1, 'gameWon');
    expect(
        track(PlayerStats(), muslim).stats.counter(StatKey.knightWins), 1);
  });

  test('tribute paid is no income; the crown pot taken is (2026-12-06)', () {
    final state = twoHumans();
    var stats = track(PlayerStats(), state).stats;
    final before = stats.counter(StatKey.goldEarned);
    addEvent(state, 1, 'turnUpkeep',
        {'tax': 100, 'tribute': 10, 'harborIncome': 5, 'wages': 40});
    addEvent(state, 1, 'tributeCollected', {'amount': 300, 'office': 'kaiser'});
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.goldEarned) - before, 405);
  });

  test('a Kaiserreich room win is a trophy', () {
    final state = twoHumans();
    addEvent(state, 1, 'gameWon');
    final stats = track(PlayerStats(), state,
            context: const StatsContext(
                mode: StatsMode.online, roomTemplate: 'kaiserreich'))
        .stats;
    expect(stats.counter(StatKey.kaiserreichWins), 1);
  });

  test('war feats: Blitzkrieg and David gegen Goliath', () {
    final state = twoHumans();
    var stats = track(PlayerStats(), state).stats;
    addEvent(state, 1, 'warDeclared',
        {'targetSlot': 5, 'attackerMen': 100, 'defenderMen': 250});
    // Winter ends the war first, then the points settle it.
    addEvent(state, 1, 'winterEndsWar', {'attackerSlot': 1, 'defenderSlot': 5});
    addEvent(state, 1, 'warWon', {
      'loserSlot': 5,
      'claim': 1000,
      'summary': {'attackerSlot': 1, 'defenderSlot': 5, 'rounds': 3},
    });
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.warsDeclared), 1);
    expect(stats.counter(StatKey.warsWon), 1);
    expect(stats.counter(StatKey.blitzWins), 1);
    expect(stats.counter(StatKey.davidWins), 1);
    expect(stats.record(RecordKey.warsInGame), 1);
  });

  test('battles count losses on the right side', () {
    final state = twoHumans();
    addEvent(state, 7, 'battle', {
      'defenderSlot': 1,
      'attackerLosses': 30,
      'defenderLosses': 12,
      'attackerWon': false,
    });
    final stats = track(PlayerStats(), state).stats;
    expect(stats.counter(StatKey.battles), 1);
    expect(stats.counter(StatKey.battlesWon), 1);
    expect(stats.counter(StatKey.menLost), 12);
    expect(stats.counter(StatKey.enemiesKilled), 30);
  });

  test('yearly snapshot: army record and Kaiser years', () {
    final state = twoHumans();
    state.kaiserId = state.realm(1).rulerId;
    final stats = track(PlayerStats(), state).stats;
    expect(stats.record(RecordKey.maxArmy), state.realm(1).armySize);
    expect(stats.counter(StatKey.kaiserYears), 1);
    expect(stats.record(RecordKey.kaiserYearsInGame), 1);
  });

  test('losing every realm ends the game for the player', () {
    final state = twoHumans();
    var stats = track(PlayerStats(), state).stats;
    state.dynasty(1).status = DynastyStatus.ai;
    state.dynasty(1).humanPlayer = null;
    stats = track(stats, state).stats;
    expect(stats.counter(StatKey.gamesFinished), 1);
    expect(stats.counter(StatKey.gamesPlayed), 1);
    expect(stats.counter(StatKey.gamesWon), 0);
  });

  test('leaving closes the game, lost; early leaves are not "played" '
      '(2026-12-06)', () {
    StatsUpdate leave(PlayerStats stats, GameState state) => recordStats(
        stats, state,
        gameKey: state.gameId,
        seat: const StatsSeat.human(0),
        date: date,
        left: true);

    final early = twoHumans();
    var stats = track(PlayerStats(), early).stats;
    stats = leave(stats, early).stats;
    expect(stats.counter(StatKey.gamesFinished), 1);
    expect(stats.counter(StatKey.gamesWon), 0);
    expect(stats.counter(StatKey.gamesPlayed), 0,
        reason: 'joining and leaving must not farm "Veteran"');
    expect(leave(stats, early).stats.counter(StatKey.gamesFinished), 1,
        reason: 'a closed game stays closed');

    final late = twoHumans();
    stats = track(PlayerStats(), late).stats;
    late.year += minYearsForPlayed + 2;
    stats = leave(stats, late).stats;
    expect(stats.counter(StatKey.gamesPlayed), 1);
    expect(stats.counter(StatKey.gamesFinished), 1);
    expect(stats.record(RecordKey.longestGame), minYearsForPlayed + 2);
  });

  test('tiers unlock in order and merge sums counters', () {
    final a = PlayerStats()..add(StatKey.menRecruited, 9000);
    final b = PlayerStats()..add(StatKey.menRecruited, 2000);
    b.unlocked['feldherr.1'] = '2026-01-01';
    final merged = a.merge(b);
    final feldherr = achievementById('feldherr')!;
    expect(merged.counter(StatKey.menRecruited), 11000);
    expect(feldherr.tierReached(merged), 2);
    expect(merged.unlocked['feldherr.1'], '2026-01-01');
    final fresh = unlockReached(merged, date);
    expect(fresh.map((u) => u.key), ['feldherr.2']);
  });

  test('JSON round trip keeps counters, records, unlocks and trackers', () {
    final state = twoHumans();
    state.realm(1).treasury = 100000;
    final s =
        applyAction(state, HireSoeldner(slot: 1, men: 40, name: 'A'), Rng(1))
            .state;
    final stats = track(PlayerStats(), s).stats;
    final back = PlayerStats.fromJson(
        jsonDecode(jsonEncode(stats.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), stats.toJson());
    expect(back.games[s.gameId]!.cursor, s.prunedEventCount + s.events.length);
    expect(stats.toPublicJson().containsKey('games'), isFalse);
  });

  test('every achievement has ascending tiers and a unique id', () {
    final ids = <String>{};
    for (final a in achievements) {
      expect(ids.add(a.id), isTrue, reason: a.id);
      for (var i = 1; i < a.tiers.length; i++) {
        expect(a.tiers[i], greaterThan(a.tiers[i - 1]), reason: a.id);
      }
    }
  });

  test('an all-AI century tracks without errors and stays bounded', () {
    var state = startGame(
            newGame(GameSetup(
                humans: const [],
                reformationYear: 1020,
                ottomanYear: 1040,
                seed: 5)),
            Rng(5))
        .state;
    var stats = PlayerStats();
    while (state.year < 1030) {
      final slot = state.currentPlayer;
      if (!state.realm(slot).isVacant) {
        state = runAiTurn(state, slot, Rng(state.rngSeed)).state;
      }
      state = completeTurn(state, Rng(state.rngSeed)).state;
      if (slot == 1) {
        stats = recordStats(stats, state,
                gameKey: 'g', seat: const StatsSeat.realm(1), date: date)
            .stats;
      }
    }
    expect(stats.counter(StatKey.yearsPlayed), greaterThan(20));
    expect(stats.counter(StatKey.goldEarned), greaterThan(0));
    expect(jsonEncode(stats.toJson()).length, lessThan(4000));
  });
}
