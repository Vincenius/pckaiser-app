import 'ai_difficulty.dart';
import 'chronicle.dart';
import 'constants.dart';
import 'deposition.dart';
import 'dynasty.dart';
import 'favourites.dart';
import 'election.dart';
import 'game_event.dart';
import 'pending_decision.dart';
import 'landfrieden.dart';
import 'person.dart';
import 'realm.dart';
import 'ruleset.dart';
import 'versioning.dart';
import 'war.dart';
import 'world_map.dart';

/// The complete game state (ORIGINAL_GAME.md §2). One JSON document — the
/// same schema is saved locally and stored in the server's JSONB column;
/// it must stay forward-compatible (add fields, never remove).
class GameState {
  GameState({
    this.schemaVersion = currentSchemaVersion,
    String? gameId,
    required this.year,
    required this.reformationYear,
    required this.ottomanYear,
    this.warStartYear = 1010,
    this.suggestChildNames = true,
    this.aiDifficulty = AiDifficulty.mittel,
    this.ruleset = Ruleset.modern,
    this.grainPrice = 0,
    this.cattlePrice = 0,
    this.kaiserId,
    this.sultanId,
    this.kaiserPot = 0,
    this.sultanPot = 0,
    List<int>? kurfuerstenIds,
    List<ChronicleRecord>? kaiserChronicle,
    List<ChronicleRecord>? sultanChronicle,
    Map<int, Person>? persons,
    this.nextPersonId = 1,
    this.nextUnitId = 1,
    List<AssassinationOrder>? assassinationOrders,
    this.currentPlayer = 1,
    required this.map,
    required this.realms,
    required this.dynasties,
    required this.rngSeed,
    this.activeElection,
    this.depositionVote,
    this.lastDepositionYear = 0,
    this.deposedKaiserId,
    this.favourites,
    this.landfrieden,
    this.landfriedenAllowedFrom = 0,
    this.depositionUnlocked = false,
    this.tributeThisYear = 0,
    this.tributeLastYear = 0,
    this.activeWar,
    List<PendingDecision>? pendingDecisions,
    List<GameEvent>? events,
    this.prunedEventCount = 0,
    Map<int, int>? recapBaselines,
    Map<int, int>? recapHeld,
    this.turnStartEvent = 0,
    this.humanLossReason,
    this.aiTurnActed = false,
  })  : gameId = gameId ?? legacyGameId(map),
        assert(realms.length == dynasties.length),
        assert(realms.isNotEmpty && realms.length <= World.realmCount),
        kurfuerstenIds = kurfuerstenIds ?? [],
        kaiserChronicle = kaiserChronicle ?? [],
        sultanChronicle = sultanChronicle ?? [],
        persons = persons ?? {},
        assassinationOrders = assassinationOrders ?? [],
        pendingDecisions = pendingDecisions ?? [],
        events = events ?? [],
        recapBaselines = recapBaselines ?? {},
        recapHeld = recapHeld ?? {};

  factory GameState.fromJson(Map<String, dynamic> raw) {
    // Older documents are migrated up to the current schema first; newer
    // ones (from a future app version) are rejected with a clear error.
    final json = migrateGameStateJson(raw);
    final state = GameState(
        schemaVersion: json['schemaVersion'] as int? ?? 1,
        // Additive (2026-12-05) — older saves get an id from their terrain.
        gameId: json['gameId'] as String?,
        year: json['year'] as int,
        reformationYear: json['reformationYear'] as int,
        ottomanYear: json['ottomanYear'] as int,
        // Additive — old saves default to the original §11.1 war gate (1010).
        warStartYear: json['warStartYear'] as int? ?? 1010,
        // Additive — old saves keep the prefilled name suggestion.
        suggestChildNames: json['suggestChildNames'] as bool? ?? true,
        // Additive — old saves play the pre-difficulty AI (= mittel).
        aiDifficulty: AiDifficulty.fromName(json['aiDifficulty'] as String?),
        // Additive — old saves were played by the modern rules.
        ruleset: Ruleset.fromName(json['ruleset'] as String?),
        grainPrice: (json['grainPrice'] as num? ?? 0).toDouble(),
        cattlePrice: (json['cattlePrice'] as num? ?? 0).toDouble(),
        kaiserId: json['kaiserId'] as int?,
        sultanId: json['sultanId'] as int?,
        kaiserPot: json['kaiserPot'] as int? ?? 0,
        sultanPot: json['sultanPot'] as int? ?? 0,
        // toList(): `cast` alone aliases the source list (toJson emits the
        // live list) — a fromJson(toJson()) clone would share the electors.
        kurfuerstenIds: (json['kurfuerstenIds'] as List?)?.cast<int>().toList(),
        kaiserChronicle: _recordList(json['kaiserChronicle']),
        sultanChronicle: _recordList(json['sultanChronicle']),
        persons: {
          for (final p in (json['persons'] as List? ?? const []))
            (p as Map)['id'] as int: Person.fromJson(p.cast<String, dynamic>()),
        },
        nextPersonId: json['nextPersonId'] as int? ?? 1,
        // Additive — the unit-id counter starts fresh for older saves; the
        // post-load pass below lifts it above every id already in play and
        // assigns ids to units that predate it.
        nextUnitId: json['nextUnitId'] as int? ?? 1,
        assassinationOrders: (json['assassinationOrders'] as List?)
            ?.map((o) =>
                AssassinationOrder.fromJson((o as Map).cast<String, dynamic>()))
            .toList(),
        currentPlayer: json['currentPlayer'] as int? ?? 1,
        map: WorldMap.fromJson((json['map'] as Map).cast<String, dynamic>()),
        realms: (json['realms'] as List)
            .map((r) => Realm.fromJson((r as Map).cast<String, dynamic>()))
            .toList(),
        dynasties: (json['dynasties'] as List)
            .map((d) => Dynasty.fromJson((d as Map).cast<String, dynamic>()))
            .toList(),
        rngSeed: json['rngSeed'] as int,
        activeElection: json['activeElection'] == null
            ? null
            : ActiveElection.fromJson(
                (json['activeElection'] as Map).cast<String, dynamic>()),
        // Additive (2027-01-01).
        depositionVote: json['depositionVote'] == null
            ? null
            : DepositionVote.fromJson(
                (json['depositionVote'] as Map).cast<String, dynamic>()),
        lastDepositionYear: json['lastDepositionYear'] as int? ?? 0,
        deposedKaiserId: json['deposedKaiserId'] as int?,
        favourites: json['favourites'] == null
            ? null
            : Favourites.fromJson(
                (json['favourites'] as Map).cast<String, dynamic>()),
        landfrieden: json['landfrieden'] == null
            ? null
            : Landfrieden.fromJson(
                (json['landfrieden'] as Map).cast<String, dynamic>()),
        landfriedenAllowedFrom: json['landfriedenAllowedFrom'] as int? ?? 0,
        depositionUnlocked: json['depositionUnlocked'] as bool? ?? false,
        tributeThisYear: json['tributeThisYear'] as int? ?? 0,
        tributeLastYear: json['tributeLastYear'] as int? ?? 0,
        activeWar: json['activeWar'] == null
            ? null
            : ActiveWar.fromJson(
                (json['activeWar'] as Map).cast<String, dynamic>()),
        pendingDecisions: (json['pendingDecisions'] as List?)
            ?.map((d) =>
                PendingDecision.fromJson((d as Map).cast<String, dynamic>()))
            .toList(),
        events: (json['events'] as List?)
            ?.map((e) => GameEvent.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        prunedEventCount: json['prunedEventCount'] as int? ?? 0,
        recapBaselines: {
          for (final e in ((json['recapBaselines'] as Map?) ?? {}).entries)
            int.parse(e.key as String): e.value as int,
        },
        // Additive (2026-12-04) — older states owe no held-back news.
        recapHeld: {
          for (final e in ((json['recapHeld'] as Map?) ?? {}).entries)
            int.parse(e.key as String): e.value as int,
        },
        turnStartEvent: json['turnStartEvent'] as int? ?? 0,
        humanLossReason: json['humanLossReason'] as String?,
        // Additive — old saves have never marked an AI action phase.
        aiTurnActed: json['aiTurnActed'] as bool? ?? false);
    // Stable unit ids (additive, 2026-07-14): units from saves written
    // before the field existed carry id 0 — assign each a fresh id once,
    // with the counter kept above every id already in play.
    for (final realm in state.realms) {
      for (final troop in realm.troops) {
        if (troop.id >= state.nextUnitId) state.nextUnitId = troop.id + 1;
      }
    }
    for (final realm in state.realms) {
      for (final troop in realm.troops) {
        if (troop.id == 0) troop.id = state.nextUnitId++;
      }
    }
    return state;
  }

  static List<ChronicleRecord> _recordList(Object? json) => (json as List? ??
          const [])
      .map((r) => ChronicleRecord.fromJson((r as Map).cast<String, dynamic>()))
      .toList();

  /// JSON shape version (see versioning.dart). Bumped only on
  /// incompatible reshapes; additions never bump it. Old documents are
  /// migrated in [GameState.fromJson]. Gameplay rules are NOT versioned —
  /// every game always plays the latest rules of its [ruleset] (a rule change
  /// ships as a new app version; see versioning.dart `appVersion`).
  final int schemaVersion;

  /// Stable id of this game across saves, copies and reloads — keys the
  /// player statistics so a game is never counted twice. New games derive
  /// it from the setup seed; older saves from their terrain
  /// ([legacyGameId]).
  final String gameId;

  /// Starts at 999; becomes 1000 at the first round (§1).
  int year;

  /// Player-chosen at setup, validated ≥ 1011 (§5).
  final int reformationYear;
  final int ottomanYear;

  /// Player-chosen at setup: the first year war declarations are allowed
  /// (§11.1, original 1010). Old saves default to 1010 (see
  /// [GameState.fromJson]).
  final int warStartYear;

  /// Gender-neutral succession, tied to the ruleset (was a per-game setup
  /// option until 1.0.0): the eldest child inherits regardless of gender
  /// (no male priority, §15.4) AND the Islamic succession crisis (§15.5) is
  /// disabled, so a female heir never costs a player their realm. Classic
  /// keeps the original male-priority behaviour. Still written to JSON so
  /// older builds reading a new save see the same value.
  bool get genderEqualSuccession => !isClassic;

  /// Per-game option (chosen at setup): whether the newborn-naming dialog
  /// is prefilled with a suggested name. Presentation only — the engine
  /// always assigns a provisional name and emits `suggestedName` in the
  /// `childName` decision; the client ignores it when this is false. Old
  /// saves default to true (see [GameState.fromJson]).
  final bool suggestChildNames;

  /// Per-game option (chosen at setup, local and online): how strongly the
  /// AI opponents play. Only changes the AI script's behaviour (see
  /// `ai/ai_tuning.dart`), never the rules. Old saves default to
  /// [AiDifficulty.mittel] — exactly the pre-difficulty behaviour.
  final AiDifficulty aiDifficulty;

  /// Which rules this game is played by (chosen at setup). Online games
  /// and old saves are always [Ruleset.modern].
  final Ruleset ruleset;

  bool get isClassic => ruleset == Ruleset.classic;

  /// Global market prices, rolled once per year (§9.1).
  double grainPrice;
  double cattlePrice;

  /// Person ids; null = vacant / Interregnum.
  int? kaiserId;
  int? sultanId;

  /// Accumulated tribute for the office holders (§7.2).
  int kaiserPot;
  int sultanPot;

  /// Person ids — capacity exactly 7, never grows (§2).
  final List<int> kurfuerstenIds;

  final List<ChronicleRecord> kaiserChronicle;
  final List<ChronicleRecord> sultanChronicle;

  /// Master list of every living person, by id.
  final Map<int, Person> persons;

  /// Next person id to assign; ids are never reused.
  int nextPersonId;

  /// Next troop-unit id to assign (see `Troop.id`); ids are never reused.
  int nextUnitId;

  final List<AssassinationOrder> assassinationOrders;

  /// Active player slot (1–[realmCount]).
  int currentPlayer;

  final WorldMap map;

  /// One realm per slot in play (original: 30, smaller map sizes fewer —
  /// chosen at setup, fixed for the game), list index = slot − 1; use
  /// [realm] for slot access.
  final List<Realm> realms;

  /// One dynasty per slot in play (same length as [realms]), list index =
  /// slot − 1; use [dynasty].
  final List<Dynasty> dynasties;

  /// Current RNG seed. Updated after every entry point that rolled dice;
  /// makes saves replayable (ARCHITECTURE.md "RNG & Determinism").
  int rngSeed;

  /// Ongoing Kaiser/Sultan election, while human bribery/votes are pending
  /// (§17.3); null when no election is running.
  ActiveElection? activeElection;

  /// Running vote of the Kurfürsten on deposing the Kaiser.
  DepositionVote? depositionVote;

  /// Year of the last such vote (0 = never) — the next one has to wait.
  int lastDepositionYear;

  /// The Kaiser the electors deposed: barred from the next election, cleared
  /// by the next coronation.
  int? deposedKaiserId;

  /// Who gets a yearly share of the tribute; null = nobody ever did under
  /// this Kaiser. Read it through `currentFavourites`.
  Favourites? favourites;

  /// Read it through `currentLandfrieden`.
  Landfrieden? landfrieden;

  /// First year in which a Kaiser, whoever it is, may proclaim the next one.
  int landfriedenAllowedFrom;

  /// The Kaiser broke his own Landfrieden: the electors need not wait for
  /// the pause between two votes. Cleared by the vote and by a coronation.
  bool depositionUnlocked;

  /// All tribute paid to the Kaiser since the last year change, and in the
  /// year before: what a percentage of it is worth. Public, like the pots.
  int tributeThisYear;
  int tributeLastYear;

  /// Ongoing war (§11); at most one at a time, as in the original (wars
  /// run synchronously inside the declaring player's turn).
  ActiveWar? activeWar;

  final List<PendingDecision> pendingDecisions;

  /// Append-only event log — feeds the event feed, recap and replay.
  /// Capped: the turn pipeline drops the oldest entries past
  /// `maxRetainedEvents` and counts them in [prunedEventCount], so the
  /// state (copied per action, serialized per auto-save) stays bounded.
  final List<GameEvent> events;

  /// How many old events have been pruned off the front of [events].
  /// `prunedEventCount + index` is an event's stable absolute position —
  /// recap baselines use it to survive pruning.
  int prunedEventCount;

  /// Per-slot absolute event position up to which that seat has seen its
  /// "since your last turn" recap (modern UX). Lives in the state so it
  /// survives app restarts (local) and travels with the match (online).
  final Map<int, int> recapBaselines;

  /// Per-slot absolute event position from which news is still owed
  /// although [recapBaselines] already moved past it: a war round report
  /// shows only the war, and the own turn's end skips what other players
  /// did during it. Events in `[held, baseline)` that no war report
  /// covered return in the next recap (`recapEventsFor`).
  final Map<int, int> recapHeld;

  /// Absolute event position where the running human turn began — set by
  /// the server, which moves the recap at the end of that turn
  /// (`markRecapAfterTurn`). 0 = unknown.
  int turnStartEvent;

  /// Why the most recent human-controlled seat lost control (keyword, e.g.
  /// `internalStrife`, `realmInherited`). Set at the moment of the loss by
  /// [noteHumanSeatLost]; read when the game ends in `humansDefeated` to
  /// render an accurate defeat sentence. Last write wins — the final human
  /// seat to fall is the one the message describes. Null until any human
  /// seat is lost.
  String? humanLossReason;

  /// True while [currentPlayer] is an AI whose action phase already ran but
  /// whose turn has not completed yet — the window a war against a human
  /// defender leaves open (and auto-saves can persist). `advanceUntilHuman`
  /// checks it so a resumed save never runs the same AI action phase twice
  /// (double spend, second assassination roll). Reset by `completeTurn`.
  bool aiTurnActed;

  /// Realm slots in play (slots are 1–[realmCount]; original world: 30).
  /// Fixed at setup — derived from the realms list, so old saves (always
  /// 30) need no migration.
  int get realmCount => realms.length;

  /// Realm for a 1-based slot index.
  Realm realm(int slot) => realms[slot - 1];

  /// Dynasty for a 1-based slot index.
  Dynasty dynasty(int slot) => dynasties[slot - 1];

  Person? person(int? id) => id == null ? null : persons[id];

  /// Records [reason] as the cause of a human seat's loss (for the eventual
  /// defeat screen). Call at the moment a control-losing event hits [slot],
  /// BEFORE flipping that seat to AI; a no-op when [slot] is not human, so
  /// AI-vs-AI losses never pollute the player's defeat reason. The last
  /// human seat to fall wins (last write).
  void noteHumanSeatLost(int slot, String reason) {
    if (dynasty(slot).status == DynastyStatus.human) {
      humanLossReason = reason;
    }
  }

  /// Rebuilds the map's troop-presence index (`map.troopMarker`, one cell
  /// per tile, 1 where any realm has a unit) from the current troop
  /// positions. Call after any move/merge/disband/death so a removed unit's
  /// marker doesn't linger.
  void rebuildTroopMarkers() {
    for (var i = 0; i < map.troopMarker.length; i++) {
      map.troopMarker[i] = 0;
    }
    for (final realm in realms) {
      for (final troop in realm.troops) {
        map.troopMarker[map.index(troop.x, troop.y)] = 1;
      }
    }
  }

  /// Deep copy — the working idiom for `(state, action, rng) → state`
  /// until a real persistent-structure need shows up. [gameId] replaces
  /// the id in the copy (the hidden-information filter uses it).
  GameState copy({String? gameId}) => GameState(
        schemaVersion: schemaVersion,
        gameId: gameId ?? this.gameId,
        year: year,
        reformationYear: reformationYear,
        ottomanYear: ottomanYear,
        warStartYear: warStartYear,
        suggestChildNames: suggestChildNames,
        aiDifficulty: aiDifficulty,
        ruleset: ruleset,
        grainPrice: grainPrice,
        cattlePrice: cattlePrice,
        kaiserId: kaiserId,
        sultanId: sultanId,
        kaiserPot: kaiserPot,
        sultanPot: sultanPot,
        kurfuerstenIds: List.of(kurfuerstenIds),
        kaiserChronicle: [for (final r in kaiserChronicle) r.copy()],
        sultanChronicle: [for (final r in sultanChronicle) r.copy()],
        persons: {for (final e in persons.entries) e.key: e.value.copy()},
        nextPersonId: nextPersonId,
        nextUnitId: nextUnitId,
        assassinationOrders: [for (final o in assassinationOrders) o.copy()],
        currentPlayer: currentPlayer,
        map: map.copy(),
        realms: [for (final r in realms) r.copy()],
        dynasties: [for (final d in dynasties) d.copy()],
        rngSeed: rngSeed,
        activeElection: activeElection?.copy(),
        depositionVote: depositionVote?.copy(),
        lastDepositionYear: lastDepositionYear,
        deposedKaiserId: deposedKaiserId,
        favourites: favourites?.copy(),
        landfrieden: landfrieden?.copy(),
        landfriedenAllowedFrom: landfriedenAllowedFrom,
        depositionUnlocked: depositionUnlocked,
        tributeThisYear: tributeThisYear,
        tributeLastYear: tributeLastYear,
        activeWar: activeWar?.copy(),
        pendingDecisions: [for (final d in pendingDecisions) d.copy()],
        events: List.of(events),
        prunedEventCount: prunedEventCount,
        recapBaselines: Map.of(recapBaselines),
        recapHeld: Map.of(recapHeld),
        turnStartEvent: turnStartEvent,
        humanLossReason: humanLossReason,
        aiTurnActed: aiTurnActed,
      );

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'gameId': gameId,
        'year': year,
        'reformationYear': reformationYear,
        'ottomanYear': ottomanYear,
        'warStartYear': warStartYear,
        'genderEqualSuccession': genderEqualSuccession,
        'suggestChildNames': suggestChildNames,
        'aiDifficulty': aiDifficulty.name,
        'ruleset': ruleset.name,
        'grainPrice': grainPrice,
        'cattlePrice': cattlePrice,
        'kaiserId': kaiserId,
        'sultanId': sultanId,
        'kaiserPot': kaiserPot,
        'sultanPot': sultanPot,
        'kurfuerstenIds': kurfuerstenIds,
        'kaiserChronicle': [for (final r in kaiserChronicle) r.toJson()],
        'sultanChronicle': [for (final r in sultanChronicle) r.toJson()],
        'persons': [for (final p in persons.values) p.toJson()],
        'nextPersonId': nextPersonId,
        'nextUnitId': nextUnitId,
        'assassinationOrders': [
          for (final o in assassinationOrders) o.toJson()
        ],
        'currentPlayer': currentPlayer,
        'map': map.toJson(),
        'realms': [for (final r in realms) r.toJson()],
        'dynasties': [for (final d in dynasties) d.toJson()],
        'rngSeed': rngSeed,
        'activeElection': activeElection?.toJson(),
        'depositionVote': depositionVote?.toJson(),
        'lastDepositionYear': lastDepositionYear,
        'deposedKaiserId': deposedKaiserId,
        'favourites': favourites?.toJson(),
        'landfrieden': landfrieden?.toJson(),
        'landfriedenAllowedFrom': landfriedenAllowedFrom,
        'depositionUnlocked': depositionUnlocked,
        'tributeThisYear': tributeThisYear,
        'tributeLastYear': tributeLastYear,
        'activeWar': activeWar?.toJson(),
        'pendingDecisions': [for (final d in pendingDecisions) d.toJson()],
        'events': [for (final e in events) e.toJson()],
        'prunedEventCount': prunedEventCount,
        'recapBaselines': {
          for (final e in recapBaselines.entries) '${e.key}': e.value,
        },
        'recapHeld': {
          for (final e in recapHeld.entries) '${e.key}': e.value,
        },
        'turnStartEvent': turnStartEvent,
        'aiTurnActed': aiTurnActed,
        'humanLossReason': humanLossReason,
      };
}

/// Id for a game saved before `gameId` existed: a hash of its terrain,
/// which never changes during a game.
String legacyGameId(WorldMap map) {
  var h = 0x811c9dc5;
  for (final t in map.terrain) {
    h = ((h ^ t) * 0x01000193) & 0xFFFFFFFF;
  }
  return 'm${map.width}x${map.height}-${h.toRadixString(36)}';
}
