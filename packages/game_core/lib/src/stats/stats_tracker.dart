import '../rules/titles.dart';
import '../state/ai_difficulty.dart';
import '../state/constants.dart';
import '../state/dynasty.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/map_size.dart';
import '../state/ruleset.dart';
import 'achievements.dart';
import 'player_stats.dart';

/// Whose statistics a tracker run collects.
abstract class StatsSeat {
  const StatsSeat();

  /// A human player by number (0-based, `Dynasty.humanPlayer`): every realm
  /// that player controls, conquered or inherited ones included.
  const factory StatsSeat.human(int humanPlayer) = _HumanSeat;

  /// One realm slot, whoever rules it — the achievement simulation
  /// (`tool/achievement_sim.dart`) tracks AI realms this way.
  const factory StatsSeat.realm(int slot) = _RealmSeat;

  Set<int> slotsIn(GameState state);
}

class _HumanSeat extends StatsSeat {
  const _HumanSeat(this.humanPlayer);

  final int humanPlayer;

  @override
  Set<int> slotsIn(GameState state) => {
        for (final d in state.dynasties)
          if (d.status == DynastyStatus.human &&
              d.humanPlayer == humanPlayer &&
              !state.realm(d.index).isVacant)
            d.index,
      };
}

class _RealmSeat extends StatsSeat {
  const _RealmSeat(this.slot);

  final int slot;

  @override
  Set<int> slotsIn(GameState state) =>
      state.realm(slot).isVacant ? const {} : {slot};
}

/// A game counts as played once the player saw this many in-game years
/// (or finished it): starting games does not farm "Veteran".
const int minYearsForPlayed = 10;

/// "Blitzkrieg": a war won in at most this many rounds.
const int blitzMaxRounds = 3;

/// "David gegen Goliath": the enemy's army was at least this many times
/// the own one at the declaration.
const double davidOdds = 2;

/// At most this many per-game trackers are kept (oldest dropped first).
const int maxTrackedGames = 200;

/// Result of [recordStats].
class StatsUpdate {
  StatsUpdate(this.stats, this.unlocked);

  final PlayerStats stats;

  /// Achievement tiers reached by this update.
  final List<AchievementUnlock> unlocked;
}

/// Counts everything new in [state] for [seat] into a copy of [stats]:
/// the events since the game's cursor, then one snapshot per new in-game
/// year (army, treasury, offices, …). Pure; call it at every save point
/// (local: after each completed turn; server: after each commit).
///
/// [gameKey] identifies the game (local: `GameState.gameId`, online: the
/// match id). [date] (ISO `yyyy-mm-dd`) stamps new unlocks.
///
/// [left]: the seat leaves the game now (online leave or kick, called
/// before its realms pass to the AI). The game is over for it, not won,
/// and counts as played only after [minYearsForPlayed] years, so joining
/// and leaving does not farm "Veteran".
StatsUpdate recordStats(
  PlayerStats stats,
  GameState state, {
  required String gameKey,
  required StatsSeat seat,
  StatsContext context = const StatsContext(),
  required String date,
  bool left = false,
}) {
  final next = stats.copy();
  final g = next.games.putIfAbsent(gameKey, GameTracker.new);
  if (g.finished) return StatsUpdate(next, const []);
  g.lastSeen = date;

  final current = seat.slotsIn(state);
  final mine = {...current, ...g.slots};
  final houses = {
    for (final slot in mine)
      if (state.person(state.realm(slot).rulerId) case final p?) p.dynasty,
  };
  final ownSlotOrHouse = {...mine, ...houses};

  // Events since the cursor that are still retained.
  final start = g.cursor - state.prunedEventCount;
  final from = start < 0 ? 0 : start;
  var ended = false;
  var wonGame = false;
  for (var i = from; i < state.events.length; i++) {
    final e = state.events[i];
    final res = _countEvent(next, g, state, e, mine, ownSlotOrHouse);
    if (res == _GameEnd.won) {
      ended = true;
      wonGame = true;
    } else if (res == _GameEnd.over) {
      ended = true;
    }
  }
  g.cursor = state.prunedEventCount + state.events.length;

  // One snapshot per new in-game year.
  if (current.isNotEmpty && state.year > g.lastYear) {
    if (g.firstYear == 0) {
      g.firstYear = state.year;
    } else {
      next.add(StatKey.yearsPlayed, state.year - g.lastYear);
    }
    g.lastYear = state.year;
    _snapshot(next, g, state, current, houses);
  }
  if (current.isNotEmpty) g.slots = current;

  // The player lost every realm: the game is over for them.
  if (current.isEmpty && g.firstYear != 0) ended = true;
  final quit = left && !ended;
  if (left) ended = true;

  if (!g.counted && (g.yearsInGame >= minYearsForPlayed || (ended && !quit))) {
    g.counted = true;
    next.add(StatKey.gamesPlayed, 1);
  }
  if (ended) _finish(next, g, state, context, wonGame);

  _prune(next);
  return StatsUpdate(next, unlockReached(next, date));
}

enum _GameEnd { none, won, over }

_GameEnd _countEvent(PlayerStats s, GameTracker g, GameState state, GameEvent e,
    Set<int> mine, Set<int> ownSlotOrHouse) {
  final p = e.payload;
  int n(String key) => (p[key] as num?)?.toInt() ?? 0;
  final own = mine.contains(e.slot);
  switch (e.type) {
    case 'troopsRecruited' || 'soeldnerHired':
      if (own) s.add(StatKey.menRecruited, n('men'));
    case 'warDeclared':
      final target = n('targetSlot');
      if (own) {
        s.add(StatKey.warsDeclared, 1);
        g.warsDeclared++;
        s.best(RecordKey.warsInGame, g.warsDeclared);
        final mineMen = n('attackerMen');
        if (mineMen > 0) g.warOdds[target] = n('defenderMen') / mineMen;
      } else if (mine.contains(target)) {
        final mineMen = n('defenderMen');
        if (mineMen > 0) g.warOdds[e.slot] = n('attackerMen') / mineMen;
      }
    case 'warWon':
      final loser = n('loserSlot');
      if (own) {
        s.add(StatKey.warsWon, 1);
        final summary = (p['summary'] as Map?) ?? const {};
        final rounds = (summary['rounds'] as num?)?.toInt() ?? 99;
        if (rounds <= blitzMaxRounds) s.add(StatKey.blitzWins, 1);
        if (p['conquered'] == true) s.add(StatKey.annexations, 1);
        if ((g.warOdds[loser] ?? 0) >= davidOdds) s.add(StatKey.davidWins, 1);
      } else if (mine.contains(loser)) {
        s.add(StatKey.warsLost, 1);
      }
      g.warOdds.remove(loser);
      g.warOdds.remove(e.slot);
    case 'warDraw':
      // A war ended by winter or by peace may still be settled on points
      // (`warWon` follows `winterEndsWar`/`peaceAgreed`): only a draw is
      // final here.
      final summary = (p['summary'] as Map?) ?? const {};
      g.warOdds.remove((summary['attackerSlot'] as num?)?.toInt());
      g.warOdds.remove((summary['defenderSlot'] as num?)?.toInt());
    case 'battle':
      final defender = n('defenderSlot');
      final attackerWon = p['attackerWon'] == true;
      if (own) {
        s.add(StatKey.battles, 1);
        if (attackerWon) s.add(StatKey.battlesWon, 1);
        s.add(StatKey.menLost, n('attackerLosses'));
        s.add(StatKey.enemiesKilled, n('defenderLosses'));
      } else if (mine.contains(defender)) {
        s.add(StatKey.battles, 1);
        if (!attackerWon) s.add(StatKey.battlesWon, 1);
        s.add(StatKey.menLost, n('defenderLosses'));
        s.add(StatKey.enemiesKilled, n('attackerLosses'));
      }
    case 'plunder':
      if (own) {
        s.add(StatKey.plunders, 1);
        s.add(StatKey.loot, n('loot'));
      }
    case 'tileConquered':
      if (own) s.add(StatKey.tilesConquered, 1);
    case 'turnUpkeep':
      // `tribute` is what the realm PAID into the crown pot, not income;
      // the office holder's take arrives as `tributeCollected`.
      if (own) s.add(StatKey.goldEarned, n('tax') + n('harborIncome'));
    case 'goodsSold':
      if (own) s.add(StatKey.goldEarned, n('proceeds'));
    case 'tributeCollected':
    case 'favouritePaid':
      if (own) s.add(StatKey.goldEarned, n('amount'));
    case 'claimPaidOut':
      if (own) s.add(StatKey.goldEarned, n('amount'));
    case 'buildingBuilt':
      if (own) s.add(StatKey.buildingsBuilt, 1);
    case 'shipColonized':
      if (own) {
        s.add(StatKey.colonies, 1);
        g.colonies++;
        s.best(RecordKey.coloniesInGame, g.colonies);
      }
    case 'bankruptcy':
      if (own) s.add(StatKey.bankruptcies, 1);
    case 'debtWarning':
      if (own) g.debtWarned = true;
    case 'assassinationSucceeded':
      if (own) {
        s.add(StatKey.assassinations, 1);
        if (p['office'] != null) s.add(StatKey.regicides, 1);
      }
    case 'intelGathered':
      if (own) s.add(StatKey.intelMissions, 1);
    case 'wedding':
      final aHouse = (p['aHouse'] as num?)?.toInt();
      final bHouse = (p['bHouse'] as num?)?.toInt();
      final ours = ownSlotOrHouse.contains(aHouse ?? e.slot) ||
          (bHouse != null && ownSlotOrHouse.contains(bHouse));
      if (ours) {
        s.add(StatKey.weddings, 1);
        if (p['commoner'] == true) {
          g.commonerMarried = true;
        } else if (aHouse != null && bHouse != null && aHouse != bHouse) {
          g.foreignWeddings++;
          s.best(RecordKey.foreignWeddingsInGame, g.foreignWeddings);
        }
      }
    case 'birth':
      // Twins come as one event.
      if (ownSlotOrHouse.contains(e.slot)) {
        s.add(StatKey.births, p['twin'] != null ? 2 : 1);
      }
    case 'succession':
      if (ownSlotOrHouse.contains(e.slot)) {
        g.successions++;
        s.best(RecordKey.rulersInGame, 1 + g.successions);
      }
    case 'crowned':
      final office = p['office'];
      if (ownSlotOrHouse.contains(e.slot)) {
        s.add(
            office == 'sultan' ? StatKey.timesSultan : StatKey.timesKaiser, 1);
        g.crownedYear = e.year;
      } else if (office == 'kaiser' &&
          state.kurfuerstenIds.any(
              (id) => ownSlotOrHouse.contains(state.person(id)?.dynasty))) {
        s.add(StatKey.electionsAsElector, 1);
      }
    case 'officeHolderDied':
      if (ownSlotOrHouse.contains(e.slot)) {
        if (p['epithet'] != null) s.add(StatKey.epithets, 1);
        if (g.crownedYear == e.year) s.add(StatKey.shortReigns, 1);
      }
    case 'internalStrife':
      if (own) s.add(StatKey.uprisingsSuffered, 1);
    case 'earthquake':
      final hit = ((p['affectedSlots'] as List?) ?? const []).cast<int>();
      if (hit.any(mine.contains)) g.quake = true;
    case 'disease':
      g.plague = true;
    case 'ottomanInvasion':
      g.ottoman = true;
    case 'gameWon':
      return own ? _GameEnd.won : _GameEnd.over;
    case 'gameDraw' || 'humansDefeated':
      return _GameEnd.over;
  }
  return _GameEnd.none;
}

/// Once-per-year values: the realm's size and the offices it holds.
void _snapshot(PlayerStats s, GameTracker g, GameState state, Set<int> slots,
    Set<int> houses) {
  var army = 0, treasury = 0, prestige = 0, tiles = 0, population = 0;
  var strongholds = 0;
  var minPopularity = 100;
  var allTaxFree = true;
  var inDebt = false;
  for (final slot in slots) {
    final r = state.realm(slot);
    army += r.armySize;
    treasury += r.treasury;
    prestige += prestigeScore(r);
    tiles += r.tileCount.fold(0, (a, b) => a + b);
    population += r.population;
    strongholds += r.tileCount[Building.burg] + r.tileCount[Building.palast];
    if (r.popularity < minPopularity) minPopularity = r.popularity;
    if (r.taxRate != 0) allTaxFree = false;
    if (r.debtTurns > 0 || r.treasury < 0) inDebt = true;
    // On the Christian scale: the Muslim classes (9–12) are numerically
    // above every Christian one, so a King converting to Islam (reset to
    // Scheich, 9) would otherwise look like a game that never left the
    // first title ("Der letzte Ritter").
    final title = christianEquivalentClass(r.titleClass);
    if (title > g.maxTitle) g.maxTitle = title;
    if (title == 8 && !g.topTitleCounted) {
      g.topTitleCounted = true;
      s.add(StatKey.topTitles, 1);
    }
  }
  s.best(RecordKey.maxArmy, army);
  s.best(RecordKey.maxTreasury, treasury);
  s.best(RecordKey.maxPrestige, prestige);
  s.best(RecordKey.maxTiles, tiles);
  s.best(RecordKey.maxPopulation, population);
  s.best(RecordKey.maxStrongholds, strongholds);

  bool holds(int? personId) => houses.contains(state.person(personId)?.dynasty);
  if (holds(state.kaiserId)) {
    s.add(StatKey.kaiserYears, 1);
    g.kaiserYears++;
    s.best(RecordKey.kaiserYearsInGame, g.kaiserYears);
  }
  if (holds(state.sultanId)) s.add(StatKey.sultanYears, 1);
  if (state.kurfuerstenIds.any(holds)) s.add(StatKey.kurfuerstYears, 1);

  if (minPopularity >= 100) {
    g.belovedStreak++;
    if (g.belovedStreak > g.belovedBest) g.belovedBest = g.belovedStreak;
    s.best(RecordKey.belovedYearsInGame, g.belovedBest);
  } else {
    g.belovedStreak = 0;
  }
  if (allTaxFree) {
    g.taxFreeYears++;
    s.best(RecordKey.taxFreeYearsInGame, g.taxFreeYears);
  }
  if (g.debtWarned && !inDebt) {
    g.debtWarned = false;
    s.add(StatKey.debtRecoveries, 1);
  }
  if (g.quake && g.plague && g.ottoman && !g.survivorCounted) {
    g.survivorCounted = true;
    s.add(StatKey.survivorGames, 1);
  }
}

void _finish(PlayerStats s, GameTracker g, GameState state,
    StatsContext context, bool won) {
  g.finished = true;
  g.won = won;
  s.add(StatKey.gamesFinished, 1);
  s.best(RecordKey.longestGame, g.yearsInGame);
  if (!won) return;
  s.add(StatKey.gamesWon, 1);
  // Feat wins need a real opponent: not against the easy AI.
  final real = state.aiDifficulty != AiDifficulty.leicht;
  if (real && g.warsDeclared == 0) s.add(StatKey.peacefulWins, 1);
  if (real && g.commonerMarried) s.add(StatKey.commonerWins, 1);
  // 9: a Muslim first title in a tracker written before 2026-12-06.
  if (real && (g.maxTitle == 1 || g.maxTitle == 9)) {
    s.add(StatKey.knightWins, 1);
  }
  if (real && state.ruleset == Ruleset.classic) s.add(StatKey.classicWins, 1);
  if (context.roomTemplate == 'kaiserreich') {
    s.add(StatKey.kaiserreichWins, 1);
  }
  if (state.aiDifficulty == AiDifficulty.schwer &&
      state.map.width == MapSize.gross.width &&
      state.realmCount == MapSize.gross.maxRealmCount) {
    s.add(StatKey.masterWins, 1);
  }
}

/// Keeps the [maxTrackedGames] most recently seen trackers.
void _prune(PlayerStats s) {
  if (s.games.length <= maxTrackedGames) return;
  final byAge = s.games.entries.toList()
    ..sort((a, b) => a.value.lastSeen.compareTo(b.value.lastSeen));
  for (final e in byAge.take(s.games.length - maxTrackedGames)) {
    s.games.remove(e.key);
  }
}
