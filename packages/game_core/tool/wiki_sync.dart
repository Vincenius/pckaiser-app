/// Keeps the rules wiki (`wiki/`) in step with the engine.
///
///   dart run tool/wiki_sync.dart             check, exit 1 when out of date
///   dart run tool/wiki_sync.dart --reviewed  export numbers, mark all pages
///                                            as reviewed against the code
///
/// `test/wiki_sync_test.dart` runs the same check, so a rule change without
/// a wiki review fails the test suite.
library;

import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';

const _rulesDir = 'packages/game_core/lib/src/rules';

/// The numbers the wiki pages show through their `V` component and tables.
Map<String, Object?> wikiData() => {
      'appVersion': appVersion,
      'buildingCost': Building.cost,
      'buildingValue': Building.value,
      'shipCost': Building.shipCost,
      'demolishCost': demolishCost,
      'relocateCapitalCost': relocateCapitalCost,
      'tileGivePercent': tileGivePercent,
      'shipInvestmentPerHafen': shipInvestmentPerHafen,
      'religionChangePopularityCost': religionChangePopularityCost,
      'militarismPopularityFloor': militarismPopularityFloor,
      'warPopularityFloor': warPopularityFloor,
      'warWearinessCeilingStep': warWearinessCeilingStep,
      'warWearinessCeilingFloor': warWearinessCeilingFloor,
      'wearinessDecayYears': wearinessDecayYears,
      'foodSatisfactionStepCap': foodSatisfactionStepCap,
      'famineDesertionCapPercent': famineDesertionCapPercent,
      'famineArmyFloor': famineArmyFloor,
      'storeCapYears': storeCapYears,
      'hungerSecondYearPopularity': hungerSecondYearPopularity,
      'hungerLaterYearsPopularity': hungerLaterYearsPopularity,
      'taxRateMax': taxRateMax,
      'tributeTaxPercent': tributeTaxPercent,
      'taxPopularityStep': taxPopularityStep,
      'taxPopularityHighStep': taxPopularityHighStep,
      'recruitCostPerMan': recruitCostPerMan,
      'soeldnerCostPerMan': soeldnerCostPerMan,
      'cavalryWarMoves': cavalryWarMoves,
      'cavalryOpenFieldFactor': cavalryOpenFieldFactor,
      'cavalryFortDefenceFactor': cavalryFortDefenceFactor,
      'drillCap': Troop.drillCap,
      'minEventYear': minEventYear,
      'firstWarYear': firstWarYear,
      'firstEarthquakeYear': firstEarthquakeYear,
      'truceYears': truceYears,
      'warScoreBattleBonus': warScoreBattleBonus,
      'warScoreCapitalBonus': warScoreCapitalBonus,
      'warDecidedScore': warDecidedScore,
      'warClaimShareMin': warClaimShareMin,
      'warClaimShareMax': warClaimShareMax,
      'smallRealmValue': smallRealmValue,
      'minPlunderStrength': minPlunderStrength,
      'plunderLootPerStrength': plunderLootPerStrength,
      'plunderKillsPerStrength': plunderKillsPerStrength,
      'bankruptcyGraceTurns': bankruptcyGraceTurns,
      'uprisingPopularity': uprisingPopularity,
      'depositionPauseYears': depositionPauseYears,
      'depositionPopularity': depositionPopularity,
      'depositionAiOneIn': depositionAiOneIn,
      'favouriteShareStep': favouriteShareStep,
      'favouriteMemoryYears': favouriteMemoryYears,
      'aiFavouriteCount': aiFavouriteCount,
      'aiFavouriteShare': aiFavouriteShare,
      'warPopularityStep': warPopularityStep,
      'landfriedenYears': landfriedenYears,
      'landfriedenPauseYears': landfriedenPauseYears,
      'landfriedenPopularityCost': landfriedenPopularityCost,
      'outlawYears': outlawYears,
      'aiLandfriedenPopularity': aiLandfriedenPopularity,
      'aiLandfriedenOneIn': aiLandfriedenOneIn,
      'aiOutlawWarOneIn': aiOutlawWarOneIn,
      'aiOutlawWarAdvantage': aiOutlawWarAdvantage,
      'birthChanceAgeLimits': birthChanceAgeLimits,
      'birthChancePercents': birthChancePercents,
      'twinChancePercents': twinChancePercents,
      'guardCap': guardCap,
      'guardCost': guardCost,
      'economySpyCost': economySpyCost,
      'militarySpyCost': militarySpyCost,
      'assassinCost': assassinCost,
      'maxAgentsPerMission': maxAgentsPerMission,
      // Player statistics and achievements (2026-12-05).
      'achMinYearsForPlayed': minYearsForPlayed,
      'achBlitzMaxRounds': blitzMaxRounds,
      'achDavidOdds': davidOdds,
      for (final a in achievements) 'ach_${a.id}': a.tiers,
      'mapSizes': [
        for (final m in MapSize.values.reversed)
          {
            'name': m.name,
            'width': m.width,
            'height': m.height,
            'min': m.minRealmCount,
            'max': m.maxRealmCount,
            'default': m.defaultRealmCount,
          },
      ],
    };

/// FNV-1a over the code without comments and blank lines: rewording a
/// comment is no rule change and must not ask for a wiki review.
String _fingerprint(File file) {
  var hash = 0xcbf29ce484222325;
  for (final raw in file.readAsLinesSync()) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('//')) continue;
    for (final byte in utf8.encode('$line\n')) {
      hash = (hash ^ byte) * 0x100000001b3;
    }
  }
  return hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}

/// Page (path below `docs`) → repo-relative source files of its frontmatter.
Map<String, List<String>> _pageSources(Directory docs) => {
      for (final file in docs.listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.mdx'))
          file.path.substring(docs.path.length + 1): [
            for (final m in RegExp(r'^  - (\S+)$', multiLine: true)
                .allMatches(file.readAsStringSync().split('\n---').first))
              m.group(1)!,
          ],
    };

/// Every reason the wiki is out of date; empty when it is in step.
List<String> wikiProblems(String root, {bool reviewed = false}) {
  final docs = Directory('$root/wiki/src/content/docs');
  final data = File('$root/wiki/src/data/rules.json');
  final lockFile = File('$root/wiki/sources.lock.json');
  const encoder = JsonEncoder.withIndent('  ');
  final problems = <String>[];

  final pages = _pageSources(docs);
  final german = {
    for (final p in pages.keys)
      if (!p.startsWith('en/')) p,
  };
  final english = {
    for (final p in pages.keys)
      if (p.startsWith('en/')) p.substring(3),
  };
  for (final p in german.difference(english)) {
    problems.add('English page missing: $p');
  }
  for (final p in english.difference(german)) {
    problems.add('German page missing: $p');
  }

  final current = <String, Map<String, String>>{};
  for (final page in pages.keys.toList()..sort()) {
    final sources = pages[page]!;
    if (sources.isEmpty && page.split('/').last != 'index.mdx') {
      problems.add('$page names no sources');
    }
    current[page] = {};
    for (final source in sources) {
      final file = File('$root/$source');
      if (!file.existsSync()) {
        problems.add('$page: source not found: $source');
        continue;
      }
      current[page]![source] = _fingerprint(file);
    }
  }
  final covered = pages.values.expand((s) => s).toSet();
  for (final file in Directory('$root/$_rulesDir').listSync()) {
    final source = '$_rulesDir/${file.path.split('/').last}';
    if (!covered.contains(source)) problems.add('No page covers $source');
  }

  final dataText = '${encoder.convert(wikiData())}\n';
  if (reviewed) {
    data.parent.createSync(recursive: true);
    data.writeAsStringSync(dataText);
    lockFile.writeAsStringSync('${encoder.convert(current)}\n');
    return problems;
  }
  if (!data.existsSync() || data.readAsStringSync() != dataText) {
    problems.add('wiki/src/data/rules.json is out of date');
  }
  final lock = lockFile.existsSync()
      ? jsonDecode(lockFile.readAsStringSync()) as Map<String, dynamic>
      : const <String, dynamic>{};
  for (final page in current.keys) {
    final known = lock[page] as Map<String, dynamic>? ?? const {};
    for (final entry in current[page]!.entries) {
      if (known[entry.key] != entry.value) {
        problems.add('$page: ${entry.key} changed, review the page');
      }
    }
  }
  return problems;
}

void main(List<String> args) {
  final root = File.fromUri(Platform.script).parent.parent.parent.parent.path;
  final problems = wikiProblems(root, reviewed: args.contains('--reviewed'));
  for (final problem in problems) {
    stderr.writeln(problem);
  }
  if (problems.isNotEmpty) exitCode = 1;
}
