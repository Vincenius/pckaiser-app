/// Persistence behind the match service. The interface mirrors the
/// PostgreSQL data model (ARCHITECTURE.md) but lets the server start on
/// a plain JSON file store — the state is one JSON document either way,
/// so swapping in a Postgres-backed implementation later only touches
/// this file.
library;

import 'dart:convert';
import 'dart:io';

import 'championship.dart';
import 'models.dart';

abstract class GameStore {
  Future<PlayerRecord?> player(String id);
  Future<void> savePlayer(PlayerRecord player);

  /// Every registered player — only for rare broadcast jobs.
  Future<List<PlayerRecord>> allPlayers();

  /// A player's statistics document (`PlayerStats` JSON in game_core),
  /// null before their first counted turn. Kept apart from the players file:
  /// it changes on every commit and holds per-match bookkeeping.
  Future<Map<String, dynamic>?> playerStats(String playerId);
  Future<void> savePlayerStats(String playerId, Map<String, dynamic> stats);

  Future<MatchRecord?> match(String id);
  Future<void> saveMatch(MatchRecord match);
  Future<void> deleteMatch(String id);
  Future<List<MatchRecord>> matchesForPlayer(String playerId);

  /// Matches whose turn deadline has passed — the timeout sweep input.
  Future<List<MatchRecord>> expiredMatches(DateTime now);

  /// Every stored match regardless of status — the retention sweep input.
  Future<List<MatchRecord>> allMatches();

  /// Public matches still waiting for players — the lobby's open-games list.
  Future<List<MatchRecord>> publicWaitingMatches();

  /// The Weltmeisterschaft of [year] (championship.dart), or null.
  Future<ChampionshipRecord?> championship(int year);
  Future<void> saveChampionship(ChampionshipRecord record);

  /// Every championship ever held — the hall of fame's input. Never pruned.
  Future<List<ChampionshipRecord>> allChampionships();

  /// Messages of a match; empty when there are none. Deleted with the match.
  Future<ChatRecord> chat(String matchId);
  Future<void> saveChat(String matchId, ChatRecord chat);

  Future<Moderation> moderation();
  Future<void> saveModeration(Moderation moderation);

  Future<List<ReportRecord>> reports();
  Future<void> saveReport(ReportRecord report);
  Future<void> deleteReport(String id);
}

/// Volatile store for tests and local development.
class InMemoryStore implements GameStore {
  final Map<String, PlayerRecord> _players = {};
  final Map<String, Map<String, dynamic>> _stats = {};
  final Map<String, MatchRecord> _matches = {};
  final Map<int, ChampionshipRecord> _championships = {};
  final Map<String, ChatRecord> _chats = {};
  final Map<String, ReportRecord> _reports = {};
  Moderation _moderation = Moderation();

  @override
  Future<PlayerRecord?> player(String id) async => _players[id];

  @override
  Future<void> savePlayer(PlayerRecord player) async =>
      _players[player.id] = player;

  @override
  Future<List<PlayerRecord>> allPlayers() async => _players.values.toList();

  @override
  Future<Map<String, dynamic>?> playerStats(String playerId) async =>
      _stats[playerId];

  @override
  Future<void> savePlayerStats(
          String playerId, Map<String, dynamic> stats) async =>
      _stats[playerId] = stats;

  @override
  Future<MatchRecord?> match(String id) async => _matches[id];

  @override
  Future<void> saveMatch(MatchRecord match) async => _matches[match.id] = match;

  @override
  Future<void> deleteMatch(String id) async {
    _matches.remove(id);
    _chats.remove(id);
  }

  @override
  Future<List<MatchRecord>> matchesForPlayer(String playerId) async => [
        for (final m in _matches.values)
          if (m.playerById(playerId) != null) m,
      ];

  @override
  Future<List<MatchRecord>> expiredMatches(DateTime now) async => [
        for (final m in _matches.values)
          if (m.status == MatchStatus.active &&
              m.turnDeadline != null &&
              m.turnDeadline!.isBefore(now))
            m,
      ];

  @override
  Future<List<MatchRecord>> publicWaitingMatches() async => [
        for (final m in _matches.values)
          if (m.status == MatchStatus.waiting && m.settings.isPublic) m,
      ];

  @override
  Future<List<MatchRecord>> allMatches() async => _matches.values.toList();

  @override
  Future<ChampionshipRecord?> championship(int year) async =>
      _championships[year];

  @override
  Future<void> saveChampionship(ChampionshipRecord record) async =>
      _championships[record.year] = record;

  @override
  Future<List<ChampionshipRecord>> allChampionships() async =>
      _championships.values.toList();

  @override
  Future<ChatRecord> chat(String matchId) async =>
      _chats[matchId] ?? ChatRecord();

  @override
  Future<void> saveChat(String matchId, ChatRecord chat) async =>
      _chats[matchId] = chat;

  @override
  Future<Moderation> moderation() async => _moderation;

  @override
  Future<void> saveModeration(Moderation moderation) async =>
      _moderation = moderation;

  @override
  Future<List<ReportRecord>> reports() async => _reports.values.toList();

  @override
  Future<void> saveReport(ReportRecord report) async =>
      _reports[report.id] = report;

  @override
  Future<void> deleteReport(String id) async => _reports.remove(id);
}

/// Durable single-node store: one JSON file per match plus a players
/// file, written atomically (same pattern as the client's SaveService).
class FileStore implements GameStore {
  FileStore(this.directory) {
    Directory('$directory/matches').createSync(recursive: true);
    Directory('$directory/messages').createSync(recursive: true);
    Directory('$directory/stats').createSync(recursive: true);
  }

  final String directory;

  File get _playersFile => File('$directory/players.json');
  File get _championshipsFile => File('$directory/championships.json');
  File get _moderationFile => File('$directory/moderation.json');
  File get _reportsFile => File('$directory/reports.json');
  File _chatFile(String id) => File('$directory/messages/$id.json');
  File _matchFile(String id) => File('$directory/matches/$id.json');
  File _statsFile(String id) => File('$directory/stats/$id.json');

  /// Player ids become file names. Exactly the ids `registerPlayer` accepts
  /// (`_` included): a narrower set silently dropped those players' stats.
  static final _safeId = RegExp(r'^[0-9A-Za-z_-]{1,64}$');

  Map<String, dynamic> _readJson(File file) => file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>()
      : <String, dynamic>{};

  /// Keeps temp names unique within this process.
  var _tmpSeq = 0;

  Future<void> _writeAtomic(File file, Object json) async {
    // Unique per process and write: the announce tool runs as a second
    // process on the same store, and a shared `<file>.tmp` let one writer
    // rename the other's half-written file.
    final tmp = File('${file.path}.$pid.${_tmpSeq++}.tmp');
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<PlayerRecord?> player(String id) async {
    final all = _readJson(_playersFile);
    final json = all[id];
    if (json == null) return null;
    return PlayerRecord.fromJson((json as Map).cast<String, dynamic>());
  }

  @override
  Future<List<PlayerRecord>> allPlayers() async => [
        for (final json in _readJson(_playersFile).values)
          PlayerRecord.fromJson((json as Map).cast<String, dynamic>()),
      ];

  @override
  Future<Map<String, dynamic>?> playerStats(String playerId) async {
    if (!_safeId.hasMatch(playerId)) return null;
    final file = _statsFile(playerId);
    return file.existsSync() ? _readJson(file) : null;
  }

  @override
  Future<void> savePlayerStats(
      String playerId, Map<String, dynamic> stats) async {
    if (!_safeId.hasMatch(playerId)) return;
    await _writeAtomic(_statsFile(playerId), stats);
  }

  @override
  Future<void> savePlayer(PlayerRecord player) async {
    final all = _readJson(_playersFile);
    all[player.id] = player.toJson();
    await _writeAtomic(_playersFile, all);
  }

  @override
  Future<MatchRecord?> match(String id) async {
    // The id becomes a file name — never trust it as a path. Covers both
    // id schemes: 5-letter room codes and legacy UUIDs.
    if (!RegExp(r'^[0-9A-Za-z-]{1,64}$').hasMatch(id)) return null;
    final file = _matchFile(id);
    if (!file.existsSync()) return null;
    return MatchRecord.fromJson(_readJson(file));
  }

  @override
  Future<void> saveMatch(MatchRecord match) async {
    final file = _matchFile(match.id);
    if (!file.existsSync()) {
      // A new match, maybe under a reused room code. [saveChat] checks for
      // the match before its async write, so a message sent while the old
      // match was deleted can land after the delete: never hand it on.
      final chat = _chatFile(match.id);
      if (chat.existsSync()) chat.deleteSync();
    }
    await _writeAtomic(file, match.toJson());
  }

  @override
  Future<void> deleteMatch(String id) async {
    // Same path guard as [match] — the id becomes a file name.
    if (!RegExp(r'^[0-9A-Za-z-]{1,64}$').hasMatch(id)) return;
    final file = _matchFile(id);
    if (file.existsSync()) file.deleteSync();
    final chat = _chatFile(id);
    if (chat.existsSync()) chat.deleteSync();
  }

  @override
  Future<List<MatchRecord>> allMatches() async {
    final records = <MatchRecord>[];
    for (final f in Directory('$directory/matches').listSync()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        records.add(MatchRecord.fromJson(_readJson(f)));
      } catch (e) {
        // One corrupt/legacy document must not 500 every lobby list and
        // halt the timeout sweep for the whole deployment — skip it.
        print('[store] skipping unreadable match ${f.path}: $e');
      }
    }
    return records;
  }

  @override
  Future<List<MatchRecord>> matchesForPlayer(String playerId) async => [
        for (final m in await allMatches())
          if (m.playerById(playerId) != null) m,
      ];

  @override
  Future<List<MatchRecord>> expiredMatches(DateTime now) async => [
        for (final m in await allMatches())
          if (m.status == MatchStatus.active &&
              m.turnDeadline != null &&
              m.turnDeadline!.isBefore(now))
            m,
      ];

  @override
  Future<List<MatchRecord>> publicWaitingMatches() async => [
        for (final m in await allMatches())
          if (m.status == MatchStatus.waiting && m.settings.isPublic) m,
      ];

  @override
  Future<ChampionshipRecord?> championship(int year) async {
    final json = _readJson(_championshipsFile)['$year'];
    if (json == null) return null;
    return ChampionshipRecord.fromJson((json as Map).cast<String, dynamic>());
  }

  @override
  Future<void> saveChampionship(ChampionshipRecord record) async {
    final all = _readJson(_championshipsFile);
    all['${record.year}'] = record.toJson();
    await _writeAtomic(_championshipsFile, all);
  }

  @override
  Future<List<ChampionshipRecord>> allChampionships() async => [
        for (final json in _readJson(_championshipsFile).values)
          ChampionshipRecord.fromJson((json as Map).cast<String, dynamic>()),
      ];

  @override
  Future<ChatRecord> chat(String matchId) async {
    if (!RegExp(r'^[0-9A-Za-z-]{1,64}$').hasMatch(matchId)) {
      return ChatRecord();
    }
    return ChatRecord.fromJson(_readJson(_chatFile(matchId)));
  }

  @override
  Future<void> saveChat(String matchId, ChatRecord chat) async {
    if (!RegExp(r'^[0-9A-Za-z-]{1,64}$').hasMatch(matchId)) return;
    // The match may have been deleted meanwhile: its room code can be reused
    // and the next match must not inherit the messages.
    if (!_matchFile(matchId).existsSync()) return;
    await _writeAtomic(_chatFile(matchId), chat.toJson());
  }

  @override
  Future<Moderation> moderation() async =>
      Moderation.fromJson(_readJson(_moderationFile));

  @override
  Future<void> saveModeration(Moderation moderation) =>
      _writeAtomic(_moderationFile, moderation.toJson());

  @override
  Future<List<ReportRecord>> reports() async => [
        for (final json in _readJson(_reportsFile).values)
          ReportRecord.fromJson((json as Map).cast<String, dynamic>()),
      ];

  @override
  Future<void> saveReport(ReportRecord report) async {
    final all = _readJson(_reportsFile);
    all[report.id] = report.toJson();
    await _writeAtomic(_reportsFile, all);
  }

  @override
  Future<void> deleteReport(String id) async {
    final all = _readJson(_reportsFile)..remove(id);
    await _writeAtomic(_reportsFile, all);
  }
}
