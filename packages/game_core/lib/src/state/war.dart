/// Phases of an active war (§11.2): for a human-vs-human war a preparation
/// window first (both sides choose live control vs autopilot and review
/// stances — user-designed mechanic, 2026-07-06), then the war-round loop,
/// then possibly the claim-settlement screen of a limited victory.
enum WarPhase { preparation, rounds, settlement }

/// A unit's snapshotted pre-war position (§11.1) — used by the AI peace
/// test and the post-war troop return.
class UnitSnapshot {
  UnitSnapshot({
    required this.name,
    required this.x,
    required this.y,
    this.unitId = 0,
  });

  factory UnitSnapshot.fromJson(Map<String, dynamic> json) => UnitSnapshot(
        name: json['name'] as String,
        x: json['x'] as int,
        y: json['y'] as int,
        // Additive — snapshots from older saves pair by name instead.
        unitId: json['unitId'] as int? ?? 0,
      );

  final String name;
  final int x;
  final int y;

  /// The snapshotted unit's stable id (`Troop.id`); 0 for snapshots from
  /// saves that predate unit ids — those pair by name (`matchedSnapshots`).
  final int unitId;

  Map<String, dynamic> toJson() =>
      {'name': name, 'x': x, 'y': y, 'unitId': unitId};
}

/// One step of a war unit, logged so the opponent's client can replay the
/// move: the state alone only holds where units ended up.
class WarStep {
  const WarStep({
    required this.seq,
    required this.round,
    required this.slot,
    required this.unitId,
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
    required this.battle,
    required this.arrived,
  });

  /// A list, not a map: a war round logs hundreds of steps.
  factory WarStep.fromJson(List<dynamic> json) => WarStep(
        seq: json[0] as int,
        round: json[1] as int,
        slot: json[2] as int,
        unitId: json[3] as int,
        fromX: json[4] as int,
        fromY: json[5] as int,
        toX: json[6] as int,
        toY: json[7] as int,
        battle: json[8] == 1,
        arrived: json[9] == 1,
      );

  /// Ascending within one war, starting at 1.
  final int seq;
  final int round;
  final int slot;
  final int unitId;
  final int fromX;
  final int fromY;
  final int toX;
  final int toY;

  /// Whether the step met an enemy unit.
  final bool battle;

  /// False when a defender held the tile or the unit died.
  final bool arrived;

  List<int> toJson() => [
        seq,
        round,
        slot,
        unitId,
        fromX,
        fromY,
        toX,
        toY,
        battle ? 1 : 0,
        arrived ? 1 : 0,
      ];
}

/// State of an ongoing war (§11). Lives in the game state so both sides
/// (hot-seat or online) act on it through actions across war rounds.
class ActiveWar {
  ActiveWar({
    required this.attackerSlot,
    required this.defenderSlot,
    this.round = 0,
    this.phase = WarPhase.rounds,
    this.attackerWantsPeace = false,
    this.defenderWantsPeace = false,
    Map<int, List<UnitSnapshot>>? snapshots,
    Map<int, List<int>>? movesLeft,
    this.winnerSlot,
    this.remainingClaim = 0,
    this.heldCapitalSlot,
    this.actingSlot,
    this.roundHandedOver = false,
    this.attackerMenLost = 0,
    this.defenderMenLost = 0,
    this.battles = 0,
    this.attackerBattlesWon = 0,
    this.defenderBattlesWon = 0,
    this.attackerLoot = 0,
    this.defenderLoot = 0,
    this.attackerTilesTaken = 0,
    this.defenderTilesTaken = 0,
    Set<int>? autoSlots,
    Map<int, List<int>>? planSlots,
    this.scheduledStartMs,
    Set<int>? actedSlots,
    Set<int>? planAnsweredSlots,
    List<WarStep>? steps,
    this.stepSeq = 0,
    Map<int, bool>? trooplessPeace,
    Set<int>? noShowSlots,
    Set<int>? peaceWishedLastRound,
  })  : snapshots = snapshots ?? {},
        trooplessPeace = trooplessPeace ?? {},
        noShowSlots = noShowSlots ?? {},
        peaceWishedLastRound = peaceWishedLastRound ?? {},
        movesLeft = movesLeft ?? {},
        autoSlots = autoSlots ?? {},
        planSlots = planSlots ?? {},
        actedSlots = actedSlots ?? {},
        steps = steps ?? [],
        planAnsweredSlots = planAnsweredSlots ??
            // Legacy derivation (pre-2026-08-09 saves): a side that had
            // delegated or proposed times had obviously answered. A live
            // side that proposed nothing is indistinguishable there — it
            // reads as "not answered yet", which only costs the opponent's
            // panel one line of certainty for the rest of that window.
            {...(autoSlots ?? const <int>{}), ...(planSlots ?? const {}).keys};

  factory ActiveWar.fromJson(Map<String, dynamic> json) => ActiveWar(
        attackerSlot: json['attackerSlot'] as int,
        defenderSlot: json['defenderSlot'] as int,
        round: json['round'] as int? ?? 0,
        phase: WarPhase.values.byName(json['phase'] as String? ?? 'rounds'),
        attackerWantsPeace: json['attackerWantsPeace'] as bool? ?? false,
        defenderWantsPeace: json['defenderWantsPeace'] as bool? ?? false,
        // The pre-2026-07-10 per-SIDE plunder flags
        // (attacker/defenderPlunderedThisRound) are ignored: plunder is
        // per ARMY now (Troop.plunderedThisRound).
        snapshots: {
          for (final e in ((json['snapshots'] as Map?) ?? {}).entries)
            int.parse(e.key as String): [
              for (final s in e.value as List)
                UnitSnapshot.fromJson((s as Map).cast<String, dynamic>()),
            ],
        },
        movesLeft: {
          // toList(): `cast` alone aliases the source lists (toJson emits
          // the live lists) — a clone's war round would drain the
          // original's move budgets.
          for (final e in ((json['movesLeft'] as Map?) ?? {}).entries)
            int.parse(e.key as String): (e.value as List).cast<int>().toList(),
        },
        winnerSlot: json['winnerSlot'] as int?,
        remainingClaim: json['remainingClaim'] as int? ?? 0,
        // Additive field — older saves have no armed capture.
        heldCapitalSlot: json['heldCapitalSlot'] as int?,
        // Additive field — pre-HvH saves derive the acting side from the
        // dynasty statuses (warActingSlot falls back to the first human).
        actingSlot: json['actingSlot'] as int?,
        // Additive field — pre-2026-07-20 saves default to "not yet handed
        // over" (the handover then re-derives from the first finisher).
        roundHandedOver: json['roundHandedOver'] as bool? ?? false,
        // Additive fields — older saves start their war tally at zero.
        attackerMenLost: json['attackerMenLost'] as int? ?? 0,
        defenderMenLost: json['defenderMenLost'] as int? ?? 0,
        battles: json['battles'] as int? ?? 0,
        // Additive fields (2026-07-19) — won battles feed the war score.
        attackerBattlesWon: json['attackerBattlesWon'] as int? ?? 0,
        defenderBattlesWon: json['defenderBattlesWon'] as int? ?? 0,
        attackerLoot: json['attackerLoot'] as int? ?? 0,
        defenderLoot: json['defenderLoot'] as int? ?? 0,
        attackerTilesTaken: json['attackerTilesTaken'] as int? ?? 0,
        defenderTilesTaken: json['defenderTilesTaken'] as int? ?? 0,
        // Additive field — older saves have no delegated war sides.
        autoSlots: (json['autoSlots'] as List?)?.cast<int>().toSet(),
        // Additive fields — pre-scheduling saves have no start proposals.
        planSlots: {
          for (final e in ((json['planSlots'] as Map?) ?? {}).entries)
            int.parse(e.key as String): (e.value as List).cast<int>().toList(),
        },
        scheduledStartMs: json['scheduledStartMs'] as int?,
        actedSlots: (json['actedSlots'] as List?)?.cast<int>().toSet(),
        // Additive field (2026-08-09) — older saves derive it from the
        // delegation/proposal maps (see the constructor).
        planAnsweredSlots:
            (json['planAnsweredSlots'] as List?)?.cast<int>().toSet(),
        // Additive field (2026-12-04) — older saves have asked nobody yet.
        trooplessPeace: {
          for (final e in ((json['trooplessPeace'] as Map?) ?? {}).entries)
            int.parse(e.key as String): e.value as bool,
        },
        // Additive fields (2026-12-04) — older saves know no reason for a
        // delegation and no wish from the previous round.
        noShowSlots: (json['noShowSlots'] as List?)?.cast<int>().toSet(),
        peaceWishedLastRound:
            (json['peaceWishedLastRound'] as List?)?.cast<int>().toSet(),
        // Additive fields (2026-12-03) — older saves have no step log.
        steps: [
          for (final s in json['steps'] as List? ?? const [])
            WarStep.fromJson(s as List),
        ],
        stepSeq: json['stepSeq'] as int? ?? 0,
      );

  final int attackerSlot;
  final int defenderSlot;

  /// War-round counter; winter forces the end above 20 (§11.2).
  int round;

  WarPhase phase;

  bool attackerWantsPeace;
  bool defenderWantsPeace;

  /// Pre-war unit positions per slot, parallel to the troop list at
  /// declaration (units are pruned to non-empty first).
  final Map<int, List<UnitSnapshot>> snapshots;

  /// Remaining moves this war round, per slot, parallel to the troop list.
  final Map<int, List<int>> movesLeft;

  /// Set in the settlement phase (§11.2 claim settlement).
  int? winnerSlot;
  int remainingClaim;

  /// The side that occupied the enemy capital at the previous
  /// round end ("armed" capture). Holding it at the NEXT round end too —
  /// through the opponent's full response round — resolves the capture;
  /// null when nobody holds it.
  int? heldCapitalSlot;

  /// The side whose interactive war input is awaited right now. In
  /// a human-vs-human war the attacker opens every round and their round end HANDS OVER to the other side instead of advancing
  /// the round (see `endWarRoundFor`). Null when no human fights — AI
  /// sides never await input. Read through `warActingSlot`, which also
  /// covers pre-HvH saves.
  int? actingSlot;

  /// Whether the opening side of the CURRENT war round has already handed
  /// over to the other human side (`handWarRoundOver`). Reset to false at
  /// every round start; set true on the one handover a round allows, so the
  /// SECOND side finishing ends the round. Keying the handover off this
  /// flag — rather than recomputing the opener from the round-parity
  /// [warRoundOrder] — keeps it consistent with the persisted `actingSlot`
  /// even for saves migrated across the initiative-alternation change.
  bool roundHandedOver;

  /// Cumulative war tally for the end-of-war overview: men lost per side,
  /// battle count, plunder loot and conquered tiles per side. Incremented
  /// in `resolveCombat`/`plunderTile`/`conquerTile`; copied into the
  /// war-ending event's `summary` payload before the war state is cleared.
  int attackerMenLost;
  int defenderMenLost;
  int battles;

  /// Battles WON per side (2026-07-19): each `resolveCombat` credits its
  /// winner. Feeds the war score (`warScoreBattleBonus` per win) and the
  /// end-of-war overview.
  int attackerBattlesWon;
  int defenderBattlesWon;

  int attackerLoot;
  int defenderLoot;
  int attackerTilesTaken;
  int defenderTilesTaken;

  int battlesWonBy(int slot) =>
      slot == attackerSlot ? attackerBattlesWon : defenderBattlesWon;

  /// Human war sides who handed THIS war to the computer (`warDefense`
  /// decision): their rounds are played by the stance autopilot like an
  /// AI side's, and their input is never awaited. Cleared with the war.
  final Set<int> autoSlots;

  /// Proposed duel start times per LIVE side (`warPlan` answer, online
  /// scheduling): epoch milliseconds UTC on full hours. The first offered
  /// slot is "sofort" — the top of the side's CURRENT hour — so two sides
  /// only match on it when both answer within the same clock hour (a late
  /// answer can no longer start the duel at an arbitrary future instant).
  /// Used only during the preparation phase of a both-live war. A side may
  /// REPLACE its proposal for as long as the preparation runs
  /// (`WarPrepPlan`, 2026-08-09) — the map always holds the latest offer.
  final Map<int, List<int>> planSlots;

  /// War sides that have submitted their preparation plan (live/autopilot
  /// choice, plus proposed times) at least once — `[DESIGNED 2026-08-09,
  /// user request]`. Both combatants see it (the war state is visible to
  /// both), so the scheduling UI can say whether the opponent has chosen
  /// yet instead of leaving the waiting side guessing. Independent of the
  /// pending `warPlan` decision, which is hidden information filtered out
  /// of the opponent's view.
  final Set<int> planAnsweredSlots;

  /// The agreed duel start (earliest common `planSlots` entry) once every
  /// side has answered: epoch milliseconds UTC. A "sofort" agreement is
  /// simply the current-hour instant (already in the past by the time both
  /// answered → the server deadline fires it at once). Null = no overlap
  /// (or no proposals) — the online fallback deadline (the full turn timer)
  /// governs the start, exactly as before scheduling.
  int? scheduledStartMs;

  /// War sides that have given at least one interactive input during the
  /// ROUNDS phase (set by the server). A side whose round clock expires
  /// while it never acted at all is handed to the stance autopilot for
  /// the rest of the war (online no-show rule) instead of idling through
  /// every round one short clock at a time.
  final Set<int> actedSlots;

  /// Steps of the current and the previous round, in order. Display data
  /// for the two combatants only — no rule reads it.
  final List<WarStep> steps;

  /// Highest [WarStep.seq] handed out in this war.
  int stepSeq;

  /// Human sides that ended a round with no troops left, and whether they
  /// wished peace then. Their later troopless rounds are skipped, and the
  /// skip repeats that wish each round, since the side has no other way to
  /// act. A side not in the map has not been asked yet.
  final Map<int, bool> trooplessPeace;

  /// Sides in [autoSlots] because they missed the war's start (preparation
  /// deadline or a first round without any input), not because they handed
  /// the war over themselves. Display data only: the autopilot banner names
  /// the reason.
  final Set<int> noShowSlots;

  /// Sides that wished peace in the round that ended last. The wish resets
  /// with the round, so the side that opens the next round would never see
  /// the opponent's offer otherwise. Display data only.
  final Set<int> peaceWishedLastRound;

  void logStep({
    required int slot,
    required int unitId,
    required int fromX,
    required int fromY,
    required int toX,
    required int toY,
    required bool battle,
    required bool arrived,
  }) {
    steps.add(WarStep(
      seq: ++stepSeq,
      round: round,
      slot: slot,
      unitId: unitId,
      fromX: fromX,
      fromY: fromY,
      toX: toX,
      toY: toY,
      battle: battle,
      arrived: arrived,
    ));
  }

  /// The tally as a war-ending event payload fragment.
  Map<String, dynamic> summary() => {
        'attackerSlot': attackerSlot,
        'defenderSlot': defenderSlot,
        'rounds': round + 1,
        'battles': battles,
        'attackerBattlesWon': attackerBattlesWon,
        'defenderBattlesWon': defenderBattlesWon,
        'attackerMenLost': attackerMenLost,
        'defenderMenLost': defenderMenLost,
        'attackerLoot': attackerLoot,
        'defenderLoot': defenderLoot,
        'attackerTilesTaken': attackerTilesTaken,
        'defenderTilesTaken': defenderTilesTaken,
      };

  bool isParticipant(int slot) => slot == attackerSlot || slot == defenderSlot;

  int opponentOf(int slot) =>
      slot == attackerSlot ? defenderSlot : attackerSlot;

  bool wantsPeace(int slot) =>
      slot == attackerSlot ? attackerWantsPeace : defenderWantsPeace;

  void setWantsPeace(int slot, bool value) {
    if (slot == attackerSlot) {
      attackerWantsPeace = value;
    } else {
      defenderWantsPeace = value;
    }
  }

  ActiveWar copy() => ActiveWar(
        attackerSlot: attackerSlot,
        defenderSlot: defenderSlot,
        round: round,
        phase: phase,
        attackerWantsPeace: attackerWantsPeace,
        defenderWantsPeace: defenderWantsPeace,
        snapshots: {
          for (final e in snapshots.entries) e.key: List.of(e.value),
        },
        movesLeft: {
          for (final e in movesLeft.entries) e.key: List.of(e.value),
        },
        winnerSlot: winnerSlot,
        remainingClaim: remainingClaim,
        heldCapitalSlot: heldCapitalSlot,
        actingSlot: actingSlot,
        roundHandedOver: roundHandedOver,
        attackerMenLost: attackerMenLost,
        defenderMenLost: defenderMenLost,
        battles: battles,
        attackerBattlesWon: attackerBattlesWon,
        defenderBattlesWon: defenderBattlesWon,
        attackerLoot: attackerLoot,
        defenderLoot: defenderLoot,
        attackerTilesTaken: attackerTilesTaken,
        defenderTilesTaken: defenderTilesTaken,
        autoSlots: Set.of(autoSlots),
        planSlots: {
          for (final e in planSlots.entries) e.key: List.of(e.value),
        },
        scheduledStartMs: scheduledStartMs,
        actedSlots: Set.of(actedSlots),
        planAnsweredSlots: Set.of(planAnsweredSlots),
        steps: List.of(steps),
        stepSeq: stepSeq,
        trooplessPeace: Map.of(trooplessPeace),
        noShowSlots: Set.of(noShowSlots),
        peaceWishedLastRound: Set.of(peaceWishedLastRound),
      );

  Map<String, dynamic> toJson() => {
        'attackerSlot': attackerSlot,
        'defenderSlot': defenderSlot,
        'round': round,
        'phase': phase.name,
        'attackerWantsPeace': attackerWantsPeace,
        'defenderWantsPeace': defenderWantsPeace,
        'snapshots': {
          for (final e in snapshots.entries)
            '${e.key}': [for (final s in e.value) s.toJson()],
        },
        'movesLeft': {
          for (final e in movesLeft.entries) '${e.key}': e.value,
        },
        'winnerSlot': winnerSlot,
        'remainingClaim': remainingClaim,
        'heldCapitalSlot': heldCapitalSlot,
        'actingSlot': actingSlot,
        'roundHandedOver': roundHandedOver,
        'attackerMenLost': attackerMenLost,
        'defenderMenLost': defenderMenLost,
        'battles': battles,
        'attackerBattlesWon': attackerBattlesWon,
        'defenderBattlesWon': defenderBattlesWon,
        'attackerLoot': attackerLoot,
        'defenderLoot': defenderLoot,
        'attackerTilesTaken': attackerTilesTaken,
        'defenderTilesTaken': defenderTilesTaken,
        'autoSlots': autoSlots.toList(),
        'planSlots': {
          for (final e in planSlots.entries) '${e.key}': e.value,
        },
        'scheduledStartMs': scheduledStartMs,
        'actedSlots': actedSlots.toList(),
        'planAnsweredSlots': planAnsweredSlots.toList(),
        'steps': [for (final s in steps) s.toJson()],
        'stepSeq': stepSeq,
        'trooplessPeace': {
          for (final e in trooplessPeace.entries) '${e.key}': e.value,
        },
        'noShowSlots': noShowSlots.toList(),
        'peaceWishedLastRound': peaceWishedLastRound.toList(),
      };
}
