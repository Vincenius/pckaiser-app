/// Player statistics and achievements across games (since 2026-12-05).
///
/// A [PlayerStats] document belongs to ONE player in ONE place: the device
/// (local hot-seat games, seat "Spieler 1") or the server (online matches,
/// keyed by player id). It holds lifetime [counters] (summed), [records]
/// (maxima) and the date each achievement tier was first reached. Per-game
/// bookkeeping lives in [games] so a game is never counted twice — not
/// after a reload, not from a copied save slot.
///
/// Everything here is bookkeeping: it never changes the game state and is
/// the same for both rulesets.
library;

/// Lifetime counters (summed when two documents merge). The string values
/// are the JSON keys and the client's l10n keys — never rename one.
abstract final class StatKey {
  // Games
  static const gamesPlayed = 'gamesPlayed';
  static const gamesFinished = 'gamesFinished';
  static const gamesWon = 'gamesWon';
  static const yearsPlayed = 'yearsPlayed';

  // Military
  static const menRecruited = 'menRecruited';
  static const warsDeclared = 'warsDeclared';
  static const warsWon = 'warsWon';
  static const warsLost = 'warsLost';
  static const battles = 'battles';
  static const battlesWon = 'battlesWon';
  static const menLost = 'menLost';
  static const enemiesKilled = 'enemiesKilled';
  static const plunders = 'plunders';
  static const loot = 'loot';
  static const tilesConquered = 'tilesConquered';

  // Economy
  static const goldEarned = 'goldEarned';
  static const buildingsBuilt = 'buildingsBuilt';
  static const colonies = 'colonies';
  static const bankruptcies = 'bankruptcies';

  // Dynasty, offices, intrigue
  static const weddings = 'weddings';
  static const births = 'births';
  static const timesKaiser = 'timesKaiser';
  static const timesSultan = 'timesSultan';
  static const kaiserYears = 'kaiserYears';
  static const sultanYears = 'sultanYears';
  static const kurfuerstYears = 'kurfuerstYears';
  static const electionsAsElector = 'electionsAsElector';
  static const epithets = 'epithets';
  static const topTitles = 'topTitles';
  static const assassinations = 'assassinations';
  static const regicides = 'regicides';
  static const intelMissions = 'intelMissions';

  // Feats (each counts the games/wars in which it happened)
  static const blitzWins = 'blitzWins';
  static const annexations = 'annexations';
  static const davidWins = 'davidWins';
  static const peacefulWins = 'peacefulWins';
  static const commonerWins = 'commonerWins';
  static const knightWins = 'knightWins';
  static const debtRecoveries = 'debtRecoveries';
  static const survivorGames = 'survivorGames';
  static const shortReigns = 'shortReigns';
  static const uprisingsSuffered = 'uprisingsSuffered';
  static const kaiserreichWins = 'kaiserreichWins';
  static const masterWins = 'masterWins';
  static const classicWins = 'classicWins';
}

/// Records: the best value ever reached (merged by maximum).
abstract final class RecordKey {
  static const maxArmy = 'maxArmy';
  static const maxTreasury = 'maxTreasury';
  static const maxPrestige = 'maxPrestige';
  static const maxTiles = 'maxTiles';
  static const maxPopulation = 'maxPopulation';
  static const maxStrongholds = 'maxStrongholds';
  static const longestGame = 'longestGame';

  // Best within ONE game
  static const kaiserYearsInGame = 'kaiserYearsInGame';
  static const warsInGame = 'warsInGame';
  static const rulersInGame = 'rulersInGame';
  static const foreignWeddingsInGame = 'foreignWeddingsInGame';
  static const coloniesInGame = 'coloniesInGame';
  static const taxFreeYearsInGame = 'taxFreeYearsInGame';
  static const belovedYearsInGame = 'belovedYearsInGame';
}

/// Where a game is played. Local stats live on the device, the others on
/// the server.
enum StatsMode { local, online, championship }

/// What the tracker needs to know about a game beyond its state.
class StatsContext {
  const StatsContext({this.mode = StatsMode.local, this.roomTemplate});

  final StatsMode mode;

  /// Key of the server matchmaking room the match came from
  /// (`blitz`/`standard`/`kaiserreich`), null otherwise.
  final String? roomTemplate;
}

/// Per-game bookkeeping. Kept after the game ends (with [finished] set) so
/// a reloaded save of a finished game counts nothing again.
class GameTracker {
  GameTracker({
    this.cursor = 0,
    this.firstYear = 0,
    this.lastYear = 0,
    Set<int>? slots,
    this.counted = false,
    this.finished = false,
    this.won = false,
    this.lastSeen = '',
    this.warsDeclared = 0,
    this.kaiserYears = 0,
    this.successions = 0,
    this.foreignWeddings = 0,
    this.colonies = 0,
    this.taxFreeYears = 0,
    this.belovedStreak = 0,
    this.belovedBest = 0,
    this.maxTitle = 0,
    this.topTitleCounted = false,
    this.commonerMarried = false,
    this.debtWarned = false,
    this.quake = false,
    this.plague = false,
    this.ottoman = false,
    this.survivorCounted = false,
    this.crownedYear = 0,
    Map<int, double>? warOdds,
  })  : slots = slots ?? {},
        warOdds = warOdds ?? {};

  factory GameTracker.fromJson(Map<String, dynamic> json) => GameTracker(
        cursor: json['cursor'] as int? ?? 0,
        firstYear: json['firstYear'] as int? ?? 0,
        lastYear: json['lastYear'] as int? ?? 0,
        slots: {...((json['slots'] as List?) ?? const []).cast<int>()},
        counted: json['counted'] as bool? ?? false,
        finished: json['finished'] as bool? ?? false,
        won: json['won'] as bool? ?? false,
        lastSeen: json['lastSeen'] as String? ?? '',
        warsDeclared: json['warsDeclared'] as int? ?? 0,
        kaiserYears: json['kaiserYears'] as int? ?? 0,
        successions: json['successions'] as int? ?? 0,
        foreignWeddings: json['foreignWeddings'] as int? ?? 0,
        colonies: json['colonies'] as int? ?? 0,
        taxFreeYears: json['taxFreeYears'] as int? ?? 0,
        belovedStreak: json['belovedStreak'] as int? ?? 0,
        belovedBest: json['belovedBest'] as int? ?? 0,
        maxTitle: json['maxTitle'] as int? ?? 0,
        topTitleCounted: json['topTitleCounted'] as bool? ?? false,
        commonerMarried: json['commonerMarried'] as bool? ?? false,
        debtWarned: json['debtWarned'] as bool? ?? false,
        quake: json['quake'] as bool? ?? false,
        plague: json['plague'] as bool? ?? false,
        ottoman: json['ottoman'] as bool? ?? false,
        survivorCounted: json['survivorCounted'] as bool? ?? false,
        crownedYear: json['crownedYear'] as int? ?? 0,
        warOdds: {
          for (final e in ((json['warOdds'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): (e.value as num).toDouble(),
        },
      );

  /// Absolute event position (`prunedEventCount + index`) up to which the
  /// game's events have been counted.
  int cursor;

  /// First and last in-game year this game was seen in (0 = not yet).
  int firstYear;
  int lastYear;

  /// The player's realm slots when last seen — events about a realm lost
  /// since (uprising, conquest) still count as the player's own.
  Set<int> slots;

  /// Whether the game already counts as played ([minYearsForPlayed]).
  bool counted;
  bool finished;
  bool won;

  /// ISO date of the last update; the oldest trackers are dropped first.
  String lastSeen;

  int warsDeclared;
  int kaiserYears;
  int successions;
  int foreignWeddings;
  int colonies;
  int taxFreeYears;
  int belovedStreak;
  int belovedBest;

  /// Highest title reached in this game, gender-neutral and on the
  /// Christian scale (`christianEquivalentClass`: Scheich = Ritter = 1).
  int maxTitle;
  bool topTitleCounted;
  bool commonerMarried;
  bool debtWarned;
  bool quake;
  bool plague;
  bool ottoman;
  bool survivorCounted;

  /// Year the player's ruler last took the Kaiser or Sultan crown.
  int crownedYear;

  /// Running war's enemy-to-own army ratio at the declaration, by enemy
  /// slot (for "David gegen Goliath"); dropped when the war ends.
  final Map<int, double> warOdds;

  int get yearsInGame => firstYear == 0 ? 0 : lastYear - firstYear;

  Map<String, dynamic> toJson() => {
        'cursor': cursor,
        'firstYear': firstYear,
        'lastYear': lastYear,
        'slots': slots.toList()..sort(),
        'counted': counted,
        'finished': finished,
        'won': won,
        'lastSeen': lastSeen,
        'warsDeclared': warsDeclared,
        'kaiserYears': kaiserYears,
        'successions': successions,
        'foreignWeddings': foreignWeddings,
        'colonies': colonies,
        'taxFreeYears': taxFreeYears,
        'belovedStreak': belovedStreak,
        'belovedBest': belovedBest,
        'maxTitle': maxTitle,
        'topTitleCounted': topTitleCounted,
        'commonerMarried': commonerMarried,
        'debtWarned': debtWarned,
        'quake': quake,
        'plague': plague,
        'ottoman': ottoman,
        'survivorCounted': survivorCounted,
        'crownedYear': crownedYear,
        'warOdds': {for (final e in warOdds.entries) '${e.key}': e.value},
      };
}

/// One player's statistics in one place (device or server).
class PlayerStats {
  PlayerStats({
    Map<String, int>? counters,
    Map<String, int>? records,
    Map<String, String>? unlocked,
    Map<String, GameTracker>? games,
  })  : counters = counters ?? {},
        records = records ?? {},
        unlocked = unlocked ?? {},
        games = games ?? {};

  factory PlayerStats.fromJson(Map<String, dynamic> json) => PlayerStats(
        counters: _intMap(json['counters']),
        records: _intMap(json['records']),
        unlocked: {
          for (final e in ((json['unlocked'] as Map?) ?? const {}).entries)
            e.key as String: e.value as String,
        },
        games: {
          for (final e in ((json['games'] as Map?) ?? const {}).entries)
            e.key as String:
                GameTracker.fromJson((e.value as Map).cast<String, dynamic>()),
        },
      );

  static Map<String, int> _intMap(Object? json) => {
        for (final e in ((json as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toInt(),
      };

  /// Lifetime totals, see [StatKey].
  final Map<String, int> counters;

  /// Best values, see [RecordKey].
  final Map<String, int> records;

  /// Unlocked achievement tiers (`'<id>.<tier>'`, tier from 1) → ISO date.
  final Map<String, String> unlocked;

  /// Per-game trackers by game key (local: game id, online: match id).
  final Map<String, GameTracker> games;

  int counter(String key) => counters[key] ?? 0;
  int record(String key) => records[key] ?? 0;

  void add(String key, int amount) {
    if (amount == 0) return;
    counters[key] = counter(key) + amount;
  }

  void best(String key, int value) {
    if (value > record(key)) records[key] = value;
  }

  bool get isEmpty =>
      counters.values.every((v) => v == 0) &&
      records.values.every((v) => v == 0);

  /// Sum of counters, maximum of records, earliest unlock dates. Trackers
  /// are not merged: a merged document is for display only.
  PlayerStats merge(PlayerStats other) {
    final merged = copy();
    for (final e in other.counters.entries) {
      merged.add(e.key, e.value);
    }
    for (final e in other.records.entries) {
      merged.best(e.key, e.value);
    }
    for (final e in other.unlocked.entries) {
      final mine = merged.unlocked[e.key];
      if (mine == null || e.value.compareTo(mine) < 0) {
        merged.unlocked[e.key] = e.value;
      }
    }
    return merged;
  }

  PlayerStats copy() => PlayerStats.fromJson(toJson());

  /// The stats without the per-game trackers — what the server sends to
  /// the client.
  Map<String, dynamic> toPublicJson() => {
        'counters': counters,
        'records': records,
        'unlocked': unlocked,
      };

  Map<String, dynamic> toJson() => {
        ...toPublicJson(),
        'games': {for (final e in games.entries) e.key: e.value.toJson()},
      };
}
