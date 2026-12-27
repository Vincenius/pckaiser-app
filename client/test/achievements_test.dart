import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/achievements_screen.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/services/stats_service.dart';
import 'package:pckaiser/theme/pk_theme.dart';

/// Achievements and statistics (2026-12-05): local games count for
/// "Spieler 1" at every auto-save; the screen shows every achievement and
/// statistic in both languages.

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('pk_stats');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
  });

  tearDown(() {
    appLocale.value = 'de';
    StatsService.instance = null;
    dir.deleteSync(recursive: true);
  });

  test('every achievement and statistic has texts in both languages', () {
    const statKeys = [
      'gamesPlayed', 'gamesFinished', 'gamesWon', 'yearsPlayed', //
      'menRecruited', 'warsDeclared', 'warsWon', 'warsLost', 'battles',
      'battlesWon', 'menLost', 'enemiesKilled', 'plunders', 'loot',
      'tilesConquered', 'goldEarned', 'buildingsBuilt', 'colonies',
      'bankruptcies', 'weddings', 'births', 'timesKaiser', 'timesSultan',
      'kaiserYears', 'sultanYears', 'kurfuerstYears', 'assassinations',
      'intelMissions', 'maxArmy', 'maxTreasury', 'maxPrestige', 'maxTiles',
      'maxPopulation', 'maxStrongholds', 'longestGame', 'winRate',
    ];
    for (final locale in ['de', 'en']) {
      appLocale.value = locale;
      for (final a in gc.achievements) {
        for (final part in ['name', 'desc']) {
          final key = 'ach.${a.id}.$part';
          expect(tr(key), isNot(key), reason: '$key missing in $locale');
        }
      }
      for (final c in gc.AchievementCategory.values) {
        expect(tr('ach.cat.${c.name}'), isNot('ach.cat.${c.name}'));
      }
      for (final k in statKeys) {
        expect(tr('stat.$k'), isNot('stat.$k'), reason: '$k in $locale');
      }
    }
  });

  test('a local game counts for player 1 at every auto-save', () async {
    // 1 Taler short of "Schatzmeister": the first upkeep crosses it.
    File('${dir.path}/stats.json').writeAsStringSync(
      jsonEncode({
        'counters': {'goldEarned': 99999},
      }),
    );
    final stats = await StatsService.init();
    final reached = <gc.AchievementUnlock>[];
    final sub = stats.unlocks.listen(reached.addAll);
    final session = await LocalGameSession.create(
      slotName: 'Statistik',
      setup: gc.GameSetup(
        humans: [
          gc.HumanPlayerSetup(
            founderName: 'Anna',
            gender: 1,
            countrySlot: 3,
            dorfName: '',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 99,
      ),
      saves: SaveService(Directory('${dir.path}/saves')..createSync()),
    );
    final gameId = session.state.gameId;
    expect(stats.stats.games.containsKey(gameId), isTrue);
    for (var i = 0; i < 3; i++) {
      await session.endTurnAndAdvance();
    }
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(stats.stats.counter(gc.StatKey.yearsPlayed), 3);
    expect(stats.stats.counter(gc.StatKey.goldEarned), greaterThan(99999));
    // Persisted: a fresh load sees the same numbers.
    final reloaded = await StatsService.init();
    expect(reloaded.stats.counter(gc.StatKey.yearsPlayed), 3);
    expect(reached.map((u) => u.key), contains('schatzmeister.1'));
  });

  testWidgets('the screen lists achievements and statistics', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final stats = gc.PlayerStats()
      ..add(gc.StatKey.menRecruited, 12000)
      ..add(gc.StatKey.gamesWon, 1)
      ..add(gc.StatKey.gamesFinished, 2);
    gc.unlockReached(stats, '2026-12-05');
    File(
      '${dir.path}/stats.json',
    ).writeAsStringSync(jsonEncode(stats.toJson()));
    await tester.runAsync(StatsService.init);
    await tester.pumpWidget(
      MaterialApp(theme: pkTheme(), home: const AchievementsScreen()),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Erster Sieg'), findsOneWidget);
    expect(find.text('Feldherr (Silber)'), findsOneWidget);
    expect(find.text('Erreicht am 05.12.2026'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Geheim'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Geheimer Erfolg'), findsWidgets);

    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    expect(find.text('12.000'), findsOneWidget);
    expect(find.text('50 %'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
