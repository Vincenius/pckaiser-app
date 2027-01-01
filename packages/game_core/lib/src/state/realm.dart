import 'constants.dart';
import 'intel_report.dart';
import 'pending_ship_return.dart';
import 'ship.dart';
import 'town.dart';
import 'troop.dart';

/// A player slot / realm (ORIGINAL_GAME.md §2). 30 fixed slots, indices
/// 1–30, never compacted; 0 = "Niemand".
class Realm {
  Realm({
    required this.slot,
    this.titleClass = 0,
    this.capitalX = 0,
    this.capitalY = 0,
    this.cursorX = 0,
    this.cursorY = 0,
    this.colorArgb,
    int? homeX,
    int? homeY,
    this.population = 0,
    this.troopCapacity = 0,
    List<int>? tileCount,
    this.grainHarvest = 0,
    this.livestockHarvest = 0,
    this.treasury = 0,
    this.debtTurns = 0,
    this.guardLevel = 0,
    this.popularity = 50,
    this.hungerYears = 0,
    this.taxRate = taxRateDefault,
    this.movementPoints = 0,
    this.bonusMovementPoints = 0,
    this.lastTax = 0,
    this.lastTribute = 0,
    this.soldGrainThisTurn = false,
    this.soldCattleThisTurn = false,
    this.investedThisTurn = false,
    this.recruitedThisTurn = 0,
    this.tilesGivenThisTurn = 0,
    this.tileGiveBase,
    List<int>? proposedThisTurnIds,
    List<int>? assassinatedThisTurnSlots,
    this.warThisYear = false,
    this.recentWars = 0,
    this.lastWarYear = 0,
    this.lastDefendedYear = 0,
    this.lastAttackYear = 0,
    this.peaceYears = 0,
    this.earlyUpkeepYear = 0,
    Map<int, int>? truceUntilYear,
    this.rulerId,
    List<Troop>? troops,
    List<Town>? towns,
    List<Ship>? ships,
    List<PendingShipReturn>? pendingShipReturns,
    List<IntelReport>? intelReports,
  })  : homeX = homeX ?? capitalX,
        homeY = homeY ?? capitalY,
        tileCount = tileCount ?? List.filled(9, 0),
        truceUntilYear = truceUntilYear ?? {},
        proposedThisTurnIds = proposedThisTurnIds ?? [],
        assassinatedThisTurnSlots = assassinatedThisTurnSlots ?? [],
        troops = troops ?? [],
        towns = towns ?? [],
        ships = ships ?? [],
        pendingShipReturns = pendingShipReturns ?? [],
        intelReports = intelReports ?? [];

  factory Realm.fromJson(Map<String, dynamic> json) => Realm(
        slot: json['slot'] as int,
        titleClass: json['titleClass'] as int? ?? 0,
        capitalX: json['capitalX'] as int? ?? 0,
        capitalY: json['capitalY'] as int? ?? 0,
        cursorX: json['cursorX'] as int? ?? 0,
        cursorY: json['cursorY'] as int? ?? 0,
        // Additive field — older saves keep the slot-derived default color.
        colorArgb: json['colorArgb'] as int?,
        // Additive field — an older save takes the current royal seat once;
        // the next save then keeps it fixed.
        homeX: json['homeX'] as int?,
        homeY: json['homeY'] as int?,
        population: json['population'] as int? ?? 0,
        troopCapacity: json['troopCapacity'] as int? ?? 0,
        // 'armySize' in the document is ignored: the army is DERIVED from
        // the troop list (see the getter), so a stored value can never
        // contradict the units again.
        // `.toList()` detaches from the decoded JSON: tileCount is index-
        // mutated in place (`tileCount[building]++`), so a bare cast view
        // would write back into the source document. (copy() already copies.)
        tileCount: (json['tileCount'] as List?)?.cast<int>().toList(),
        grainHarvest: json['grainHarvest'] as int? ?? 0,
        livestockHarvest: json['livestockHarvest'] as int? ?? 0,
        treasury: json['treasury'] as int? ?? 0,
        // Additive field — older saves start the debt clock at zero.
        debtTurns: json['debtTurns'] as int? ?? 0,
        guardLevel: json['guardLevel'] as int? ?? 0,
        popularity: json['popularity'] as int? ?? 50,
        // Additive field (2026-12-03): older saves were never hungry.
        hungerYears: json['hungerYears'] as int? ?? 0,
        // Additive field — older saves keep the original tax rate (100%).
        taxRate: json['taxRate'] as int? ?? taxRateDefault,
        movementPoints: json['movementPoints'] as int? ?? 0,
        // Additive field (2026-12-03) — older saves have no bonus waiting.
        bonusMovementPoints: json['bonusMovementPoints'] as int? ?? 0,
        lastTax: json['lastTax'] as int? ?? 0,
        lastTribute: json['lastTribute'] as int? ?? 0,
        soldGrainThisTurn: json['soldGrainThisTurn'] as bool? ?? false,
        soldCattleThisTurn: json['soldCattleThisTurn'] as bool? ?? false,
        investedThisTurn: json['investedThisTurn'] as bool? ?? false,
        // Additive field — older mid-turn saves start with a fresh levy.
        recruitedThisTurn: json['recruitedThisTurn'] as int? ?? 0,
        // Additive (2026-12-05): "Felder übertragen" per-turn limit.
        tilesGivenThisTurn: json['tilesGivenThisTurn'] as int? ?? 0,
        tileGiveBase: json['tileGiveBase'] as int?,
        // Replaces the pre-2026-07-10 realm-wide bool
        // `proposedMarriageThisTurn` (the limit is per PERSON now); the
        // legacy key is simply ignored — worst case an old mid-turn save
        // allows one extra proposal once.
        proposedThisTurnIds:
            (json['proposedThisTurnIds'] as List?)?.cast<int>().toList(),
        // Additive field — an old mid-turn save allows one extra
        // assassination against an already-targeted realm once.
        assassinatedThisTurnSlots: (json['assassinatedThisTurnSlots'] as List?)
            ?.cast<int>()
            .toList(),
        warThisYear: json['warThisYear'] as bool? ?? false,
        // Additive field — older saves carry no war-weariness yet.
        recentWars: json['recentWars'] as int? ?? 0,
        // Additive fields — older saves know no war recovery and no truce
        // (year 0 is before any game year, so nothing is blocked on load).
        lastWarYear: json['lastWarYear'] as int? ?? 0,
        lastDefendedYear: json['lastDefendedYear'] as int? ?? 0,
        lastAttackYear: json['lastAttackYear'] as int? ?? 0,
        peaceYears: json['peaceYears'] as int? ?? 0,
        earlyUpkeepYear: json['earlyUpkeepYear'] as int? ?? 0,
        truceUntilYear: {
          for (final e in ((json['truceUntilYear'] as Map?) ?? {}).entries)
            int.parse(e.key as String): e.value as int,
        },
        rulerId: json['rulerId'] as int?,
        troops: (json['troops'] as List?)
            ?.map((t) => Troop.fromJson((t as Map).cast<String, dynamic>()))
            .toList(),
        towns: (json['towns'] as List?)
            ?.map((t) => Town.fromJson((t as Map).cast<String, dynamic>()))
            .toList(),
        // Additive field — older saves have no ships.
        ships: (json['ships'] as List?)
            ?.map((s) => Ship.fromJson((s as Map).cast<String, dynamic>()))
            .toList(),
        // Additive field — older saves have no in-flight trade voyages.
        pendingShipReturns: (json['pendingShipReturns'] as List?)
            ?.map((r) =>
                PendingShipReturn.fromJson((r as Map).cast<String, dynamic>()))
            .toList(),
        intelReports: (json['intelReports'] as List?)
            ?.map(
                (r) => IntelReport.fromJson((r as Map).cast<String, dynamic>()))
            .toList(),
      );

  /// Slot index 1–30.
  final int slot;

  /// 1–12 male, 13–24 female title ladder (§16).
  int titleClass;

  int capitalX;
  int capitalY;
  int cursorX;
  int cursorY;

  /// Player-chosen map color (ARGB), picked at game setup; null = the
  /// client derives a default color from the slot index. Pure display
  /// data — no rule ever reads it.
  int? colorArgb;

  /// Where the realm started (its first royal seat). Pure display data:
  /// the client spreads map colors so that realms starting close to each
  /// other differ most. Unlike the capital it never moves, so colors stay
  /// put for the whole game.
  int homeX;
  int homeY;

  /// Σ of this realm's towns' populations (kept in sync).
  int population;

  /// Σ of this realm's towns' capacities.
  int troopCapacity;

  /// The standing regular army: Σ men of the garrison-counted units.
  /// DERIVED from the troop list — it can never drift from the units, so
  /// no mutation site has to hand-sync it and no sweep has to repair it.
  /// (The per-town `garrison` fields track where those men are QUARTERED
  /// and sum to [quarteredMen]; `quarterRecruits`/`releaseGarrison` and
  /// friends keep them aligned.) Söldner are not garrison-counted; their
  /// wages run via their own head count (see runEconomy).
  int get armySize {
    var sum = 0;
    for (final troop in troops) {
      if (troop.garrisonCounted) sum += troop.men;
    }
    return sum;
  }

  /// The part of [armySize] that needs town quarters: everyone but the men
  /// received as a gift ([Troop.ownQuarters]).
  int get quarteredMen => troops.fold(0, (sum, t) => sum + t.quarteredMen);

  /// Owned-tile counters per building type, indexed 1–8; index 0 counts
  /// owned tiles without a building (claimed but empty).
  final List<int> tileCount;

  /// This turn's sellable yields (§8.1).
  int grainHarvest;
  int livestockHarvest;

  /// Can go negative — debt (§19).
  int treasury;

  /// Consecutive end-of-turns the treasury has stayed below the §19.2
  /// bankruptcy limit. The creditor only forecloses once it reaches
  /// [bankruptcyGraceTurns] — until then the realm has time to recover.
  /// Reset to 0 the moment the debt climbs back above the limit.
  int debtTurns;

  /// "Verstärken" stat, capped at 50 (§13).
  int guardLevel;

  /// Popularity a.k.a. "weight" — ONE field, init 50, clamped 0–100,
  /// displayed up to 150 (§8.4).
  int popularity;

  /// §7.1 tax rate in percent of the base yield — [taxRateDefault] (100) is
  /// the original formula. Higher collects more but costs popularity each
  /// turn; lower collects less and buys goodwill. Clamped to
  /// [taxRateMin]..[taxRateMax]; hidden for foreign realms
  /// (`visibleStateFor` zeroes it, like guard level).
  int taxRate;

  /// Re-rolled per turn by title class (§6.3).
  int movementPoints;

  /// One-off Züge (§6.2 merge bonus) waiting to be added to the next roll:
  /// the absorbing realm never acts before its roll, so adding them to
  /// [movementPoints] directly lost them every time.
  int bonusMovementPoints;

  /// Hungry years in a row (modern ruleset, rules/population.dart).
  int hungerYears;

  int lastTax;
  int lastTribute;

  // Per-turn action flags (§2). One sell per good per turn (§9.1).
  bool soldGrainThisTurn;
  bool soldCattleThisTurn;
  bool investedThisTurn;
  bool warThisYear;

  /// Regulars levied this turn, counted against the per-turn levy limit
  /// (see `levyLimit` in rules/troops.dart). Reset with the other
  /// per-turn flags; Söldner are exempt.
  int recruitedThisTurn;

  /// Tiles handed away by "Felder übertragen" this turn, counted against
  /// [tileGiveAllowance] (rules/realm_merge.dart). Reset with the other
  /// per-turn flags.
  int tilesGivenThisTurn;

  /// The realm's tile count when this turn began — the base of the
  /// per-turn transfer limit, so the limit does not shrink with every tile
  /// given away. Null in saves from before the limit (then the current
  /// count plus [tilesGivenThisTurn] stands in).
  int? tileGiveBase;

  /// Dynasty members who already made a royal marriage proposal this turn
  /// (modern UX rule: one proposal per PERSON per turn — the original had
  /// no cap at all, §14.1). Cleared with the other per-turn flags.
  final List<int> proposedThisTurnIds;

  /// Realms this realm already sent assassins at THIS turn (§13.3
  /// `[DESIGNED]`): one attempt per target realm per round, so splitting a
  /// squad into several orders can no longer beat the
  /// [maxAgentsPerMission] cap. Cleared with the other per-turn flags.
  final List<int> assassinatedThisTurnSlots;

  /// War weariness: wars this realm STARTED without a peace year in
  /// between. Escalates the declaration's popularity penalty
  /// (−5 × (recentWars + 1), see applyDeclareWar) and decays by one per
  /// war-free year (turn pipeline year start).
  int recentWars;

  /// `[DESIGNED 2026-08-08, user feedback]` The year this realm last ENTERED
  /// a war — as aggressor or as defender. Weariness bookkeeping only: the
  /// §-decay in `_startRound` counts a year as war-free solely when the
  /// realm saw NO war at all, defending included. 0 = never at war.
  int lastWarYear;

  /// `[FIX 2026-08-08 review]` The year this realm was last ATTACKED (the
  /// defender side of `startWar`). Drives the AI's recovery grace
  /// (`_pickWarTarget`): a realm just beaten down by an aggressor is the
  /// weakest neighbour for everyone else too, so without a breather the
  /// same victim was farmed year after year. Deliberately NOT stamped on
  /// the aggressor ([lastWarYear] is) — a realm that CHOSE its wars earns
  /// no shield from them, or declaring a cheap war every other year would
  /// have bought permanent immunity from AI attack. A boxed-in
  /// ("desperate") AI still ignores it. 0 = never attacked.
  int lastDefendedYear;

  /// Year this realm last declared a war itself (0 = never).
  int lastAttackYear;

  /// `[DESIGNED 2026-08-08, user feedback]` Truce per opponent slot: the
  /// LAST year (inclusive) in which this realm may not declare war on that
  /// slot. Written for the attacker when a war ends ([truceYears]) and
  /// enforced in `declareWarBlocker` for humans and AI alike, so nobody can
  /// attack the same victim year after year.
  /// Entries simply expire by year — a stale one from a vacated (and later
  /// re-founded) slot can block nothing for long.
  final Map<int, int> truceUntilYear;

  /// Consecutive war-free years since the last one that forgave a step of
  /// [recentWars] — the counter behind [wearinessDecayYears]. Reset to 0 by
  /// any year the realm saw a war (defending included) and by each step it
  /// pays for. Bookkeeping only; no rule reads it directly.
  int peaceYears;

  /// The year whose turn upkeep already ran before this realm's own turn,
  /// because an earlier human in the turn order declared war on it (see
  /// `startWar`). 0 = never.
  int earlyUpkeepYear;

  /// Ruler person id; null = slot vacant. The same person can rule several
  /// slots (ruler aliasing, §19).
  int? rulerId;

  final List<Troop> troops;
  final List<Town> towns;

  /// Colony ships at sea. Hidden information like [troops].
  final List<Ship> ships;

  /// Trade-ship voyages still at sea (§9.2). Sent during a turn, each
  /// resolves at the start of this realm's next turn — hidden information
  /// like [ships].
  final List<PendingShipReturn> pendingShipReturns;

  /// Espionage results owned by this realm — private, hidden-information
  /// state (ARCHITECTURE.md).
  final List<IntelReport> intelReports;

  bool get isVacant => rulerId == null;

  /// The town on tile ([x],[y]), or null. A Dorf/Markt/Stadt tile owned by
  /// this realm always has a matching town object — callers that looked
  /// the tile's building up first may `assert` on null to surface a
  /// map/town desync in debug and tests instead of silently skipping.
  Town? townAt(int x, int y) {
    for (final town in towns) {
      if (town.x == x && town.y == y) return town;
    }
    return null;
  }

  Realm copy() => Realm(
        slot: slot,
        titleClass: titleClass,
        capitalX: capitalX,
        capitalY: capitalY,
        cursorX: cursorX,
        cursorY: cursorY,
        colorArgb: colorArgb,
        homeX: homeX,
        homeY: homeY,
        population: population,
        troopCapacity: troopCapacity,
        tileCount: List.of(tileCount),
        grainHarvest: grainHarvest,
        livestockHarvest: livestockHarvest,
        treasury: treasury,
        debtTurns: debtTurns,
        guardLevel: guardLevel,
        popularity: popularity,
        hungerYears: hungerYears,
        taxRate: taxRate,
        movementPoints: movementPoints,
        bonusMovementPoints: bonusMovementPoints,
        lastTax: lastTax,
        lastTribute: lastTribute,
        soldGrainThisTurn: soldGrainThisTurn,
        soldCattleThisTurn: soldCattleThisTurn,
        investedThisTurn: investedThisTurn,
        recruitedThisTurn: recruitedThisTurn,
        tilesGivenThisTurn: tilesGivenThisTurn,
        tileGiveBase: tileGiveBase,
        proposedThisTurnIds: List.of(proposedThisTurnIds),
        assassinatedThisTurnSlots: List.of(assassinatedThisTurnSlots),
        warThisYear: warThisYear,
        recentWars: recentWars,
        lastWarYear: lastWarYear,
        lastDefendedYear: lastDefendedYear,
        lastAttackYear: lastAttackYear,
        peaceYears: peaceYears,
        earlyUpkeepYear: earlyUpkeepYear,
        truceUntilYear: Map.of(truceUntilYear),
        rulerId: rulerId,
        troops: [for (final t in troops) t.copy()],
        towns: [for (final t in towns) t.copy()],
        ships: [for (final s in ships) s.copy()],
        pendingShipReturns: [for (final r in pendingShipReturns) r.copy()],
        intelReports: [for (final r in intelReports) r.copy()],
      );

  Map<String, dynamic> toJson() => {
        'slot': slot,
        'titleClass': titleClass,
        'capitalX': capitalX,
        'capitalY': capitalY,
        'cursorX': cursorX,
        'cursorY': cursorY,
        'colorArgb': colorArgb,
        'homeX': homeX,
        'homeY': homeY,
        'population': population,
        'troopCapacity': troopCapacity,
        // Derived, but still written so older builds reading this save
        // (additive-JSON rule) keep a correct value.
        'armySize': armySize,
        'tileCount': tileCount,
        'grainHarvest': grainHarvest,
        'livestockHarvest': livestockHarvest,
        'treasury': treasury,
        'debtTurns': debtTurns,
        'guardLevel': guardLevel,
        'popularity': popularity,
        'hungerYears': hungerYears,
        'taxRate': taxRate,
        'movementPoints': movementPoints,
        'bonusMovementPoints': bonusMovementPoints,
        'lastTax': lastTax,
        'lastTribute': lastTribute,
        'soldGrainThisTurn': soldGrainThisTurn,
        'soldCattleThisTurn': soldCattleThisTurn,
        'investedThisTurn': investedThisTurn,
        'recruitedThisTurn': recruitedThisTurn,
        'tilesGivenThisTurn': tilesGivenThisTurn,
        'tileGiveBase': tileGiveBase,
        'proposedThisTurnIds': proposedThisTurnIds,
        'assassinatedThisTurnSlots': assassinatedThisTurnSlots,
        'warThisYear': warThisYear,
        'recentWars': recentWars,
        'lastWarYear': lastWarYear,
        'lastDefendedYear': lastDefendedYear,
        'lastAttackYear': lastAttackYear,
        'peaceYears': peaceYears,
        'earlyUpkeepYear': earlyUpkeepYear,
        'truceUntilYear': {
          for (final e in truceUntilYear.entries) '${e.key}': e.value,
        },
        'rulerId': rulerId,
        'troops': [for (final t in troops) t.toJson()],
        'towns': [for (final t in towns) t.toJson()],
        'ships': [for (final s in ships) s.toJson()],
        'pendingShipReturns': [for (final r in pendingShipReturns) r.toJson()],
        'intelReports': [for (final r in intelReports) r.toJson()],
      };
}
