import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../services/online_service.dart';
import '../services/stats_service.dart';
import '../theme/pk_theme.dart';
import '../widgets/championship_banner.dart' show medalColors;
import '../widgets/connection_error.dart';

/// Where the shown numbers come from.
enum _Source { all, local, online }

/// `[DESIGNED 2026-12-05, user request]` Achievements and statistics:
/// local games (this device, seat "Spieler 1") and online matches (counted
/// by the server), shown merged or apart. Weltmeisterschaft medals come
/// from the hall of fame. Reached from the home screen.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

/// The display name of an achievement, with the tier for tiered ones.
String achievementName(Achievement a, [int tier = 0]) {
  final name = tr('ach.${a.id}.name');
  if (a.tiers.length == 1 || tier == 0) return name;
  return tr('ach.withTier', {'name': name, 'tier': tr('ach.tier$tier')});
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  PlayerStats _local = PlayerStats();
  PlayerStats? _online;
  ApiError? _onlineError;
  bool _hasProfile = false;
  bool _loading = true;
  _Source _source = _Source.all;

  /// Weltmeisterschaft placings of this player: (year, rank).
  List<(int, int)> _medals = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final local = StatsService.instance?.stats ?? PlayerStats();
    PlayerStats? online;
    ApiError? error;
    var medals = <(int, int)>[];
    final service = await OnlineService.load();
    final id = service.playerId;
    final hasProfile = service.serverUrl != null && id != null;
    if (hasProfile) {
      try {
        online = PlayerStats.fromJson(await service.api.playerStats(id));
        for (final r in await service.api.championshipResults(playerId: id)) {
          final result = (r as Map).cast<String, dynamic>();
          for (final s in result['ranking'] as List? ?? const []) {
            final line = (s as Map).cast<String, dynamic>();
            if (line['you'] == true) {
              medals.add((result['year'] as int, line['rank'] as int? ?? 0));
            }
          }
        }
      } on ApiError catch (e) {
        error = e;
      }
    }
    if (!mounted) return;
    setState(() {
      _local = local;
      _online = online;
      _onlineError = error;
      _hasProfile = hasProfile;
      _medals = medals;
      _loading = false;
    });
  }

  PlayerStats get _shown => switch (_source) {
    _Source.all => _online == null ? _local : _local.merge(_online!),
    _Source.local => _local,
    _Source.online => _online ?? PlayerStats(),
  };

  bool get _showMedals => _source != _Source.local;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('ach.title')),
          bottom: TabBar(
            tabs: [
              Tab(text: tr('ach.tabAchievements')),
              Tab(text: tr('ach.tabStats')),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _page(_achievementList(context)),
                  _page(_statList(context)),
                ],
              ),
      ),
    );
  }

  Widget _page(List<Widget> children) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (_hasProfile) ...[
          SegmentedButton<_Source>(
            segments: [
              ButtonSegment(
                value: _Source.all,
                label: Text(tr('ach.sourceAll')),
              ),
              ButtonSegment(
                value: _Source.local,
                label: Text(tr('ach.sourceLocal')),
              ),
              ButtonSegment(
                value: _Source.online,
                label: Text(tr('ach.sourceOnline')),
              ),
            ],
            selected: {_source},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _source = s.first),
          ),
          const SizedBox(height: 8),
        ],
        if (_onlineError != null && _source != _Source.local)
          ConnectionErrorTile(error: _onlineError!, onRetry: _load),
        ...children,
      ],
    ),
  );

  // ---------------------------------------------------------------- Erfolge

  List<Widget> _achievementList(BuildContext context) {
    final theme = Theme.of(context);
    final stats = _shown;
    final reached = achievements.where((a) => a.tierReached(stats) > 0).length;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          tr('ach.summary', {'n': reached, 'total': achievements.length}),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
      ),
      for (final category in [
        AchievementCategory.trophy,
        ...AchievementCategory.values.where(
          (c) => c != AchievementCategory.trophy,
        ),
      ])
        _categoryCard(context, category, stats),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Text(
          tr('ach.note'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ];
  }

  Widget _categoryCard(
    BuildContext context,
    AchievementCategory category,
    PlayerStats stats,
  ) {
    final theme = Theme.of(context);
    final trophies = category == AchievementCategory.trophy;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                tr('ach.cat.${category.name}'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (trophies && _showMedals) ..._medalTiles(context),
            for (final a in achievements)
              if (a.category == category) _achievementTile(context, a, stats),
          ],
        ),
      ),
    );
  }

  List<Widget> _medalTiles(BuildContext context) {
    final theme = Theme.of(context);
    if (_medals.isEmpty) {
      return [
        ListTile(
          dense: true,
          leading: _badge(context, Icons.emoji_events_outlined, null),
          title: Text(
            tr('ach.noMedals'),
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ];
    }
    return [
      for (final (year, rank) in _medals)
        ListTile(
          leading: _badge(
            context,
            Icons.emoji_events,
            rank >= 1 && rank <= 3 ? medalColors[rank - 1] : context.pk.messing,
          ),
          title: Text(tr('ach.wm', {'year': year})),
          subtitle: Text(tr('ach.wmRank', {'rank': rank})),
        ),
    ];
  }

  Widget _achievementTile(
    BuildContext context,
    Achievement a,
    PlayerStats stats,
  ) {
    final theme = Theme.of(context);
    final tier = a.tierReached(stats);
    if (a.secret && tier == 0) {
      return ListTile(
        leading: _badge(context, Icons.lock_outline, null),
        title: Text(tr('ach.secretName')),
        subtitle: Text(tr('ach.secretDesc')),
      );
    }
    final next = tier < a.tiers.length ? a.tiers[tier] : a.tiers.last;
    final progress = a.progress(stats);
    final date = tier == 0 ? null : stats.unlocked[a.key(tier)];
    return ListTile(
      leading: _badge(context, _icon(a.category), _tierColor(context, a, tier)),
      title: Text(achievementName(a, tier)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('ach.${a.id}.desc', {'n': formatInt(next)})),
          if (tier < a.tiers.length && next > 1) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (progress / next).clamp(0.0, 1.0),
              minHeight: 4,
            ),
            const SizedBox(height: 2),
            Text(
              '${formatInt(progress)} / ${formatInt(next)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (date != null)
            Text(
              tr('ach.reachedOn', {'date': _formatDate(date)}),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context, IconData icon, Color? color) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant.withValues(alpha: .5);
    return CircleAvatar(
      backgroundColor: c.withValues(alpha: color == null ? .08 : .18),
      child: Icon(icon, color: c),
    );
  }

  /// Bronze, silver, gold for tiered achievements; brass for single ones;
  /// null (greyed) while not reached.
  Color? _tierColor(BuildContext context, Achievement a, int tier) {
    if (tier == 0) return null;
    if (a.tiers.length == 1) return context.pk.messing;
    return medalColors[3 - tier];
  }

  IconData _icon(AchievementCategory c) => switch (c) {
    AchievementCategory.milestone => Icons.flag_outlined,
    AchievementCategory.title => Icons.workspace_premium_outlined,
    AchievementCategory.war => Icons.shield_outlined,
    AchievementCategory.intrigue => Icons.visibility_outlined,
    AchievementCategory.economy => Icons.account_balance_outlined,
    AchievementCategory.secret => Icons.auto_awesome_outlined,
    AchievementCategory.trophy => Icons.emoji_events,
  };

  String _formatDate(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3 || appLocale.value != 'de') return iso;
    return '${parts[2]}.${parts[1]}.${parts[0]}';
  }

  // -------------------------------------------------------------- Statistik

  List<Widget> _statList(BuildContext context) {
    final s = _shown;
    final finished = s.counter(StatKey.gamesFinished);
    final winRate = finished == 0
        ? '–'
        : '${(100 * s.counter(StatKey.gamesWon) / finished).round()} %';
    return [
      _statCard(context, tr('stat.groupGames'), [
        _counterRow(s, StatKey.gamesPlayed),
        _counterRow(s, StatKey.gamesFinished),
        _counterRow(s, StatKey.gamesWon),
        (tr('stat.winRate'), winRate),
        _counterRow(s, StatKey.yearsPlayed),
      ]),
      _statCard(context, tr('stat.groupMilitary'), [
        _counterRow(s, StatKey.menRecruited),
        _counterRow(s, StatKey.warsDeclared),
        _counterRow(s, StatKey.warsWon),
        _counterRow(s, StatKey.warsLost),
        _counterRow(s, StatKey.battles),
        _counterRow(s, StatKey.battlesWon),
        _counterRow(s, StatKey.menLost),
        _counterRow(s, StatKey.enemiesKilled),
        _counterRow(s, StatKey.plunders),
        _counterRow(s, StatKey.loot),
        _counterRow(s, StatKey.tilesConquered),
      ]),
      _statCard(context, tr('stat.groupEconomy'), [
        _counterRow(s, StatKey.goldEarned),
        _counterRow(s, StatKey.buildingsBuilt),
        _counterRow(s, StatKey.colonies),
        _counterRow(s, StatKey.bankruptcies),
      ]),
      _statCard(context, tr('stat.groupDynasty'), [
        _counterRow(s, StatKey.weddings),
        _counterRow(s, StatKey.births),
        _counterRow(s, StatKey.timesKaiser),
        _counterRow(s, StatKey.kaiserYears),
        _counterRow(s, StatKey.timesSultan),
        _counterRow(s, StatKey.sultanYears),
        _counterRow(s, StatKey.kurfuerstYears),
        _counterRow(s, StatKey.assassinations),
        _counterRow(s, StatKey.intelMissions),
      ]),
      _statCard(context, tr('stat.groupRecords'), [
        for (final key in const [
          RecordKey.maxArmy,
          RecordKey.maxTreasury,
          RecordKey.maxPrestige,
          RecordKey.maxTiles,
          RecordKey.maxPopulation,
          RecordKey.maxStrongholds,
          RecordKey.longestGame,
        ])
          (tr('stat.$key'), formatInt(s.record(key))),
      ]),
    ];
  }

  (String, String) _counterRow(PlayerStats s, String key) =>
      (tr('stat.$key'), formatInt(s.counter(key)));

  Widget _statCard(
    BuildContext context,
    String title,
    List<(String, String)> rows,
  ) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(label)),
                    Text(
                      value,
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
