import 'player_stats.dart';

/// Groups in the achievement list (client section order).
enum AchievementCategory {
  milestone,
  title,
  war,
  intrigue,
  economy,
  secret,
  trophy,
}

/// One achievement: reached when a lifetime counter or a record meets a
/// tier's threshold. Tiered achievements (bronze/silver/gold) carry three
/// thresholds, single ones one.
///
/// Names and texts live in the client's l10n (`ach.<id>.name`,
/// `ach.<id>.desc`); the ids are stable JSON keys — never rename one.
class Achievement {
  const Achievement(
    this.id,
    this.category,
    this.stat, {
    this.tiers = const [1],
    this.isRecord = false,
    this.secret = false,
  });

  final String id;
  final AchievementCategory category;

  /// A [StatKey] (counter) or, with [isRecord], a [RecordKey].
  final String stat;
  final List<int> tiers;
  final bool isRecord;

  /// Hidden in the list until unlocked.
  final bool secret;

  int progress(PlayerStats stats) =>
      isRecord ? stats.record(stat) : stats.counter(stat);

  /// Tiers reached (0 = none).
  int tierReached(PlayerStats stats) {
    final value = progress(stats);
    var tier = 0;
    while (tier < tiers.length && value >= tiers[tier]) {
      tier++;
    }
    return tier;
  }

  String key(int tier) => '$id.$tier';
}

// Thresholds calibrated with `tool/achievement_sim.dart` (all-AI worlds,
// 2026-12-05; see docs/HISTORY.md). A player who wants to win must conquer
// every other house, so a "good game" is measured against the realms that
// survive 100 years among Schwer AIs (median per game: 18,000 men raised,
// 15 wars won, 320 tiles conquered, an army of 3,900, 6 strongholds); an
// average game against the Mittel AI (1,100 men, no war won, army 640)
// earns the bronze tiers.

/// Every achievement, in display order.
const List<Achievement> achievements = [
  // Milestones
  Achievement('firstWin', AchievementCategory.milestone, StatKey.gamesWon),
  Achievement('veteran', AchievementCategory.milestone, StatKey.gamesPlayed,
      tiers: [5, 20, 50]),
  Achievement('chronist', AchievementCategory.milestone, StatKey.yearsPlayed,
      tiers: [100, 500, 2000]),
  Achievement('feldherr', AchievementCategory.milestone, StatKey.menRecruited,
      tiers: [1000, 10000, 100000]),
  Achievement('grosseArmee', AchievementCategory.milestone, RecordKey.maxArmy,
      tiers: [1000, 4000, 10000], isRecord: true),
  Achievement(
      'schatzmeister', AchievementCategory.milestone, StatKey.goldEarned,
      tiers: [100000, 1000000, 10000000]),

  // Titles and offices
  Achievement('koenig', AchievementCategory.title, StatKey.topTitles),
  Achievement('kaiser', AchievementCategory.title, StatKey.timesKaiser),
  Achievement('sultan', AchievementCategory.title, StatKey.timesSultan),
  Achievement(
      'koenigsmacher', AchievementCategory.title, StatKey.electionsAsElector),
  Achievement('derGrosse', AchievementCategory.title, StatKey.epithets),
  Achievement(
      'ewigerKaiser', AchievementCategory.title, RecordKey.kaiserYearsInGame,
      tiers: [30], isRecord: true),

  // War
  Achievement('siegreich', AchievementCategory.war, StatKey.warsWon,
      tiers: [1, 10, 50]),
  Achievement('eroberer', AchievementCategory.war, StatKey.tilesConquered,
      tiers: [50, 500, 2500]),
  Achievement('blitzkrieg', AchievementCategory.war, StatKey.blitzWins),
  Achievement('ganzOderGarNicht', AchievementCategory.war, StatKey.annexations),
  Achievement('david', AchievementCategory.war, StatKey.davidWins),
  Achievement('brandschatzer', AchievementCategory.war, StatKey.plunders,
      tiers: [10, 50, 250]),
  Achievement('kriegstreiber', AchievementCategory.war, RecordKey.warsInGame,
      tiers: [10], isRecord: true),
  Achievement('friedensfuerst', AchievementCategory.war, StatKey.peacefulWins),

  // Intrigue and dynasty
  Achievement(
      'langerArm', AchievementCategory.intrigue, StatKey.assassinations),
  Achievement('koenigsmord', AchievementCategory.intrigue, StatKey.regicides),
  Achievement(
      'spionagenetz', AchievementCategory.intrigue, StatKey.intelMissions,
      tiers: [25]),
  Achievement('hausmacht', AchievementCategory.intrigue, RecordKey.rulersInGame,
      tiers: [10], isRecord: true),
  Achievement('heiratspolitik', AchievementCategory.intrigue,
      RecordKey.foreignWeddingsInGame,
      tiers: [5], isRecord: true),
  Achievement(
      'buergerlich', AchievementCategory.intrigue, StatKey.commonerWins),

  // Economy and world
  Achievement('neueWelt', AchievementCategory.economy, RecordKey.coloniesInGame,
      tiers: [3], isRecord: true),
  Achievement(
      'festungsbauer', AchievementCategory.economy, RecordKey.maxStrongholds,
      tiers: [3, 6, 12], isRecord: true),
  Achievement('steuerparadies', AchievementCategory.economy,
      RecordKey.taxFreeYearsInGame,
      tiers: [10], isRecord: true),
  Achievement('amAbgrund', AchievementCategory.economy, StatKey.debtRecoveries),
  Achievement(
      'geliebt', AchievementCategory.economy, RecordKey.belovedYearsInGame,
      tiers: [10], isRecord: true),
  Achievement(
      'ueberlebender', AchievementCategory.economy, StatKey.survivorGames),

  // Secret
  Achievement('kurzesGlueck', AchievementCategory.secret, StatKey.shortReigns,
      secret: true),
  Achievement(
      'volkszorn', AchievementCategory.secret, StatKey.uprisingsSuffered,
      secret: true),
  Achievement('letzterRitter', AchievementCategory.secret, StatKey.knightWins,
      secret: true),

  // Big trophies (the Weltmeisterschaft medals come from the hall of fame)
  Achievement(
      'kaiserreichSieger', AchievementCategory.trophy, StatKey.kaiserreichWins),
  Achievement('meisterSchwer', AchievementCategory.trophy, StatKey.masterWins),
  Achievement('klassiker', AchievementCategory.trophy, StatKey.classicWins),
];

/// The achievement with [id], or null.
Achievement? achievementById(String id) {
  for (final a in achievements) {
    if (a.id == id) return a;
  }
  return null;
}

/// One newly reached achievement tier.
class AchievementUnlock {
  const AchievementUnlock(this.achievement, this.tier);

  final Achievement achievement;

  /// 1-based.
  final int tier;

  String get key => achievement.key(tier);
}

/// Marks every tier [stats] has reached but not yet recorded (with [date])
/// and returns those tiers.
List<AchievementUnlock> unlockReached(PlayerStats stats, String date) {
  final fresh = <AchievementUnlock>[];
  for (final a in achievements) {
    final reached = a.tierReached(stats);
    for (var tier = 1; tier <= reached; tier++) {
      final key = a.key(tier);
      if (stats.unlocked.containsKey(key)) continue;
      stats.unlocked[key] = date;
      fresh.add(AchievementUnlock(a, tier));
    }
  }
  return fresh;
}
