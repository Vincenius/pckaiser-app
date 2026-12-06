/// Server-side records (ARCHITECTURE.md "Data Model"). The game state
/// itself stays a `game_core` JSON document — these records only carry
/// the orchestration metadata around it.
library;

import 'dart:math';

import 'championship.dart';

export 'chat_models.dart';

/// The notification kinds the server sends (the `kind` in every FCM data
/// payload, and the wire keys of the client's notification settings —
/// `[DESIGNED 2026-08-24, user request]`). Kinds listed in [optional] can
/// be switched off per player (Options ▸ Notifications, all on by
/// default); everything else is essential — a player must always learn
/// that the game is waiting for THEM, and that a silent match is about to
/// be deleted.
///
/// Keep the strings in sync with the client's `SettingsService`
/// notification keys; they travel over `PATCH /players/:id`.
abstract final class PushKind {
  static const String yourTurn = 'your_turn';
  static const String yourDecision = 'your_decision';
  static const String warStarted = 'war_started';
  static const String warStartFixed = 'war_start_fixed';
  static const String warStartSoon = 'war_start_soon';
  static const String matchExpiring = 'match_expiring';

  /// "The Weltmeisterschaft sign-up is open" (championship.dart) — sent to
  /// the FCM TOPIC every opted-in device subscribes to, not per player, so
  /// it reaches players who never played online. The client switches it
  /// off by unsubscribing; listed in [optional] so the opt-out still
  /// round-trips through the player record like the other switches.
  static const String championship = 'championship';

  /// "The Weltmeisterschaft has begun" — to every participant at the start.
  static const String championshipStarted = 'championship_started';

  /// "New message from …" (message_service.dart), without its text.
  static const String message = 'message';

  /// Switchable in the client's options: messages, the war-scheduling courtesy
  /// pushes (the declaration, the fixed appointment and the quarter-hour
  /// reminder — none of them is the only way to learn about the war, the
  /// preparation window itself arrives as a decision) and the yearly
  /// championship announcement.
  static const Set<String> optional = {
    warStarted,
    warStartFixed,
    warStartSoon,
    championship,
    message,
  };
}

/// RFC-4122 v4 UUID from a secure random source — avoids a package
/// dependency for the one thing we need.
String uuidV4() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

/// Room code for a match: 5 uppercase letters, short enough to read out
/// loud or type by hand. 26⁵ ≈ 11.9M codes — the service retries on the
/// rare collision with an existing match.
String matchCode() {
  const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  final rng = Random.secure();
  return String.fromCharCodes(
      List.generate(5, (_) => letters.codeUnitAt(rng.nextInt(letters.length))));
}

/// A registered device (`players` table). No auth in V2's first cut:
/// the UUID is generated on the device and IS the identity.
class PlayerRecord {
  PlayerRecord({
    required this.id,
    required this.displayName,
    this.fcmToken,
    Set<String>? pushOptOut,
    this.appVersion,
    this.locale,
    DateTime? createdAt,
  })  : pushOptOut = pushOptOut ?? <String>{},
        createdAt = createdAt ?? DateTime.now().toUtc();

  factory PlayerRecord.fromJson(Map<String, dynamic> json) => PlayerRecord(
        id: json['id'] as String,
        displayName: json['display_name'] as String,
        fcmToken: json['fcm_token'] as String?,
        // Additive field (2026-08-24): rows written before it default to
        // "everything on", which is also the client's default.
        pushOptOut: {
          for (final k in (json['push_opt_out'] as List? ?? const []))
            if (k is String) k,
        },
        // Additive field (2026-10-26): builds before 0.3.0 never report it.
        appVersion: json['app_version'] as String?,
        // Additive field (2026-12-03): null until the app next reports it.
        locale: json['locale'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  final String id;
  String displayName;
  String? fcmToken;

  /// OPTIONAL notification kinds this player switched off (Options ▸
  /// Notifications, `[DESIGNED 2026-08-24, user request]`) — [PushKind]
  /// values. Stored as an opt-OUT list so a kind added by a later build is
  /// on by default for everyone, exactly like a fresh install.
  /// Kinds outside [PushKind.optional] are never suppressed: a player must
  /// always learn that it is their move.
  final Set<String> pushOptOut;

  /// The app build this player last launched with (reported since 0.3.0,
  /// with the push token). Null = an older build. Lets a one-off notice
  /// reach exactly the players an app-side feature cannot (see
  /// `MatchService.announceChampionshipToOldBuilds`).
  String? appVersion;

  /// UI language ('de'/'en') of the app's last profile request, so a push
  /// reads in the player's language. Null = never reported (German).
  String? locale;

  final DateTime createdAt;

  /// Whether [kind] may be sent to this player — the ONE gate every
  /// optional push passes through (`MatchService._pushTarget`).
  bool wantsPush(String kind) =>
      !PushKind.optional.contains(kind) || !pushOptOut.contains(kind);

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'fcm_token': fcmToken,
        'push_opt_out': pushOptOut.toList()..sort(),
        if (appVersion != null) 'app_version': appVersion,
        if (locale != null) 'locale': locale,
        'created_at': createdAt.toIso8601String(),
      };
}

/// One seat in a match (`match_players` row): which device plays which
/// realm slot, plus the founder setup used once the match starts.
class MatchPlayer {
  MatchPlayer({
    required this.playerId,
    required this.turnOrder,
    required this.slot,
    required this.founderName,
    required this.gender,
    required this.dorfName,
    this.color,
    this.idleTurns = 0,
    this.lastIdleYear = 0,
  });

  factory MatchPlayer.fromJson(Map<String, dynamic> json) => MatchPlayer(
        playerId: json['player_id'] as String,
        turnOrder: json['turn_order'] as int,
        slot: json['dynasty_index'] as int,
        founderName: json['founder_name'] as String,
        gender: json['gender'] as int,
        dorfName: json['dorf_name'] as String,
        // Additive field — seats from older rows keep the default color.
        color: json['color'] as int?,
        idleTurns: json['idle_turns'] as int? ?? 0,
        lastIdleYear: json['last_idle_year'] as int? ?? 0,
      );

  final String playerId;

  /// 0-based join order — equals the `humanPlayer` index inside the
  /// game state's dynasties. Mutable: seats are renumbered when someone
  /// leaves a waiting match so the sequence stays contiguous.
  int turnOrder;

  /// Realm slot 1–30 (`dynasty_index`).
  final int slot;

  final String founderName;
  final int gender;
  final String dorfName;

  /// Chosen map color (ARGB), or null = the client's slot-derived default.
  /// Passed into `HumanPlayerSetup.color` when the match starts.
  final int? color;

  /// Consecutive turns this seat let expire by timeout (never showed up),
  /// at most one per in-game year: a player holding several realms misses
  /// several turns a year. Reset to 0 on any submitted action / end-turn.
  /// Once it reaches 3 the match creator may kick the seat and hand its
  /// realm to the AI (`POST /matches/:id/kick`); in the championship the
  /// sweep kicks it.
  int idleTurns;

  /// In-game year of the last turn counted in [idleTurns] (0 = none).
  int lastIdleYear;

  Map<String, dynamic> toJson() => {
        'player_id': playerId,
        'turn_order': turnOrder,
        'dynasty_index': slot,
        'founder_name': founderName,
        'gender': gender,
        'dorf_name': dorfName,
        if (color != null) 'color': color,
        'idle_turns': idleTurns,
        if (lastIdleYear != 0) 'last_idle_year': lastIdleYear,
      };
}

/// Host-configurable match settings (`matches.settings`).
class MatchSettings {
  MatchSettings({
    this.turnTimeoutHours,
    this.warRoundTimeoutSeconds = 600,
    this.reformationYear = 1020,
    this.ottomanYear = 1040,
    this.warStartYear = 1010,
    this.suggestChildNames = true,
    this.aiDifficulty = 'mittel',
    this.mapSize = 'gross',
    this.ruleset = 'modern',
    this.realmCount,
    this.isPublic = false,
    this.template,
    this.championship,
    int? seed,
  }) : seed = seed ?? Random.secure().nextInt(1 << 31);

  /// Longest turn timer the app offers (7 days).
  static const maxTurnTimeoutHours = 168;

  /// Longest war-round timer the app offers (30 minutes).
  static const maxWarRoundTimeoutSeconds = 30 * 60;

  factory MatchSettings.fromJson(Map<String, dynamic> json) => MatchSettings(
        // Floored at the boundary: a zero/negative timer off the wire would
        // arm every deadline already expired, so the sweep auto-plays the
        // whole match. (Like ai_difficulty, normalized here so the views
        // never echo a value the game doesn't actually play.) Capped at the
        // longest the app offers: a huge value pushed every deadline past
        // DateTime's range, so starting or advancing the match threw.
        turnTimeoutHours: switch (json['turn_timeout_hours'] as int?) {
          null => null,
          final h when h < 1 => 1,
          final h when h > maxTurnTimeoutHours => maxTurnTimeoutHours,
          final h => h,
        },
        warRoundTimeoutSeconds: switch (json['war_round_timeout'] as int? ?? 600) {
          final s when s < 60 => 60,
          final s when s > maxWarRoundTimeoutSeconds => maxWarRoundTimeoutSeconds,
          final s => s,
        },
        reformationYear: json['reformation_year'] as int? ?? 1020,
        ottomanYear: json['ottoman_year'] as int? ?? 1040,
        warStartYear: json['war_start_year'] as int? ?? 1010,
        suggestChildNames: json['suggest_child_names'] as bool? ?? true,
        // Normalized at the boundary: an unknown client value would
        // otherwise be stored and echoed to every seat while the game
        // silently plays mittel — the views must never lie about the
        // difficulty actually in effect.
        aiDifficulty: switch (json['ai_difficulty']) {
          'leicht' || 'mittel' || 'schwer' => json['ai_difficulty'] as String,
          _ => 'mittel',
        },
        // Additive (2026-07-21, map sizes): older matches and clients are
        // always the original large world. Normalized like ai_difficulty.
        mapSize: switch (json['map_size']) {
          'klein' || 'mittel' || 'gross' => json['map_size'] as String,
          _ => 'gross',
        },
        // Additive (2026-12-05, classic online): older matches and clients
        // are modern. Normalized like ai_difficulty.
        ruleset: switch (json['ruleset']) {
          'classic' || 'modern' => json['ruleset'] as String,
          _ => 'modern',
        },
        realmCount: json['realm_count'] as int?,
        isPublic: json['is_public'] as bool? ?? false,
        // Additive (matchmaking rooms): ordinary player-hosted matches
        // carry no template. Never accepted off the wire — the API strips
        // it like the seed, so only the server can host a template room.
        template: json['template'] as String?,
        // Additive (2026-10-26, Weltmeisterschaft): stripped off the wire
        // like the template — only the server hosts a championship.
        championship: json['championship'] as int?,
        seed: json['seed'] as int?,
      );

  /// null = no turn timer (PROJECT_REQUIREMENTS: off/12h/24h/48h/7d).
  final int? turnTimeoutHours;

  /// Short clock for awaited war-round input (ARCHITECTURE "war clock").
  final int warRoundTimeoutSeconds;

  final int reformationYear;
  final int ottomanYear;

  /// First year war declarations are allowed (§11.1; original 1010).
  final int warStartYear;

  /// Prefill the newborn-naming dialog with a suggested name — passed into
  /// the game world at start as `GameState.suggestChildNames`.
  final bool suggestChildNames;

  /// AI opponent strength ('leicht' | 'mittel' | 'schwer') — kept as the
  /// raw string here (this file stays free of `game_core`); parsed via
  /// `AiDifficulty.fromName` when the world is built, so an unknown value
  /// safely falls back to 'mittel'.
  final String aiDifficulty;

  /// World size ('klein' | 'mittel' | 'gross') — raw string like
  /// [aiDifficulty]; parsed via `MapSize.fromName` when the world is built.
  final String mapSize;

  /// Ruleset ('classic' | 'modern') — raw string like [aiDifficulty];
  /// parsed via `Ruleset.fromName` when the world is built. Server-hosted
  /// rooms and the championship always keep the default 'modern'.
  final String ruleset;

  /// Realm slots in play; null = the size's default. Clamped into the
  /// size's valid range by the service when seating/starting (never
  /// trusted raw — an out-of-range value must not 500 the match start).
  final int? realmCount;

  /// Public match: listed in the lobby's open-games list so anyone can
  /// join, not only those who know the room code. Default private.
  final bool isPublic;

  /// Matchmaking-room type this match was opened as ('blitz' | 'standard' |
  /// 'kaiserreich', see `match_templates.dart`), or null for an ordinary
  /// player-hosted match. Template rooms are server-hosted: they have no
  /// creator, start on their own and are replaced when they do.
  final String? template;

  /// The year of the Weltmeisterschaft this match hosts
  /// (`championship.dart`), or null. Server-hosted like a template room
  /// (no creator, never deleted by leaving) but it starts on its fixed date
  /// only, and its final ranking is recorded.
  final int? championship;

  final int seed;

  /// [includeSeed] is for persistence only. Client-facing views must pass
  /// false: newGame/startGame are deterministic on the seed, so exposing it
  /// lets anyone precompute the map and future random rolls —
  /// `visibleStateFor` zeroes `rngSeed` for exactly this reason.
  Map<String, dynamic> toJson({bool includeSeed = true}) => {
        'turn_timeout_hours': turnTimeoutHours,
        'war_round_timeout': warRoundTimeoutSeconds,
        'reformation_year': reformationYear,
        'ottoman_year': ottomanYear,
        'war_start_year': warStartYear,
        'suggest_child_names': suggestChildNames,
        'ai_difficulty': aiDifficulty,
        'map_size': mapSize,
        'ruleset': ruleset,
        if (realmCount != null) 'realm_count': realmCount,
        'is_public': isPublic,
        if (template != null) 'template': template,
        if (championship != null) 'championship': championship,
        if (includeSeed) 'seed': seed,
      };
}

enum MatchStatus { waiting, active, finished }

/// A match (`matches` row). [stateJson] is the authoritative `game_core`
/// document once the match started; null while waiting for players.
class MatchRecord {
  MatchRecord({
    required this.id,
    this.humanCount,
    required this.settings,
    required this.players,
    this.status = MatchStatus.waiting,
    this.stateJson,
    this.turnDeadline,
    this.autoStartAt,
    this.warReminderFor,
    this.warPrepFallbackDeadline,
    this.expiryWarnedAt,
    this.winnerPlayerId,
    this.revision = 0,
    List<ChampionshipStanding>? championshipExits,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : championshipExits = championshipExits ?? [],
        createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  factory MatchRecord.fromJson(Map<String, dynamic> json) => MatchRecord(
        id: json['id'] as String,
        humanCount: json['human_count'] as int?,
        settings:
            MatchSettings.fromJson(json['settings'] as Map<String, dynamic>),
        players: [
          for (final p in json['players'] as List)
            MatchPlayer.fromJson((p as Map).cast<String, dynamic>()),
        ],
        status: MatchStatus.values.byName(json['status'] as String),
        stateJson: (json['state'] as Map?)?.cast<String, dynamic>(),
        turnDeadline: json['turn_deadline'] == null
            ? null
            : DateTime.parse(json['turn_deadline'] as String),
        // Additive field — ordinary matches never start on a schedule.
        autoStartAt: json['auto_start_at'] == null
            ? null
            : DateTime.parse(json['auto_start_at'] as String),
        // Additive field — pre-scheduling records sent no war reminder.
        warReminderFor: json['war_reminder_for'] == null
            ? null
            : DateTime.parse(json['war_reminder_for'] as String),
        // Additive field — pre-2026-08-09 records reconstruct it from the
        // running turn deadline (see MatchService._commit).
        warPrepFallbackDeadline: json['war_prep_fallback_deadline'] == null
            ? null
            : DateTime.parse(json['war_prep_fallback_deadline'] as String),
        // Additive field — pre-retention records were never warned.
        expiryWarnedAt: json['expiry_warned_at'] == null
            ? null
            : DateTime.parse(json['expiry_warned_at'] as String),
        winnerPlayerId: json['winner'] as String?,
        // Additive field — counts from 0 on older records.
        revision: json['revision'] as int? ?? 0,
        // Additive field — only championship matches ever record exits.
        championshipExits: [
          for (final s in json['championship_exits'] as List? ?? const [])
            ChampionshipStanding.fromJson((s as Map).cast<String, dynamic>()),
        ],
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  final String id;

  /// Legacy pre-room-code field: matches used to fix their seat count at
  /// creation and auto-start when full. New matches leave it null — the
  /// creator starts the game explicitly (`POST /matches/:id/start`).
  final int? humanCount;

  final MatchSettings settings;
  final List<MatchPlayer> players;
  MatchStatus status;
  Map<String, dynamic>? stateJson;
  DateTime? turnDeadline;

  /// When a waiting matchmaking room starts even though it never filled up
  /// (armed once `MatchTemplate.fallbackSeats` players have joined, cleared
  /// again if the room drops back below that). Null on every ordinary match
  /// and on a room that is still too empty to schedule.
  DateTime? autoStartAt;

  /// The agreed war start this match was already REMINDED of (the ~15 min
  /// "duel starts soon" push) — sent at most once per agreed start time.
  DateTime? warReminderFor;

  /// The war preparation's FALLBACK start (declaration + full turn timer),
  /// kept separately from [turnDeadline] because the combatants may revise
  /// their appointment while the window runs (`WarPrepPlan`, 2026-08-09):
  /// agreeing on a time moves the deadline to it, WITHDRAWING the agreement
  /// has to fall back to this fixed instant instead of silently granting
  /// another full timer. Null outside a war preparation (and in a match
  /// without a turn timer).
  DateTime? warPrepFallbackDeadline;

  /// When the retention sweep warned this (active, stalled) match that it
  /// will be deleted. Cleared again by the sweep once [updatedAt] moves past
  /// it — any activity cancels the pending expiry. Null = never warned.
  DateTime? expiryWarnedAt;

  String? winnerPlayerId;

  /// Raised on every save; a client waiting for changes compares it.
  int revision;

  /// Championship matches only: every seat that dropped out, in the order
  /// it happened (eliminated, left or kicked) — the basis of the final
  /// ranking. Kept here, not derived later: a leaving or kicked seat is
  /// removed from [players].
  final List<ChampionshipStanding> championshipExits;

  final DateTime createdAt;
  DateTime updatedAt;

  MatchPlayer? playerById(String playerId) {
    for (final p in players) {
      if (p.playerId == playerId) return p;
    }
    return null;
  }

  MatchPlayer? playerBySlot(int slot) {
    for (final p in players) {
      if (p.slot == slot) return p;
    }
    return null;
  }

  /// The seat whose [MatchPlayer.turnOrder] equals [turnOrder] (= the
  /// `humanPlayer` index a dynasty carries after conquests/inheritances).
  MatchPlayer? playerByTurnOrder(int turnOrder) {
    for (final p in players) {
      if (p.turnOrder == turnOrder) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'human_count': humanCount,
        'settings': settings.toJson(),
        'players': [for (final p in players) p.toJson()],
        'status': status.name,
        'state': stateJson,
        'turn_deadline': turnDeadline?.toIso8601String(),
        'auto_start_at': autoStartAt?.toIso8601String(),
        'war_reminder_for': warReminderFor?.toIso8601String(),
        'war_prep_fallback_deadline':
            warPrepFallbackDeadline?.toIso8601String(),
        'expiry_warned_at': expiryWarnedAt?.toIso8601String(),
        'winner': winnerPlayerId,
        'revision': revision,
        if (championshipExits.isNotEmpty)
          'championship_exits': [
            for (final s in championshipExits) s.toJson(),
          ],
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
