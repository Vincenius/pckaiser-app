import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../l10n/strings.dart';
import '../services/game_session.dart';
import '../services/online_game_session.dart';
import 'action_feedback.dart';
import 'drama_memory.dart';
import 'turn_report_memory.dart';

/// UI-facing game state for one running game (local hot-seat or online):
/// wraps the session, manages the in-turn undo stack (local only), drives
/// AI advancement and wars, and tracks handoffs and the "since your last
/// turn" recap baseline. All actions are async — local sessions complete
/// immediately, online sessions round-trip to the server.
class GameController extends ChangeNotifier {
  GameController(this._session) {
    _handoffPending = _session.isOnline ? !watchingWar : humanCount > 0;
    // The seat, not the engine's active player: a save resumed inside a
    // war pause must hand the device to the human war side.
    _handoffToSlot = currentSlot;
    _lastSeat = currentSlot;
  }

  /// Read-only viewer over a state while another player's turn runs
  /// (online off-turn "Reich ansehen"): the whole UI is keyed to the fixed
  /// [viewSlot] instead of the engine's active player, no handoff blocker,
  /// and every action dispatch is a silent no-op — the server would 403 an
  /// off-turn submission anyway, this just keeps the UI honest.
  GameController.readOnly(this._session, {required int viewSlot})
    : _viewSlotOverride = viewSlot {
    _handoffToSlot = viewSlot;
    _lastSeat = viewSlot;
  }

  final GameSession _session;
  final List<GameState> _undoStack = [];

  /// Drama popups each seat already saw (shared with the online overview).
  late final DramaMemory dramaMemory = DramaMemory.forSession(_session);

  /// Which year's turn report each seat already saw.
  late final TurnReportMemory turnReports = TurnReportMemory.forSession(
    _session,
  );

  /// What each [_undoStack] entry's action did (parallel list; null = no
  /// description) — named in the "Rückgängig: …" note.
  final List<ActionFeedback?> _undoFeedback = [];

  /// True when the undo stack was emptied by a randomized/irreversible
  /// step (not by a new turn) — the greyed undo button then says why.
  bool _undoBlocked = false;

  /// Shows a short confirmation after an action or an undo (the play
  /// screen wires its snackbar in); see [describeAction].
  void Function(String message)? onFeedback;

  int? _viewSlotOverride;

  /// True for the off-turn viewer (no actions, fixed view slot) and while
  /// the war opponent moves.
  bool get readOnly => _viewSlotOverride != null || watchingWar;

  /// Own side of the online war that is being fought right now (rounds or
  /// settlement), else null. Never set locally.
  int? get liveWarSlot {
    final session = _session;
    final war = state.activeWar;
    if (session is! LiveGameSession ||
        war == null ||
        war.phase == WarPhase.preparation) {
      return null;
    }
    final owned = humanControlledSlots(state, session.yourSlot);
    for (final slot in [war.attackerSlot, war.defenderSlot]) {
      if (owned.contains(slot)) return slot;
    }
    return null;
  }

  /// The realm the person at this screen plays: online the own seat
  /// (also while another realm moves), locally the seat at the turn.
  int get viewerSlot {
    final session = _session;
    return session is LiveGameSession ? session.yourSlot : currentSlot;
  }

  /// Online: the war opponent is moving and this seat watches on the map.
  bool get watchingWar => _session.awaitingRemote && liveWarSlot != null;

  /// Display name of the awaited player (online), if known.
  String? get awaitedName {
    final session = _session;
    return session is LiveGameSession ? session.awaitedName : null;
  }

  /// Online: the name of the player on realm [slot], null for a computer
  /// realm or a local game.
  String? playerNameOf(int slot) {
    final session = _session;
    return session is OnlineGameSession ? session.playerNames[slot] : null;
  }

  /// Set by the screen that owns the map: completes once the opponent's
  /// moves have been shown.
  Future<void> Function()? awaitWarReplay;

  /// The turn came back while the map was open: raises the turn blocker.
  void beginOnlineTurn() {
    _handoffPending = true;
    _handoffToSlot = currentSlot;
    _lastSeat = currentSlot;
    notifyListeners();
  }

  /// Switches the viewed realm (read-only mode only) — a player can hold
  /// several realms (control follows the ruler, §15.4).
  void setViewSlot(int slot) {
    if (_viewSlotOverride == null || _viewSlotOverride == slot) return;
    _viewSlotOverride = slot;
    notifyListeners();
  }

  /// The session's state was replaced from outside (online poll).
  void stateRefreshed() {
    final slot = warPrepSlot;
    final selected = selectedWarUnit;
    if (selected != null &&
        (slot == null || selected >= state.realm(slot).troops.length)) {
      selectedWarUnit = null;
    }
    notifyListeners();
  }

  /// All realm slots the seated player currently controls, including
  /// [currentSlot] — one per realm they hold.
  Set<int> get ownedSlots => humanControlledSlots(state, currentSlot);

  bool _handoffPending = false;
  int _handoffToSlot = 0;
  int _lastSeat = 0;
  bool _busy = false;

  /// The war unit the player has selected on the map (index into the
  /// human war side's troop list); null = nothing selected.
  ///
  /// Kept by the unit's id, not its index: a unit destroyed in battle
  /// leaves the list, and the index then pointed at a unit the player never
  /// picked (the next map tap marched it). Units without an id (0, hand-
  /// built or pre-id saves) fall back to the index.
  int? get selectedWarUnit {
    final index = _selectedUnitIndex;
    final id = _selectedUnitId;
    if (index == null || id == null || id == 0) return index;
    final at = _selectionTroops.indexWhere((t) => t.id == id);
    return at < 0 ? null : at;
  }

  set selectedWarUnit(int? index) {
    _selectedUnitIndex = index;
    final troops = _selectionTroops;
    _selectedUnitId = index != null && index >= 0 && index < troops.length
        ? troops[index].id
        : null;
  }

  int? _selectedUnitIndex;
  int? _selectedUnitId;

  /// The troop list [selectedWarUnit] indexes, as in [selectWarUnit].
  List<Troop> get _selectionTroops {
    final slot = state.activeWar?.phase == WarPhase.preparation
        ? warPrepSlot
        : warHumanSlot;
    return slot == null ? const [] : state.realm(slot).troops;
  }

  /// Tile indices (`y * width + x`) the winner has drag-selected to annex
  /// in the post-war settlement. Lives on the controller (not the screen)
  /// so the map's drag paint and the war panel's "Annektieren" button share
  /// one set; the engine plans a valid, affordable subset on confirm.
  final Set<int> settlementSelection = <int>{};

  /// Toggles a tile in/out of the settlement annex selection (tap).
  void toggleSettlementTile(int index) {
    if (!settlementSelection.remove(index)) settlementSelection.add(index);
    notifyListeners();
  }

  /// Adds a tile to the settlement annex selection (tap).
  void addSettlementTile(int index) {
    if (settlementSelection.add(index)) notifyListeners();
  }

  /// Replaces the whole settlement annex selection (box drag resize),
  /// notifying once.
  void setSettlementSelection(Iterable<int> tiles) {
    settlementSelection
      ..clear()
      ..addAll(tiles);
    notifyListeners();
  }

  void clearSettlementSelection() {
    if (settlementSelection.isEmpty) return;
    settlementSelection.clear();
    notifyListeners();
  }

  /// Tiles (index `y * width + x`) selected for transfer in the
  /// "Felder übertragen" multi-select — highlighted on the map while the
  /// pick is armed. Confirmed once via the banner's "Felder übertragen"
  /// button, not per tile.
  final Set<int> transferSelection = <int>{};

  /// Target realm of the active "Felder übertragen" multi-select; null
  /// when no transfer selection is in progress.
  int? _transferTargetSlot;
  int? get transferTargetSlot => _transferTargetSlot;

  /// Arms the "Felder übertragen" multi-select: subsequent map taps toggle
  /// tiles in [transferSelection] (see [toggleTransferTile]). The actual
  /// tile pick is armed separately via [startTilePick].
  void startTransferSelection(int targetSlot) {
    _transferTargetSlot = targetSlot;
    transferSelection.clear();
    notifyListeners();
  }

  /// Toggles a tile in/out of the transfer selection (tap).
  void toggleTransferTile(int index) {
    if (!transferSelection.remove(index)) transferSelection.add(index);
    notifyListeners();
  }

  /// Bulk-replaces the transfer selection (box drag) — one notify.
  void setTransferSelection(Iterable<int> tiles) {
    transferSelection
      ..clear()
      ..addAll(tiles);
    notifyListeners();
  }

  /// Ends the transfer multi-select (and the tile pick beneath it).
  void cancelTransferSelection() {
    if (_transferTargetSlot == null) return;
    _endTilePick();
    notifyListeners();
  }

  /// Whether undo is greyed out for a reason (a random or irreversible
  /// action this turn) rather than simply having nothing to take back: the
  /// screen hides the button only in the latter case.
  bool get undoBlocked => _undoBlocked;

  /// "In dieser Partie nicht mehr fragen" on the unused-moves question:
  /// kept for as long as this game stays open.
  bool skipUnusedMovesQuestion = false;

  /// True while [endTurn] lets the other realms move (busy overlay text).
  bool get advancing => _advancing;
  bool _advancing = false;

  // --- Build mode (design review flow 2) ------------------------------

  /// The field building (Kornfeld/Weide) just placed from the tile sheet:
  /// the map offers "place more" for it until another action follows.
  int? get buildOffer => _buildOffer;
  int? _buildOffer;

  /// While set, every map tap places this building on the tapped tile;
  /// the action bar becomes "Kornfeld setzen · n Züge · Fertig".
  int? get buildMode => _buildMode;
  int? _buildMode;

  static const _fieldBuildings = {Building.kornfeld, Building.weide};

  void startBuildMode() {
    final b = _buildOffer;
    if (b == null) return;
    _buildOffer = null;
    _buildMode = b;
    notifyListeners();
  }

  void endBuildMode() {
    if (_buildMode == null && _buildOffer == null) return;
    _buildMode = null;
    _buildOffer = null;
    notifyListeners();
  }

  /// Places the build mode's building on (x, y). Throws the engine's
  /// [ActionException] with the reason when the tile does not take it.
  /// The mode ends by itself when the moves run out.
  Future<void> buildHere(int x, int y) async {
    final b = _buildMode;
    if (b == null) return;
    await applyUndoable(Build(slot: currentSlot, x: x, y: y, building: b));
    if (_buildMode != null && currentRealm.movementPoints < 1) {
      _buildMode = null;
      notifyListeners();
    }
  }

  void _trackBuildOffer(PlayerAction action) {
    if (_buildMode != null) return;
    _buildOffer =
        action is Build &&
            _fieldBuildings.contains(action.building) &&
            currentRealm.movementPoints > 0
        ? action.building
        : null;
  }

  /// Hint banner text while a map tile pick is active (e.g. "station the
  /// new troop"); null = no pick pending.
  String? tilePickHint;

  /// Whether the active tile pick can be cancelled via the banner's
  /// cancel button. False for forced picks (e.g. seat relocation).
  bool tilePickCancellable = true;

  Future<bool> Function(int x, int y)? _tilePick;

  bool get tilePickActive => _tilePick != null;

  /// Routes the next map taps to [onPick] instead of the tile sheet.
  /// [onPick] returns true to accept the tile (ends the pick) or false to
  /// reject it (the pick stays active).
  void startTilePick({
    required String hint,
    required Future<bool> Function(int x, int y) onPick,
    bool cancellable = true,
  }) {
    tilePickHint = hint;
    tilePickCancellable = cancellable;
    _tilePick = onPick;
    notifyListeners();
  }

  /// Tears down any armed tile pick plus the transfer selection that rides
  /// on it. Does NOT notify — callers notify (or are mid-flow, e.g. a
  /// controller-listener repaint).
  void _endTilePick() {
    _tilePick = null;
    tilePickHint = null;
    _seatPickCompleter?.complete(null);
    _seatPickCompleter = null;
    seatPickCandidates = const {};
    _transferTargetSlot = null;
    transferSelection.clear();
  }

  void cancelTilePick() {
    if (_tilePick == null) return;
    _endTilePick();
    notifyListeners();
  }

  /// Feeds a map tap into the active pick; returns false when none is.
  Future<bool> resolveTilePick(int x, int y) async {
    final pick = _tilePick;
    if (pick == null) return false;
    if (await pick(x, y)) {
      _tilePick = null;
      tilePickHint = null;
    }
    notifyListeners();
    return true;
  }

  GameState get state => _session.state;

  /// True for online seats — the server is authoritative.
  bool get isOnline => _session.isOnline;

  /// The online match's turn timer in hours (null = no timer / local) —
  /// bounds the duel start slots the warPlan dialog offers.
  int? get turnTimeoutHours => _session.turnTimeoutHours;

  /// Online: the armed match deadline — during a war preparation the real
  /// war start (scheduled time or fallback). Null locally / without timer.
  DateTime? get turnDeadline => _session.turnDeadline;

  /// Online: another player is awaited — the play screen should hand
  /// back to the waiting lobby.
  bool get awaitingRemote => _session.awaitingRemote;

  /// What the seated player may see (hidden information). Filtered for
  /// [currentSlot] — the *seat*, not necessarily the engine's active
  /// player (see [currentSlot]). Online states arrive pre-filtered from
  /// the server; the local filter is idempotent on them.
  GameState get visibleState => visibleStateFor(state, currentSlot);

  /// The slot of the player seated at the device. Normally the engine's
  /// active player; during a war it is the war side whose input is
  /// awaited (the acting human side — `warActingSlot`), which pauses
  /// another realm's turn: an AI attacker's, or in a human-vs-human war
  /// the human attacker's while the defender responds. Keying the whole
  /// UI (map filter, status row, menus) off the seat keeps the seated
  /// player from seeing or controlling the paused realm.
  int get currentSlot {
    // While watching, the acting side is the opponent: keyed to it, the
    // filter would hide the own realm.
    final override =
        _viewSlotOverride ??
        _seatChoiceSlot ??
        (watchingWar ? liveWarSlot : null);
    if (override != null) return override;
    if (state.activeWar != null) {
      final acting = warActingSlot(state);
      if (acting != null) return acting;
    }
    // Online, while another player's input is awaited (e.g. the opponent's
    // paused turn resumes right after a peace), the seat stays with this
    // device: keyed to the engine's active player, the HUD flashed the
    // opponent's filtered realm (0 T, popularity 0, an uprising warning)
    // until the screen handed back to the lobby (design review 15/24).
    final session = _session;
    if (session is LiveGameSession && session.awaitingRemote) {
      return session.yourSlot;
    }
    return state.currentPlayer;
  }

  /// True while a war pauses another realm's turn: the seated player may
  /// only act in the war, so the regular menus are locked (they would
  /// issue actions outside the seat's own turn).
  bool get warPauseActive => currentSlot != state.currentPlayer;

  Realm get currentRealm => state.realm(currentSlot);

  int get humanCount =>
      state.dynasties.where((d) => d.status == DynastyStatus.human).length;

  bool get busy => _busy;

  /// True while the device should show the "hand to player X" blocker.
  bool get handoffPending => _handoffPending;
  int get handoffToSlot => _handoffToSlot;

  bool get canUndo => _undoStack.isNotEmpty;

  /// Why undo is unavailable right now, for the greyed button.
  String get undoUnavailableReason =>
      tr(_undoBlocked ? 'game.undoIrreversible' : 'game.undoNothing');

  void _clearUndo({required bool blocked}) {
    _undoStack.clear();
    _undoFeedback.clear();
    _undoBlocked = blocked;
  }

  int _treasuryOf(int slot) =>
      slot >= 1 && slot <= state.realms.length ? state.realm(slot).treasury : 0;

  ActionFeedback? _feedback(
    PlayerAction action,
    ActionResult result,
    int treasuryBefore,
  ) {
    final feedback = describeAction(action, result, treasuryBefore);
    if (feedback != null) onFeedback?.call(feedback.message);
    return feedback;
  }

  /// False online: the server never takes an action back.
  bool get supportsUndo => _session.canUndo;

  /// The game-ending event, when the game is over. The scan skips the
  /// `redacted` placeholders an online (filtered) state keeps in place of
  /// events hidden from this seat — the game end itself is always public.
  GameEvent? get gameEndEvent {
    for (var i = state.events.length - 1; i >= 0; i--) {
      final event = state.events[i];
      if (event.type == 'redacted') continue;
      return switch (event.type) {
        'gameWon' || 'gameDraw' || 'humansDefeated' => event,
        _ => null,
      };
    }
    return null;
  }

  bool get gameOver => gameEndEvent != null;

  /// The human slot that must act in the current war (the acting side —
  /// in a human-vs-human war the input alternates within each round).
  int? get warHumanSlot => warActingSlot(state);

  /// The war-participant slot the seated (or viewing) player controls
  /// during the PREPARATION window, or null. Unlike [warHumanSlot] it
  /// stays set after this side answered its warPlan (online the panel
  /// must keep offering the per-unit stance orders until the war starts)
  /// and works for the read-only viewer.
  int? get warPrepSlot {
    final war = state.activeWar;
    if (war == null || war.phase != WarPhase.preparation) return null;
    final owned = ownedSlots;
    for (final slot in [war.attackerSlot, war.defenderSlot]) {
      if (owned.contains(slot)) return slot;
    }
    return null;
  }

  /// The realm the Militär menus act for: the own war side while it may
  /// mobilize (online it is not the seat at the turn then), else the seat.
  int get militarySlot {
    final slot = warPrepSlot;
    return slot != null && mayMobilize(state, slot) ? slot : currentSlot;
  }

  Realm get militaryRealm => state.realm(militarySlot);

  bool _isPrepOrder(PlayerAction action) =>
      action.slot == warPrepSlot && _prepStanceAllowed(action);

  /// War-preparation orders are the actions allowed through the read-only
  /// viewer: online the DEFENDER lines up their troops while another
  /// player's turn runs, and either combatant may revise its start plan
  /// (control mode + proposed times, `WarPrepPlan` — user request
  /// 2026-08-09). The server accepts both out of turn while the
  /// preparation window runs. Taking command back from the no-show
  /// autopilot mid-war (`ResumeWarCommand` — user request 2026-08-24) is
  /// allowed the same way: the delegated side is never the awaited player
  /// either.
  bool _prepStanceAllowed(PlayerAction action) =>
      ((action is SetTroopStance ||
              isMobilization(action) ||
              action is WarPrepPlan ||
              action is StartWarNow) &&
          action.slot == warPrepSlot) ||
      (action is ResumeWarCommand && action.slot == warAutoSlot);

  /// The war-participant slot the seated (or viewing) player controls that
  /// is currently delegated to the no-show autopilot (`war.autoSlots`)
  /// during the ROUNDS phase — they may take command back at any time
  /// (`ResumeWarCommand`, user request 2026-08-24). Null outside an active
  /// war's rounds, or when their side is not delegated.
  int? get warAutoSlot {
    final war = state.activeWar;
    if (war == null || war.phase != WarPhase.rounds) return null;
    final owned = ownedSlots;
    for (final slot in [war.attackerSlot, war.defenderSlot]) {
      if (owned.contains(slot) && war.autoSlots.contains(slot)) return slot;
    }
    return null;
  }

  /// The war ([attacker, defender, year] — §11.1 allows one war per realm
  /// per year) whose defender briefing already fired. An explicit marker:
  /// the old approach inferred "brief exactly once" from whether the
  /// `warDeclared` event was still inside the recap window, which coupled
  /// a one-time UI popup to recap-baseline timing.
  String? _warBriefedKey;

  /// True exactly once per war for its defender: whether the "Krieg !"
  /// orientation popup is still owed. Marks the war as briefed.
  ///
  /// `[FIX 2026-08-24, user report]` The in-memory marker alone was not
  /// enough: ONLINE every turn — and every war round — enters through a
  /// freshly built GameScreen/GameController, so [_warBriefedKey] was
  /// always null again and the defender got the briefing round after
  /// round. It is an OPENING briefing, so it is anchored in the war state
  /// too: only the first round owes it, and only while this side has not
  /// yet given any war input (`actedSlots`, kept by the server; empty in
  /// local hot-seat play, where the marker below already does the job).
  bool takeWarBriefing(int slot) {
    final war = state.activeWar;
    if (war == null ||
        war.phase != WarPhase.rounds ||
        war.defenderSlot != slot) {
      return false;
    }
    if (war.round > 0 || war.actedSlots.contains(slot)) return false;
    final key = '${war.attackerSlot}-${war.defenderSlot}-${state.year}';
    if (_warBriefedKey == key) return false;
    _warBriefedKey = key;
    return true;
  }

  /// Events the seated player has not seen yet — the recap card. The
  /// baseline is an absolute event position (`prunedEventCount + index`,
  /// stable across pruning) stored in the game state, so it survives app
  /// restarts (and lives server-side for online seats). Includes the news
  /// a war round report left out (`recapEventsFor`).
  List<GameEvent> recapFor(int slot) => recapEventsFor(state, slot);

  /// The events since the last war round report of [slot] — without the
  /// news the year's recap still owes.
  List<GameEvent> warRecapFor(int slot) =>
      recapEventsFor(state, slot, owed: false);

  bool _saveFailed = false;

  /// Runs [step], which auto-saves at its end. A failed save (disk full, no
  /// permission) must not abort the turn flow: the state already moved on,
  /// and skipping the handoff after it showed the next seat the previous
  /// player's screen. Play goes on in memory; [_reportSaveFailure] tells.
  Future<void> _saveTolerant(Future<Object?> Function() step) async {
    try {
      await step();
    } on SaveFailedException {
      _saveFailed = true;
    }
  }

  /// Called after the final notification, so the notice outlives the
  /// toast clearing at a handoff.
  void _reportSaveFailure() {
    if (!_saveFailed) return;
    _saveFailed = false;
    onFeedback?.call(tr('game.saveFailed'));
  }

  void confirmHandoff() {
    _handoffPending = false;
    _lastSeat = currentSlot;
    notifyListeners();
  }

  /// Hot-seat: when the seat changed hands (a human-vs-human war passes
  /// the input between the two sides, a war end returns it to the paused
  /// turn's player), raise the handoff blocker so the device can be
  /// passed without leaking the successor's view.
  void _maybeRequestSeatHandoff() {
    final seat = currentSlot;
    if (seat == _lastSeat) return;
    _lastSeat = seat;
    // Online a device seats exactly one player — no handoff, the screen
    // hands back to the lobby via [awaitingRemote] instead.
    if (_session.isOnline) return;
    if (state.dynasty(seat).status != DynastyStatus.human) return;
    _handoffPending = true;
    _handoffToSlot = seat;
  }

  /// Hot-seat: human seats whose realm was overrun during the last
  /// operation, each with its `realmOverrun` event, still owed the
  /// "Reich verloren!" popup. The engine hands such a seat to the computer
  /// at once, so without a handoff of its own the player never got a turn
  /// to learn what happened.
  final List<(int, GameEvent)> _fallenSeats = [];

  /// Where the device goes after the last fallen seat saw its popup.
  int? _afterFallenSlot;

  /// The overrun seat the current handoff is for, or null.
  int? get fallenSeat => _fallenSeats.isEmpty ? null : _fallenSeats.first.$1;

  /// The `realmOverrun` event of [fallenSeat].
  GameEvent? get fallenSeatEvent =>
      _fallenSeats.isEmpty ? null : _fallenSeats.first.$2;

  /// Human seats and the absolute event position before an operation that
  /// can end a war — compared afterwards by [_queueFallenSeats].
  (Set<int>, int) _fallenWatch() => (
    {
      for (final realm in state.realms)
        if (state.dynasty(realm.slot).status == DynastyStatus.human) realm.slot,
    },
    state.prunedEventCount + state.events.length,
  );

  void _queueFallenSeats((Set<int>, int) watch) {
    if (_session.isOnline || gameOver) return;
    final (humansBefore, eventPos) = watch;
    final from = (eventPos - state.prunedEventCount).clamp(
      0,
      state.events.length,
    );
    if (_fallenSeats.isEmpty) _afterFallenSlot = null;
    for (var i = from; i < state.events.length; i++) {
      final e = state.events[i];
      if (e.type != 'realmOverrun' ||
          !humansBefore.contains(e.slot) ||
          state.dynasty(e.slot).status == DynastyStatus.human ||
          _fallenSeats.any((f) => f.$1 == e.slot)) {
        continue;
      }
      _fallenSeats.add((e.slot, e));
    }
    if (_fallenSeats.isEmpty) return;
    // A handoff raised meanwhile (the resumed turn's player, the other war
    // side) is where the device goes once the fallen seats are done.
    if (_handoffPending && _handoffToSlot != _fallenSeats.first.$1) {
      _afterFallenSlot = _handoffToSlot;
    }
    _handoffPending = true;
    _handoffToSlot = _fallenSeats.first.$1;
  }

  /// Called once the fallen seat saw its popup: hands the device to the
  /// next fallen seat, else to whoever plays on.
  void fallenSeatShown() {
    if (_fallenSeats.isEmpty) return;
    _fallenSeats.removeAt(0);
    if (_fallenSeats.isNotEmpty) {
      _handoffToSlot = _fallenSeats.first.$1;
    } else {
      // The device was passed to the fallen player, so it must come back
      // even when the same player plays on.
      _handoffToSlot = _afterFallenSlot ?? currentSlot;
      _afterFallenSlot = null;
      _lastSeat = currentSlot;
    }
    _handoffPending = !gameOver;
    notifyListeners();
  }

  void markRecapSeen(int slot) {
    // Written into the session's live state (persisted with the next
    // auto-save) — endTurn copies the state right after, carrying it
    // over. Online the server moves the baseline at end_turn; this local
    // write only keeps the recap from re-showing within the turn.
    // During the own war's rounds only the war was reported: the other
    // news stays owed for the next recap.
    final war = state.activeWar;
    if (war != null && war.phase == WarPhase.rounds && war.isParticipant(slot)) {
      markRecapAfterWarRound(state, slot);
    } else {
      markRecapCaughtUp(state, slot);
    }
  }

  /// Deterministic in-turn action — undoable locally
  /// (PROJECT_REQUIREMENTS); online there is no undo, the action is final.
  Future<ActionResult> applyUndoable(PlayerAction action) async {
    // Only the read-only viewer needs the war path; on the own turn a
    // mobilization stays undoable like any other in-turn action.
    if (readOnly && _isPrepOrder(action)) return applyWarAction(action);
    if (_busy || readOnly) return ActionResult(state, const []);
    final snapshot = state;
    final treasuryBefore = _treasuryOf(action.slot);
    _busy = true;
    notifyListeners();
    try {
      final result = await _session.apply(action);
      _trackBuildOffer(action);
      final feedback = _feedback(action, result, treasuryBefore);
      if (_session.canUndo) {
        _undoStack.add(snapshot);
        _undoFeedback.add(feedback);
        _undoBlocked = false;
      }
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Randomized or irreversible action — clears the undo stack.
  Future<ActionResult> applyIrreversible(PlayerAction action) async {
    if (_isPrepOrder(action)) return applyWarAction(action);
    if (_busy || readOnly) return ActionResult(state, const []);
    final treasuryBefore = _treasuryOf(action.slot);
    _busy = true;
    notifyListeners();
    try {
      final result = await _session.apply(action);
      _buildOffer = null;
      _clearUndo(blocked: true);
      _feedback(action, result, treasuryBefore);
      // Random outcomes are saved at once: otherwise leaving the game and
      // reloading the turn-start save rolled a failed spy or marriage again.
      // Not while a seat choice pauses an AI turn (see [resolveDecision]).
      if (_seatChoiceSlot == null) await _saveTolerant(_session.save);
      return result;
    } finally {
      _busy = false;
      notifyListeners();
      _reportSaveFailure();
    }
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    // An armed tile pick captured indices from the pre-undo state (e.g.
    // "station troop n") — cancel it so it can't act on the reverted list.
    _endTilePick();
    _session.restore(_undoStack.removeLast());
    final undone = _undoFeedback.removeLast();
    onFeedback?.call(
      undone == null
          ? tr('game.undoneGeneric')
          : tr('game.undone', {'what': undone.what}),
    );
    notifyListeners();
  }

  /// Ends the seated player's turn: clears undo, lets the AI play, then
  /// requests a handoff to the next human (auto-saved inside). Online the
  /// server advances; when another player is awaited afterwards,
  /// [awaitingRemote] turns true and the play screen hands back.
  Future<void> endTurn() async {
    if (_busy || readOnly) return;
    _busy = true;
    _advancing = true;
    _buildMode = null;
    _buildOffer = null;
    _endTilePick();
    _clearUndo(blocked: false);
    markRecapSeen(currentSlot);
    notifyListeners();
    final watch = _fallenWatch();
    try {
      await _saveTolerant(_session.endTurnAndAdvance);
      _handoffToSlot = state.currentPlayer;
      if (_session.isOnline) {
        // One device seats exactly one player online: a handoff appears
        // only when the next awaited input is again this seat's.
        _handoffPending = !_session.awaitingRemote && !gameOver;
      } else {
        _handoffPending =
            humanCount > 1 ||
            state.dynasty(state.currentPlayer).status == DynastyStatus.human;
      }
      // A war against a human defender pauses the AI advance; the war UI
      // takes over instead of a handoff.
      if (state.activeWar != null && !_session.awaitingRemote) {
        _handoffPending = true;
        _handoffToSlot = warHumanSlot ?? _handoffToSlot;
      }
      _lastSeat = currentSlot;
      _queueFallenSeats(watch);
    } finally {
      _busy = false;
      _advancing = false;
      notifyListeners();
      _reportSaveFailure();
    }
  }

  /// Ends the seated player's war-round input: in a human-vs-human war
  /// the attacker hands the round to the defender, otherwise the AI side
  /// moves and the round advances. When the war finishes, AI turns
  /// resume until a human's action phase. Returns the round's events
  /// (battles, plunders, war end) so the UI can show them as a report
  /// popup.
  Future<List<GameEvent>> endWarRound() async {
    if (_busy || readOnly) return const [];
    final actingSlot = warHumanSlot;
    _busy = true;
    selectedWarUnit = null;
    notifyListeners();
    var events = const <GameEvent>[];
    // Pre-round positions of the AI side's units: the human can't watch
    // the AI act, so the round report lists the enemy's movements.
    final beforePositions = <int, List<(String, int, int)>>{};
    final watch = _fallenWatch();
    final warBefore = state.activeWar;
    if (warBefore != null) {
      for (final slot in [warBefore.attackerSlot, warBefore.defenderSlot]) {
        if (state.dynasty(slot).status != DynastyStatus.human) {
          beforePositions[slot] = [
            for (final t in state.realm(slot).troops) (t.name, t.x, t.y),
          ];
        }
      }
    }
    try {
      _clearUndo(blocked: true);
      // One shared engine entry point (client + server): a human-vs-human
      // attacker hands over, otherwise the AI sides respond and the round
      // advances — see endWarRoundFor.
      if (actingSlot != null) {
        events = await _session.endWarRound(actingSlot);
        // Mark the war report "seen up to here" for the side that just acted,
        // so the next war turn's report shows only the opponent's response,
        // not every battle since this player's last full turn. Online the
        // server already moved the baseline (and ran any post-war AI advance
        // after it); re-doing it here would hide those post-war events from
        // the recap — so only the local engine needs this.
        if (!_session.isOnline) markRecapAfterWarRound(state, actingSlot);
      }
      await _resumeAfterWarIfOver();
      _maybeRequestSeatHandoff();
      _queueFallenSeats(watch);
    } finally {
      _busy = false;
      notifyListeners();
      _reportSaveFailure();
    }
    return [...events, ..._enemyMovementEvents(beforePositions)];
  }

  /// Synthetic (report-only, never stored) events describing what the AI
  /// side's units did this round. Skipped once the war is over — the
  /// post-war troop return would otherwise read as movement.
  List<GameEvent> _enemyMovementEvents(
    Map<int, List<(String, int, int)>> before,
  ) {
    if (before.isEmpty || state.activeWar == null) return const [];
    final events = <GameEvent>[];
    for (final entry in before.entries) {
      final troops = state.realm(entry.key).troops;
      if (troops.isEmpty) continue;
      // Match after-units to a distinct same-named before-entry, in list
      // order (names can repeat — same scheme as the war snapshots).
      final used = List<bool>.filled(entry.value.length, false);
      var moves = 0;
      for (final troop in troops) {
        for (var i = 0; i < entry.value.length; i++) {
          final (name, x, y) = entry.value[i];
          if (used[i] || name != troop.name) continue;
          used[i] = true;
          if (x != troop.x || y != troop.y) {
            moves++;
            events.add(
              GameEvent(
                year: state.year,
                slot: entry.key,
                type: 'enemyMoved',
                visibility: EventVisibility.public,
                payload: {
                  'unit': troop.name,
                  'fromX': x,
                  'fromY': y,
                  'x': troop.x,
                  'y': troop.y,
                },
              ),
            );
          }
          break;
        }
      }
      if (moves == 0) {
        events.add(
          GameEvent(
            year: state.year,
            slot: entry.key,
            type: 'enemyHolds',
            visibility: EventVisibility.public,
          ),
        );
      }
    }
    return events;
  }

  /// Set by the play screen: asks [slot] on the map for the seat that
  /// replaces a lost one.
  Future<void> Function(int slot)? askSeatChoice;

  /// The war loser choosing a seat at the device while another realm's turn
  /// is paused; null otherwise.
  int? _seatChoiceSlot;
  int? get seatChoiceSlot => _seatChoiceSlot;

  /// Both sides of the latest war; it is gone from the state once it ended.
  Set<int> _warSides = const {};

  bool _disposed = false;

  /// The screen disposes the controller when it closes — online also while
  /// a submission is still out (back button during "Zug beenden"). The
  /// action's `finally` then notifies a disposed notifier, which throws.
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    final war = state.activeWar;
    if (war != null) _warSides = {war.attackerSlot, war.defenderSlot};
    super.notifyListeners();
  }

  /// Hot-seat: a war loser chooses their new seat before the paused turn
  /// goes on, else the next realm could attack a seat they never picked.
  /// The realm at the turn is asked by the normal prompts instead.
  Future<void> _askLostSeats() async {
    final ask = askSeatChoice;
    if (ask == null || _session.isOnline || gameOver) return;
    final losers = [
      for (final d in state.pendingDecisions)
        if (d.type == 'relocateCapital' &&
            d.decidingSlot != state.currentPlayer &&
            _warSides.contains(d.decidingSlot) &&
            state.dynasty(d.decidingSlot).status == DynastyStatus.human)
          d.decidingSlot,
    ];
    for (final slot in losers) {
      _seatChoiceSlot = slot;
      _maybeRequestSeatHandoff();
      // The map must take the tap and the answer.
      _busy = false;
      notifyListeners();
      try {
        await ask(slot);
      } finally {
        _busy = true;
        _seatChoiceSlot = null;
      }
    }
  }

  /// Call after a war action ended the war outside [endWarRound] (capital
  /// capture during a march): resumes the paused AI advance and saves.
  Future<void> resumeAfterWar() async {
    if (_busy || state.activeWar != null) return;
    _busy = true;
    notifyListeners();
    final watch = _fallenWatch();
    try {
      await _resumeAfterWarIfOver();
      _maybeRequestSeatHandoff();
      _queueFallenSeats(watch);
    } finally {
      _busy = false;
      notifyListeners();
      _reportSaveFailure();
    }
  }

  /// After a war ends outside the turn flow, resume the AI advance
  /// (local; the server does this inside the submission online).
  Future<void> _resumeAfterWarIfOver() async {
    if (state.activeWar != null) {
      await _saveTolerant(_session.save);
      return;
    }
    await _askLostSeats();
    // A war that interrupted AI processing leaves the AI attacker's turn
    // half-finished — the session completes it and advances.
    final pausedAiTurn =
        !_session.isOnline &&
        state.dynasty(state.currentPlayer).status != DynastyStatus.human;
    await _saveTolerant(_session.resumeAfterWar);
    if (pausedAiTurn) {
      _handoffPending = true;
      _handoffToSlot = state.currentPlayer;
    }
  }

  /// Tile indices (`y * width + x`) that should be highlighted on the
  /// map — set during a seat pick, rendered as pulsing gold rings.
  Set<int> seatPickCandidates = const <int>{};

  /// Completer for the seat pick: resolved when the user taps a valid
  /// tile or cancels.
  Completer<(int, int)?>? _seatPickCompleter;

  /// Opens a map pick for seat relocation: highlights [candidates] on the
  /// map (unless [highlightCandidates] is false), shows a banner, and
  /// returns the tapped tile or null on cancel.
  Future<(int, int)?> pickSeatOnMap({
    required String hint,
    required Set<int> candidates,
    bool cancellable = false,
    bool highlightCandidates = true,
  }) {
    _seatPickCompleter?.complete(null);
    final completer = Completer<(int, int)?>();
    _seatPickCompleter = completer;
    seatPickCandidates = highlightCandidates ? candidates : const <int>{};
    final map = state.map;
    startTilePick(
      hint: hint,
      cancellable: cancellable,
      onPick: (x, y) async {
        if (candidates.contains(map.index(x, y))) {
          _seatPickCompleter = null;
          seatPickCandidates = const {};
          completer.complete((x, y));
          return true;
        }
        return false;
      },
    );
    return completer.future;
  }

  /// Set by the screen that owns the Flame map: centers the view on a
  /// tile. Lets the war panel — which has no access to the map — scroll
  /// the board to a unit picked from its LIST.
  void Function(int x, int y)? focusTile;

  /// Selects the war unit at [index] (index into the war side's troop
  /// list); null clears the selection.
  ///
  /// [focusMap] centers the map on that unit — passed by the war panel's
  /// unit chips (user request 2026-08-08: picking an army from the list
  /// must scroll the map to it), NOT by taps on the map itself, where the
  /// unit is under the finger already and a jump would be disorienting.
  void selectWarUnit(int? index, {bool focusMap = false}) {
    selectedWarUnit = index;
    if (focusMap && index != null) {
      final slot = state.activeWar?.phase == WarPhase.preparation
          ? warPrepSlot
          : warHumanSlot;
      final troops = slot == null ? const [] : state.realm(slot).troops;
      if (index < troops.length) {
        focusTile?.call(troops[index].x, troops[index].y);
      }
    }
    notifyListeners();
  }

  /// A map tap during the war preparation: selects the own troop on the
  /// tile, each further tap the next one of a stack; after the last the
  /// selection is cleared. Returns whether a troop was selected, so the
  /// screen knows if the tap is still free for something else.
  bool selectPrepTroopAt(int x, int y) {
    final slot = warPrepSlot;
    if (slot == null) return false;
    final troops = state.realm(slot).troops;
    final here = [
      for (var i = 0; i < troops.length; i++)
        if (troops[i].x == x && troops[i].y == y) i,
    ];
    if (here.isEmpty) return false;
    final selected = selectedWarUnit;
    // indexOf is -1 for a selection elsewhere: the stack starts at 0.
    final next = selected == null ? 0 : here.indexOf(selected) + 1;
    final found = next < here.length;
    selectWarUnit(found ? here[next] : null);
    return found;
  }

  /// War actions from the war panel (move, plunder, peace wish,
  /// settlement picks). A settlement finish can end the war and return
  /// the seat to the paused turn's player — hot-seat then needs a
  /// handoff before the successor's view appears.
  Future<ActionResult> applyWarAction(PlayerAction action) async {
    if (_busy || (readOnly && !_prepStanceAllowed(action))) {
      return ActionResult(state, const []);
    }
    _busy = true;
    notifyListeners();
    final watch = _fallenWatch();
    try {
      final result = await _session.apply(action);
      _clearUndo(blocked: true);
      if (state.activeWar == null) selectedWarUnit = null;
      _maybeRequestSeatHandoff();
      _queueFallenSeats(watch);
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Resolves a pending decision for [slot]. Allowed from the read-only
  /// viewer for the seat's OWN slots: online, decisions are answered out
  /// of turn by design (the warPlan prompt of a war preparation is the
  /// main case — the defender answers it right from the map view).
  Future<void> resolveDecision(
    String decisionId,
    int slot,
    Map<String, dynamic> choice,
  ) async {
    if (_busy || (readOnly && !ownedSlots.contains(slot))) return;
    _busy = true;
    notifyListeners();
    try {
      await _session.apply(
        ResolveDecision(slot: slot, decisionId: decisionId, choice: choice),
      );
      // Decision outcomes are randomized/irreversible — snapshots from
      // before the resolution must not stay undoable.
      _clearUndo(blocked: true);
      // A resolution can move the seat (a defender delegating a war hands
      // the round back to the attacker) — hot-seat then needs the blocker
      // before the successor's view appears.
      _maybeRequestSeatHandoff();
      // A seat choice pauses an AI turn: a save from here would replay that
      // turn. The resumed advance saves right after.
      if (_seatChoiceSlot == null) await _saveTolerant(_session.save);
    } finally {
      _busy = false;
      notifyListeners();
      _reportSaveFailure();
    }
  }
}
