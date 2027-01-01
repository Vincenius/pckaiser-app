import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart' show GameWidget;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:game_core/game_core.dart' as gc;

import '../game/map_game.dart';
import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../l10n/tile_labels.dart' show tileLocation;
import '../services/api_client.dart';
import '../services/game_session.dart';
import '../services/local_game_session.dart';
import '../services/online_game_session.dart';
import '../services/save_service.dart';
import '../services/stats_service.dart';
import '../state/game_controller.dart';
import '../state/map_zoom_memory.dart';
import '../theme/pk_theme.dart';
import 'achievements_screen.dart' show achievementName;
import 'setup_screen.dart';
import '../tutorial/tutorial_overlay.dart';
import '../tutorial/tutorial_steps.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/decisions.dart';
import '../widgets/event_feed.dart' show showEventFeed;
import '../widgets/game_end_view.dart';
import '../widgets/height_reporter.dart';
import '../widgets/menus.dart';
import '../widgets/message_button.dart';
import '../widgets/realm_shield.dart';
import '../widgets/target_mode_bar.dart';
import '../widgets/tile_sheet.dart';
import '../widgets/toast_stack.dart';
import '../widgets/war_attack_confirm.dart';
import '../widgets/war_panel.dart';
import '../widgets/war_report.dart';
import '../widgets/warn_line.dart';

/// Which map drag-select is armed: none, cultivating fields (peacetime),
/// transferring own tiles (peacetime multi-select), or annexing enemy tiles
/// in a post-war settlement. Field and transfer are both peacetime-only and
/// never overlap (transfer rides on the armed tile pick, which blocks field
/// mode); annex is war-settlement-only. They share the map's drag-select
/// plumbing.
enum _DragMode { none, field, transfer, annex }

/// How often the online hand-back retries its pop (200 ms apart) before it
/// gives up — see `_GameScreenState._handBackToLobby`.
const int _handBackAttempts = 300;

/// The in-game screen: Flame map + HUD + menus, with the hot-seat handoff
/// blocker and pending-decision prompts layered on top.
class GameScreen extends StatefulWidget {
  const GameScreen._({required this.sessionFuture, this.tutorial = false});

  /// A new local game. The setup screen creates the session first, so a
  /// failed start leaves the player on the filled-in setup form.
  factory GameScreen.create({required LocalGameSession session}) =>
      GameScreen._(sessionFuture: Future.value(session));

  factory GameScreen.resume({
    required String slotName,
    required SaveService saves,
  }) => GameScreen._(
    sessionFuture: LocalGameSession.resume(slotName: slotName, saves: saves),
  );

  /// Interactive tutorial: a real single-player game (fixed seed) with
  /// the step overlay on top. The session is ephemeral — never saved.
  factory GameScreen.tutorial({required SaveService saves}) => GameScreen._(
    sessionFuture: LocalGameSession.create(
      slotName: tutorialSlotName,
      setup: tutorialSetup(),
      saves: saves,
      persist: false,
    ),
    tutorial: true,
  );

  /// One online turn: the session already holds the server's view; the
  /// screen pops itself once another player is awaited.
  factory GameScreen.online({required GameSession session}) =>
      GameScreen._(sessionFuture: Future.value(session));

  final Future<GameSession> sessionFuture;
  final bool tutorial;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  GameController? _controller;
  MapGame? _game;

  /// Per-seat map zoom of this game; null in the tutorial.
  MapZoomMemory? _zoomMemory;
  bool _poppedForRemote = false;

  /// Whether the handoff blocker was up at the last controller notification
  /// (see [_clearToastsOnHandoff]).
  bool _handoffWasPending = false;

  /// Achievements reached in a local game: a short notice each.
  StreamSubscription<List<gc.AchievementUnlock>>? _unlocks;

  /// The running online match, for the messages; null in local games.
  OnlineGameSession? _online;

  /// The running local game (end screen: "Neues Spiel"); null online.
  LocalGameSession? _local;
  bool _messagesOpen = false;

  LiveGameSession? _live;
  bool _livePolling = false;
  bool _liveOffline = false;
  bool _inForeground = true;

  /// Set after a pause: what happened meanwhile is marked, not replayed.
  bool _skipReplay = false;

  /// Highest war step already shown.
  int _seenStep = 0;

  /// Whether the running notification stems from the server, not from an
  /// action of this device.
  bool _fromServer = false;

  /// The end of a watched war is reported before the screen hands back.
  bool _holdHandBack = false;

  /// Tiles (index `y * width + x`) drag-selected for batch cultivation —
  /// wired into [MapGame.dragSelection] while [_dragMode] is `field`.
  /// (Annexation uses the controller's own selection set.)
  final Set<int> _selectedFields = <int>{};

  /// Which map drag-select is currently armed. Field mode is user-toggled;
  /// annex mode is driven by the war phase (see [_syncDragMode]).
  _DragMode _dragMode = _DragMode.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _unlocks = StatsService.instance?.unlocks.listen((reached) {
      if (!mounted) return;
      final controller = _controller;
      for (final u in reached) {
        final text = tr('ach.unlockedToast', {
          'name': achievementName(u.achievement, u.tier),
        });
        // Unlocks arrive with the turn-end auto-save, right before the
        // handoff clears every toast: hold them for the next turn start.
        if (controller != null &&
            (controller.busy || controller.handoffPending)) {
          _heldUnlocks.add(text);
        } else {
          _toast(text);
        }
      }
    });
    widget.sessionFuture.then(
      (session) {
        if (!mounted) return;
        if (session is OnlineGameSession) _online = session;
        if (session is LocalGameSession) _local = session;
        final controller = GameController(session);
        // The tutorial is single-player: skip the hot-seat handoff blocker
        // and its recap popup so the first step card appears immediately.
        if (widget.tutorial) controller.confirmHandoff();
        // Online the player opened this turn with "Zug spielen" and nobody
        // takes the device over, so the start screen would only cost a tap.
        // It stays for a turn that comes back while the map is open
        // (`beginOnlineTurn`), where it marks the change of turn.
        // Locally with a single human there is nobody to pass the device
        // to either (design review 05/02): straight to the report.
        final startNow =
            (session.isOnline || controller.humanCount <= 1) &&
            controller.handoffPending &&
            !controller.gameOver;
        if (startNow) controller.confirmHandoff();
        final zoomMemory = MapZoomMemory.forSession(session);
        _zoomMemory = zoomMemory;
        final fixedFocus = controller.watchingWar || startNow;
        final focusSlot = fixedFocus
            ? controller.currentSlot
            : controller.visibleState.currentPlayer;
        final game = MapGame(
          initial: controller.visibleState,
          focusSlot: fixedFocus ? controller.currentSlot : null,
          initialZoom: zoomMemory?.read(focusSlot),
        );
        game.viewerSlot = () => controller.viewerSlot;
        game.onTileTap = (x, y) => _onTileTap(controller, x, y);
        game.onLongPressTile = (x, y) => _onLongPressTile(controller, x, y);
        game.onBoxDrag = (x, y) => _onBoxDrag(controller, x, y);
        game.onBoxDragEnd = () => _onBoxSelectDone(controller);
        // Lets the war panel scroll the map to a unit picked from its list.
        controller.focusTile = game.focusOnTile;
        controller.onFeedback = _toast;
        controller.askSeatChoice = (slot) async {
          if (!mounted) return;
          game.focusOnRealm(slot);
          await promptSeatChoice(controller, slot);
        };
        // Assign the field now (not only in the setState below) so
        // _syncDragMode's _applyDragMode can wire the map immediately — a
        // save resumed mid-settlement must arm annex mode right away.
        _game = game;
        if (session is LiveGameSession) _live = session;
        controller.awaitWarReplay = () => _awaitReplay(game);
        _markWarStepsSeen(controller, game);
        _syncWarOverlay(controller, game);
        _syncDragMode(controller);
        _handoffWasPending = controller.handoffPending;
        controller.addListener(() {
          _clearToastsOnHandoff(controller);
          _flushHeldUnlocks(controller);
          _showNewWarSteps(controller, game);
          game.updateState(controller.visibleState);
          game.highlightTiles = controller.seatPickCandidates;
          _syncWarOverlay(controller, game);
          // Keep the map drag-select in step with the phase: auto-arm annex
          // mode when the winner's settlement opens, and drop field mode if
          // a war / handoff starts mid-selection. The listener's own
          // setState below repaints — no nested setState needed here.
          _syncDragMode(controller);
          // The "Felder übertragen" multi-select paints its own selection
          // on the map as a white-on-dark outline (the drag mode is none
          // while its pick is armed).
          game.outlineSelection = controller.transferTargetSlot != null
              ? controller.transferSelection
              : const <int>{};
          // Online: the turn went to another player — hand back to the
          // waiting lobby (once; guarded against re-entry). The repaint
          // below still runs: the hand-back may WAIT (see _handBackToLobby)
          // and the screen must not stay frozen on the last frame, which
          // was painted while the submission was still in flight — with the
          // full-screen busy spinner on top (`[FIX 2026-08-13]`).
          _maybeHandBack(controller);
          _syncLivePoll(controller);
          _maybeAutoStartTurn(controller);
          if (mounted) setState(() {});
        });
        _syncLivePoll(controller);
        setState(() {
          _controller = controller;
          _game = game;
        });
        if (startNow) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openTurn(controller, controller.currentSlot);
          });
        }
      },
      onError: (Object e, StackTrace _) {
        // A corrupt save or failed session setup would otherwise leave the
        // screen on the spinner forever.
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('game.loadFailed', {'error': e}))),
        );
        Navigator.of(context).maybePop();
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unlocks?.cancel();
    _rememberZoom();
    _controller?.dispose();
    super.dispose();
  }

  /// Stores the zoom of the seat the map last focused on: at a handoff,
  /// when the screen closes (online: after every turn) and when the app
  /// goes to the background.
  void _rememberZoom() {
    final game = _game;
    final slot = game?.focusedSlot;
    if (game == null || slot == null || !game.isLoaded) return;
    _zoomMemory?.write(slot, game.zoom);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _rememberZoom();
    final foreground =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (foreground == _inForeground) return;
    _inForeground = foreground;
    final controller = _controller;
    if (!foreground) {
      _skipReplay = true;
    } else if (controller != null) {
      _syncLivePoll(controller);
    }
  }

  /// A replay only advances with rendered frames; never let one that stopped
  /// hold back the report that follows it.
  Future<void> _awaitReplay(MapGame game) => game.replayDone.timeout(
    const Duration(seconds: 4),
    onTimeout: game.finishReplay,
  );

  /// Entering mid-war: marks the opponent's latest march without replay.
  void _markWarStepsSeen(GameController controller, MapGame game) {
    final war = controller.state.activeWar;
    _seenStep = war?.stepSeq ?? 0;
    final own = controller.liveWarSlot;
    if (war == null || own == null) return;
    game.showWarSteps([
      for (final s in war.steps)
        if (s.slot != own) s,
    ], animate: false);
  }

  /// Replays the war steps logged since the last notification, before the
  /// map takes over the new positions.
  void _showNewWarSteps(GameController controller, MapGame game) {
    final war = controller.state.activeWar;
    if (war == null) {
      if (_seenStep > 0) game.clearWarSteps();
      _seenStep = 0;
      return;
    }
    // Another war has started since: its log counts from 1 again.
    if (war.stepSeq < _seenStep) _seenStep = 0;
    if (war.stepSeq == _seenStep) return;
    final seen = _seenStep;
    _seenStep = war.stepSeq;
    final own = controller.liveWarSlot;
    bool shown(gc.WarStep s) {
      if (s.seq <= seen) return false;
      // Hot-seat and local games: only the computer moves unseen.
      if (own == null) {
        return !controller.isOnline &&
            !gc.warSideIsHuman(controller.state, war, s.slot);
      }
      // Own units move unseen only when the server moved them.
      return s.slot != own || _fromServer;
    }

    final steps = [
      for (final s in war.steps)
        if (shown(s)) s,
    ];
    if (steps.isEmpty) {
      game.clearWarSteps();
      return;
    }
    final skip = _skipReplay;
    _skipReplay = false;
    game.showWarSteps(
      steps,
      // The own turn waits behind a replay, so it must be short.
      fast:
          !controller.watchingWar ||
          steps.every((s) => !gc.warSideIsHuman(controller.state, war, s.slot)),
      animate: !skip && !MediaQuery.disableAnimationsOf(context),
    );
  }

  /// Keeps the long poll running while this seat's war is fought.
  Future<void> _syncLivePoll(GameController controller) async {
    final live = _live;
    if (live == null || _livePolling) return;
    bool wanted() =>
        mounted &&
        _inForeground &&
        !controller.gameOver &&
        controller.liveWarSlot != null;
    _livePolling = true;
    try {
      await _pollLive(controller, live, wanted);
    } finally {
      _livePolling = false;
    }
  }

  Future<void> _pollLive(
    GameController controller,
    LiveGameSession live,
    bool Function() wanted,
  ) async {
    while (wanted()) {
      // Captured right before the new state replaces the old one: an own
      // action may have changed it while the request was open.
      var wasWatching = false;
      gc.ActiveWar? war;
      int? ownSlot;
      var eventsFrom = 0;
      try {
        final changed = await live.waitForChange(
          accept: () {
            if (!mounted || !_inForeground || controller.busy) return false;
            wasWatching = controller.watchingWar;
            war = controller.state.activeWar;
            ownSlot = controller.liveWarSlot;
            eventsFrom =
                controller.state.prunedEventCount +
                controller.state.events.length;
            return true;
          },
        );
        if (!mounted) return;
        if (_liveOffline) setState(() => _liveOffline = false);
        if (!changed) continue;
        _fromServer = true;
        _holdHandBack = true;
        try {
          controller.stateRefreshed();
          _fromServer = false;
          if (war != null && ownSlot != null && !controller.gameOver) {
            await _afterLiveChange(
              controller,
              war!,
              ownSlot!,
              eventsFrom,
              wasWatching,
            );
          }
        } finally {
          _fromServer = false;
          _holdHandBack = false;
        }
        if (mounted) _maybeHandBack(controller);
      } on ApiError catch (e) {
        if (!mounted) return;
        // The seat or the match is gone: nothing left to watch.
        if (e.statusCode == 403 || e.statusCode == 404) {
          await _handBackToLobby();
          break;
        }
        setState(() => _liveOffline = true);
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }
  }

  /// Tells the watching player what the new state means for them.
  Future<void> _afterLiveChange(
    GameController controller,
    gc.ActiveWar before,
    int ownSlot,
    int eventsFrom,
    bool wasWatching,
  ) async {
    final state = controller.state;
    final from = (eventsFrom - state.prunedEventCount).clamp(
      0,
      state.events.length,
    );
    final news = roundReportEvents(before, state.events.skip(from));
    final slot = controller.currentSlot;
    final now = state.activeWar;
    // The same update may already carry the next war.
    final ended =
        now == null ||
        now.attackerSlot != before.attackerSlot ||
        now.defenderSlot != before.defenderSlot ||
        now.round < before.round;
    if (ended) {
      // The war's tally first, also when the own turn comes back with it:
      // the turn start alone only had one recap line for the war's end.
      await showWarReport(
        context,
        news,
        viewerSlot: ownSlot,
        state: controller.visibleState,
      );
      if (mounted && !controller.awaitingRemote) controller.beginOnlineTurn();
      return;
    }
    final battles = [
      for (final e in news)
        if (e.type == 'battle') e,
    ];
    if (!wasWatching || controller.watchingWar) {
      if (battles.isNotEmpty) _toast(_liveBattleText(battles, slot));
      return;
    }
    // Watching ended without a turn (the computer took over this side).
    if (controller.awaitingRemote) return;
    HapticFeedback.mediumImpact();
    _toast(tr('onlineYourTurn'));
    await _maybeShowWarAlert(controller, slot);
    if (!mounted) return;
    // The live toasts only named battles: the report also lists the
    // plunders, own losses and the opponent's marches of the half-round.
    final war = controller.state.activeWar;
    if (war != null && war.phase == gc.WarPhase.rounds) {
      await showWarReport(
        context,
        [
          ...roundReportEvents(war, controller.recapFor(ownSlot)),
          ...opponentMoveEvents(controller.visibleState, ownSlot),
        ],
        viewerSlot: ownSlot,
        state: controller.visibleState,
        title: tr('war.roundReportTitle'),
      );
      if (!mounted) return;
    }
    // Shown now; a later turn-start report must not repeat it.
    controller.markRecapSeen(ownSlot);
    if (slot != ownSlot) controller.markRecapSeen(slot);
    await promptDecisionsFor(context, controller, slot);
  }

  String _liveBattleText(List<gc.GameEvent> battles, int slot) {
    var own = 0, enemy = 0;
    for (final e in battles) {
      final attacker = e.payload['attackerLosses'] as int? ?? 0;
      final defender = e.payload['defenderLosses'] as int? ?? 0;
      own += e.slot == slot ? attacker : defender;
      enemy += e.slot == slot ? defender : attacker;
    }
    return tr('war.liveBattle', {
      'place': tileLocation(
        _controller!.visibleState,
        battles.last.payload['x'] as int,
        battles.last.payload['y'] as int,
      ),
      'own': own,
      'enemy': enemy,
    });
  }

  /// The previous player's notices must not greet the next one: clears
  /// the toast stack the moment the handoff blocker goes up.
  void _clearToastsOnHandoff(GameController controller) {
    final pending = controller.handoffPending;
    if (pending && !_handoffWasPending) clearGameToasts();
    _handoffWasPending = pending;
  }

  /// Achievement notices that came in while the turn ended (see the
  /// `_unlocks` listener); shown once the next turn has started.
  final List<String> _heldUnlocks = [];

  void _flushHeldUnlocks(GameController controller) {
    if (_heldUnlocks.isEmpty || controller.busy || controller.handoffPending) {
      return;
    }
    final held = List.of(_heldUnlocks);
    _heldUnlocks.clear();
    held.forEach(_toast);
  }

  bool _autoStartScheduled = false;

  /// Local game with a single human: the handoff blocker would only cost a
  /// tap ("Zug beginnen" with nobody to hand the device to), so the turn
  /// opens by itself once the other realms have moved.
  void _maybeAutoStartTurn(GameController controller) {
    if (_autoStartScheduled ||
        controller.isOnline ||
        widget.tutorial ||
        controller.humanCount > 1 ||
        !controller.handoffPending ||
        controller.gameOver ||
        controller.busy) {
      return;
    }
    _autoStartScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _autoStartScheduled = false;
      if (!mounted ||
          !controller.handoffPending ||
          controller.gameOver ||
          controller.busy) {
        return;
      }
      await _startTurn(controller);
    });
  }

  /// "Zug beginnen": lifts the blocker, focuses the map on the seat (at
  /// the zoom it left the map at) and opens the turn's report.
  Future<void> _startTurn(GameController controller) async {
    // A second tap before the blocker is gone opened the turn's report and
    // decisions twice.
    if (!controller.handoffPending) return;
    final slot = controller.handoffToSlot;
    controller.confirmHandoff();
    final game = _game;
    if (game != null) {
      _rememberZoom();
      game.focusOnRealm(slot, zoom: _zoomMemory?.read(slot));
    }
    await _openTurn(controller, slot);
  }

  void _maybeHandBack(GameController controller) {
    if (controller.isOnline &&
        controller.awaitingRemote &&
        !controller.gameOver &&
        !controller.watchingWar &&
        !_holdHandBack &&
        !_poppedForRemote) {
      _poppedForRemote = true;
      _handBackToLobby();
    }
  }

  /// Online: leaves the play screen once the turn has moved on to another
  /// player, returning to the match view.
  ///
  /// `[FIX 2026-08-13, user report]` It waits until this screen is the
  /// topmost route again. The turn regularly changes hands while a DIALOG
  /// is still open on top of it — the attacker's war-plan prompt is the
  /// reported case: answering it (live + war times) makes the DEFENDER the
  /// awaited seat, and the "Kriegsbeginn" confirmation appears right after.
  /// `Navigator.maybePop` then either closed that dialog instead of this
  /// screen, or — when the dialog was pushed while it was still resolving —
  /// silently dropped the pop ("something happened in the meantime"). The
  /// player was left on a dead map behind the action spinner, with the
  /// one-shot guard already spent.
  ///
  /// So it only ever pops while this screen is the top-most route (never a
  /// dialog above it) and retries until the route has left the navigator —
  /// `isActive` turns false the moment the pop goes through, which also
  /// ends the loop while the exit animation still runs.
  ///
  /// Bounded ([_handBackAttempts] × 200 ms ≈ a minute): a pop that can never
  /// succeed — this screen sitting at the bottom of the navigator, a route
  /// that refuses to pop — must not leave a timer re-firing every 200 ms for
  /// the rest of the session. The screen then simply stays put; the player
  /// can leave it by hand.
  Future<void> _handBackToLobby() async {
    // Reading messages may take long and must not use up the attempts.
    for (
      var attempt = 0;
      attempt < _handBackAttempts;
      attempt += _messagesOpen ? 0 : 1
    ) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return; // gone already
      if (route.isCurrent) {
        await Navigator.of(context).maybePop();
        if (!route.isActive) return; // popped
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  Future<void> _onTileTap(GameController controller, int x, int y) async {
    if (controller.handoffPending || controller.gameOver) return;
    // An active tile pick (seat relocation, troop stationing) consumes the
    // tap FIRST — even over field mode, which would otherwise exit the
    // mode and swallow the pick's tap.
    if (await controller.resolveTilePick(x, y)) return;
    if (controller.watchingWar) return;
    // Build mode: every tap places the chosen field (one tap per field
    // instead of tile sheet + entry); a tile that cannot take it says why.
    if (controller.buildMode != null) {
      try {
        await controller.buildHere(x, y);
      } on gc.ActionException catch (e) {
        _toast(e.message);
      }
      return;
    }
    // Any other tap ends the "place more" offer of the last field.
    if (controller.buildOffer != null) controller.endBuildMode();
    _game?.finishReplay();
    // Field-cultivation mode: any tap leaves the selection mode — the box
    // is sized by dragging, confirmed via the sheet that opens on release.
    // (Annex mode taps flow through to the war handler below.)
    if (_dragMode == _DragMode.field) {
      _exitFieldMode(controller);
      return;
    }
    final war = controller.state.activeWar;
    // War ROUNDS / settlement: taps drive the duel (select army, march…).
    if (war != null && war.phase != gc.WarPhase.preparation) {
      await _onWarTileTap(controller, x, y);
      return;
    }
    // War PREPARATION window: tapping an own army selects it, so its stance
    // can be set right from the map, mirroring the WarPanel unit chips. The
    // tap after the stack's last army opens the normal tile sheet, like a
    // tap on any other tile — the turn continues.
    if (controller.selectPrepTroopAt(x, y)) return;
    if (mounted) {
      await showTileActionSheet(context, controller, x, y, mapGame: _game);
    }
  }

  void _toast(String message) {
    // Callers await war submissions first — online the listener may have
    // popped this screen in the meantime.
    if (!mounted) return;
    showGameToast(context, message);
  }

  /// Commits every selected tile to the transfer target, one engine action
  /// per tile (the engine's `TransferTile` is single-tile), ordered by
  /// `orderTileGifts` so a chain goes out from the recipient's border.
  /// Stops on the first rejection; the selection ends either way.
  Future<void> _confirmTransferTiles(GameController controller) async {
    final target = controller.transferTargetSlot;
    final slot = controller.currentSlot;
    if (target == null || target == slot) return;
    final selection = controller.transferSelection.toList(growable: false);
    if (selection.isEmpty) return;
    // Giving land away cannot be taken back once the turn ends: a final
    // confirmation with what goes where (design review 07/08–11).
    final sure = await confirmAction(
      context,
      title: tr('menus.transferTiles'),
      body: tr('ux.transferTilesBody'),
      summary: tr('ux.transferTilesSummary', {
        'n': selection.length,
        'realm': realmName(target),
      }),
      confirmLabel: tr('ux.transferTilesCount', {'n': selection.length}),
      destructive: true,
    );
    if (!sure || !mounted) return;
    final map = controller.state.map;
    final order = gc.orderTileGifts(controller.state, target, selection);
    for (final idx in order.ordered) {
      final x = idx % map.width;
      final y = idx ~/ map.width;
      try {
        await controller.applyUndoable(
          gc.TransferTile(slot: slot, targetSlot: target, x: x, y: y),
        );
      } on gc.ActionException catch (e) {
        _toast(e.message);
        controller.cancelTransferSelection();
        return;
      }
    }
    // Tiles cut off from the recipient (a chain link was deselected).
    if (order.unreachable.isNotEmpty) {
      _toast(gc.coreMessage('tileNotBorderingTarget'));
    }
    controller.cancelTransferSelection();
  }

  /// Ends the turn with feedback on failure: online the submission can be
  /// rejected (turn already advanced, outdated build) or fail on transport
  /// — without a toast the button looks like a no-op while the turn
  /// silently stays open.
  Future<void> _endTurn(GameController controller) async {
    if (!await _confirmUnusedMoves(controller)) return;
    try {
      await controller.endTurn();
    } on gc.ActionException catch (e) {
      _toast(e.message);
    }
  }

  /// Asks before throwing away build moves: unspent Zuege expire with the
  /// round, and ending the turn on a full build budget is almost always a
  /// mis-tap (user report). Returns true when the turn may end.
  Future<bool> _confirmUnusedMoves(GameController controller) async {
    final left = controller.currentRealm.movementPoints;
    if (left < 1 || controller.skipUnusedMovesQuestion) return true;
    var dontAsk = false;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => ConfirmDialog(
          title: tr('game.movesLeftQuestion'),
          body: tr(left == 1 ? 'game.movesLeftOne' : 'game.movesLeftMany', {
            'moves': left,
          }),
          cancelLabel: tr('game.movesLeftBuild'),
          confirmLabel: tr('endTurn'),
          extra: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: dontAsk,
            onChanged: (v) => setLocal(() => dontAsk = v ?? false),
            title: Text(tr('ux.dontAskAgain')),
          ),
        ),
      ),
    );
    if (go == true && dontAsk) controller.skipUnusedMovesQuestion = true;
    return go == true;
  }

  // --- Map box select (field cultivation + war annexation) -----------

  /// Points the map's shared box-select at the active mode's selection set
  /// and highlight color. Called on enter/exit and on every phase change
  /// ([_syncDragMode]).
  void _applyDragMode(GameController controller) {
    final game = _game;
    if (game == null) return;
    switch (_dragMode) {
      case _DragMode.none:
        game.clearBox();
        game.dragSelection = const <int>{};
      case _DragMode.field:
        game.dragSelection = _selectedFields;
        game.dragSelectColor = 0xFF4CAF50; // green
      case _DragMode.annex:
        game.dragSelection = controller.settlementSelection;
        game.dragSelectColor = 0xFFEF6C00; // amber
      case _DragMode.transfer:
        // No translucent fill — the transfer selection renders as the white
        // dashed contour (MapGame.outlineSelection). The box frame stays
        // visible while dragging (the anchor lives until the gesture ends).
        game.dragSelection = const <int>{};
    }
  }

  /// Keeps [_dragMode] consistent with the game phase: arms annex mode while
  /// the winner's settlement is open, and drops field mode when a war,
  /// handoff or off-turn view takes over. Never called with a nested
  /// setState — the controller listener repaints after it.
  void _syncDragMode(GameController controller) {
    final war = controller.state.activeWar;
    final settling =
        war != null &&
        war.phase == gc.WarPhase.settlement &&
        war.winnerSlot == controller.warHumanSlot &&
        !controller.handoffPending &&
        !controller.readOnly;
    if (settling) {
      if (_dragMode != _DragMode.annex) {
        _dragMode = _DragMode.annex;
        // Clear directly (not via the notifying setter): _syncDragMode runs
        // inside the controller listener, and re-notifying would recurse.
        controller.settlementSelection.clear();
        _game?.clearBox();
      } else {
        // A committed annex turned the anchor tile into own land: the box
        // has served its purpose — drop the dashed frame. (While dragging,
        // the anchor always stays enemy-owned, so this never fires then.)
        final anchor = _game?.boxAnchor;
        if (anchor != null &&
            !_annexSelectable(controller, anchor.$1, anchor.$2)) {
          _game?.clearBox();
          controller.settlementSelection.clear();
        }
      }
    } else if (_dragMode == _DragMode.annex) {
      _dragMode = _DragMode.none;
      controller.settlementSelection.clear();
    } else if (_dragMode == _DragMode.transfer &&
        controller.transferTargetSlot == null) {
      _dragMode = _DragMode.none;
    } else if (_dragMode == _DragMode.field && !_canFieldMode(controller)) {
      _dragMode = _DragMode.none;
      _selectedFields.clear();
    }
    _applyDragMode(controller);
  }

  /// Long-press on a map tile: anchors a selection box there — an enemy
  /// tile during the winner's open settlement (annex mode, already armed
  /// by phase), or ANY tile on the peacetime turn (enters field mode; the
  /// box selects only buildable tiles, so an anchor far from the realm
  /// simply starts empty and is dropped on release if it stays that way).
  /// Returns whether the press was consumed; the map layer then swallows
  /// the accompanying tap so no tile sheet opens on release. A later
  /// long-press re-anchors a fresh box.
  bool _onLongPressTile(GameController controller, int x, int y) {
    final game = _game;
    if (game == null || controller.handoffPending || controller.gameOver) {
      return false;
    }
    if (_dragMode == _DragMode.annex) {
      if (!_annexSelectable(controller, x, y)) return false;
    } else if (controller.transferTargetSlot != null && !widget.tutorial) {
      // Transfer multi-select: long-press anchors a box that drag-selects
      // transferable own tiles (the pick stays armed for the banner).
      if (_dragMode != _DragMode.transfer) {
        _dragMode = _DragMode.transfer;
        _applyDragMode(controller);
      }
    } else if (_canFieldMode(controller) && !widget.tutorial) {
      if (_dragMode != _DragMode.field) {
        controller.cancelTilePick();
        _dragMode = _DragMode.field;
        _applyDragMode(controller);
      }
    } else {
      return false;
    }
    HapticFeedback.selectionClick();
    game.boxAnchor = (x, y);
    game.boxCorner = null;
    _reselectBox(controller);
    return true;
  }

  /// Box drag: the finger moved to ([x],[y]) — resize the box to it and
  /// reselect the eligible tiles inside.
  void _onBoxDrag(GameController controller, int x, int y) {
    final game = _game;
    if (game == null || game.boxAnchor == null) return;
    if (game.boxCorner == (x, y)) return;
    game.boxCorner = (x, y);
    _reselectBox(controller);
  }

  /// Recomputes the active selection as every eligible tile inside the
  /// anchor..corner box. Field mode owns [_selectedFields]; transfer and
  /// annex mode write the controller's transfer/settlement selection
  /// (one notify per resize).
  void _reselectBox(GameController controller) {
    final game = _game;
    final anchor = game?.boxAnchor;
    if (game == null || anchor == null) return;
    final corner = game.boxCorner ?? anchor;
    final map = controller.visibleState.map;
    final x0 = math.min(anchor.$1, corner.$1);
    final x1 = math.max(anchor.$1, corner.$1);
    final y0 = math.min(anchor.$2, corner.$2);
    final y1 = math.max(anchor.$2, corner.$2);
    final picked = <int>{};
    if (_dragMode == _DragMode.field) {
      picked.addAll(_fieldTilesInBox(controller, x0, y0, x1, y1));
      setState(
        () => _selectedFields
          ..clear()
          ..addAll(picked),
      );
      return;
    }
    if (_dragMode == _DragMode.transfer) {
      final target = controller.transferTargetSlot;
      final candidates = <int>[];
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          if (_transferSelectable(controller, x, y)) {
            candidates.add(map.index(x, y));
          }
        }
      }
      if (target != null) {
        // Only the chain reachable from the recipient's border, nearest
        // first, up to the per-turn limit (engine gates, mirrored).
        final left = gc.tileGivesLeft(
          controller.visibleState.realm(controller.currentSlot),
        );
        picked.addAll(
          gc
              .orderTileGifts(controller.visibleState, target, candidates)
              .ordered
              .take(left),
        );
      }
      controller.setTransferSelection(picked);
      return;
    }
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (_annexSelectable(controller, x, y)) picked.add(map.index(x, y));
      }
    }
    controller.setSettlementSelection(picked);
  }

  /// Field tiles selectable inside a box: empty land the realm owns, plus
  /// unowned empty land CONNECTED to its territory — directly bordering,
  /// or through a chain of other selected tiles (the engine claims each
  /// built border tile, which lets the next one behind it build too, see
  /// `planFieldCultivation`). Without the chain wave a box dragged into
  /// free land would only ever offer the first border row.
  Set<int> _fieldTilesInBox(
    GameController controller,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    final map = controller.visibleState.map;
    final slot = controller.currentSlot;
    final candidates = <int>{};
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final owner = map.ownerAt(x, y);
        // Classic: only owned land can be built on.
        if ((owner == slot ||
                (owner == gc.World.niemand &&
                    !controller.visibleState.isClassic)) &&
            gc.Terrain.isLand(map.terrainAt(x, y)) &&
            map.buildingAt(x, y) == gc.Building.none) {
          candidates.add(map.index(x, y));
        }
      }
    }
    // Wave: own tiles and border-touching unowned tiles seed; each picked
    // tile carries the selection to its candidate neighbors.
    final picked = <int>{};
    final queue = <int>[];
    for (final i in candidates) {
      final x = i % map.width;
      final y = i ~/ map.width;
      if (map.ownerAt(x, y) == slot || map.bordersSlot(x, y, slot)) {
        picked.add(i);
        queue.add(i);
      }
    }
    for (var head = 0; head < queue.length; head++) {
      final i = queue[head];
      for (final (nx, ny) in map.neighborsOf(i % map.width, i ~/ map.width)) {
        final ni = map.index(nx, ny);
        if (candidates.contains(ni) && picked.add(ni)) queue.add(ni);
      }
    }
    return picked;
  }

  /// Whether ([x],[y]) may be drag-selected for transfer: an own tile that
  /// is not the capital and carries no troops or ships — the exact gates of
  /// the engine's `TransferTile` action (and of the tap pick).
  bool _transferSelectable(GameController controller, int x, int y) {
    final map = controller.visibleState.map;
    final slot = controller.currentSlot;
    if (map.ownerAt(x, y) != slot) return false;
    final realm = controller.visibleState.realm(slot);
    if (x == realm.capitalX && y == realm.capitalY) return false;
    if (realm.troops.any((t) => t.x == x && t.y == y)) return false;
    if (realm.ships.any((s) => s.x == x && s.y == y)) return false;
    return true;
  }

  /// Whether the field-cultivation drag-select may run right now: only on
  /// the seated player's own peacetime turn, never during a war, handoff,
  /// tile pick, off-turn view or after the game ended.
  bool _canFieldMode(GameController controller) =>
      controller.state.activeWar == null &&
      !controller.warPauseActive &&
      !controller.handoffPending &&
      !controller.gameOver &&
      !controller.tilePickActive &&
      !controller.readOnly;

  /// Finger lifted off the box gesture: field mode opens the batch-build
  /// sheet (the same bottom sheet as a single-tile tap) over the live
  /// selection. Building leaves the mode; dismissing keeps the selection —
  /// drag again to resize, or tap anywhere to cancel. A box that reaches
  /// no buildable tile (started and released away from the realm) is
  /// simply dropped. Annex mode confirms via the war panel instead, so
  /// the lift does nothing there.
  Future<void> _onBoxSelectDone(GameController controller) async {
    if (_dragMode == _DragMode.transfer) {
      // Drop the dashed frame; the white contour stays on the selection and
      // the banner's "Felder übertragen" commits it.
      _game?.clearBox();
      return;
    }
    if (_dragMode != _DragMode.field) return;
    if (_selectedFields.isEmpty) {
      _exitFieldMode(controller);
      return;
    }
    if (!mounted) return;
    final built = await showFieldBatchSheet(
      context,
      controller,
      _selectedFields,
    );
    if (built) _exitFieldMode(controller);
  }

  void _exitFieldMode(GameController controller) {
    _selectedFields.clear();
    _dragMode = _DragMode.none;
    setState(() => _applyDragMode(controller));
  }

  /// Whether ([x],[y]) is an enemy tile the winner may drag-select to annex:
  /// a tile still owned by the war's loser. Adjacency to the winner's border
  /// and affordability are resolved later, per confirm — an unreachable or
  /// unaffordable selected tile is simply left with the loser.
  bool _annexSelectable(GameController controller, int x, int y) {
    final war = controller.state.activeWar;
    if (war == null || war.phase != gc.WarPhase.settlement) return false;
    final winner = war.winnerSlot;
    if (winner == null) return false;
    final map = controller.state.map;
    if (!map.inBounds(x, y)) return false;
    return map.ownerAt(x, y) == war.opponentOf(winner);
  }

  /// Mirrors the war state into the map overlay: pulsing ring on the
  /// selected unit — during the rounds AND the preparation window (where
  /// units are selected via their chips to set the stance per troop).
  void _syncWarOverlay(GameController controller, MapGame game) {
    final war = controller.state.activeWar;
    final slot = war?.phase == gc.WarPhase.preparation
        ? controller.warPrepSlot
        : controller.warHumanSlot;
    if (war == null ||
        slot == null ||
        controller.watchingWar ||
        (war.phase != gc.WarPhase.rounds &&
            war.phase != gc.WarPhase.preparation)) {
      game.selectedTile = null;
      return;
    }
    final selected = controller.selectedWarUnit;
    final troops = controller.state.realm(slot).troops;
    game.selectedTile = selected != null && selected < troops.length
        ? (troops[selected].x, troops[selected].y)
        : null;
  }

  /// War-mode taps: tap an own army to select it (tap again to deselect),
  /// then tap any tile to march toward it. An enemy army is attacked in two
  /// taps (design 2026-12-04, M04): the first marks it on the map and
  /// previews the attack in the war panel, the second tap on the same tile
  /// (or the panel's "Angreifen") attacks; a tap elsewhere drops the
  /// preview. Holding the enemy Königssitz until the round ends wins the
  /// war. Battle results are shown as popups.
  Future<void> _onWarTileTap(GameController controller, int x, int y) async {
    final war = controller.state.activeWar!;
    final slot = controller.warHumanSlot;
    if (slot == null) return;

    if (war.phase == gc.WarPhase.settlement) {
      if (war.winnerSlot != slot) return;
      // Tap toggles a tile in/out of the claim; a tile that cannot join
      // says why (design 2026-12-04, M06).
      final reason = warSettlementTap(controller, x, y);
      if (reason != null) _toast(reason);
      return;
    }

    final preview = WarAttackPreview.of(controller);
    _game?.attackTargetTile ??= () => preview.tile;
    final realm = controller.state.realm(slot);
    final tappedUnit = realm.troops.indexWhere((t) => t.x == x && t.y == y);
    final selected = controller.selectedWarUnit;
    if (tappedUnit >= 0) {
      preview.clear();
      // Another own army tapped while one is selected: joining it is a
      // march like any other, so offer it next to switching the selection.
      if (selected != null &&
          canJoinWarUnit(controller.state, slot, selected, x, y) &&
          await _askJoin(realm.troops[tappedUnit]) == true) {
        await _marchToward(controller, slot, selected, x, y);
        return;
      }
      controller.selectWarUnit(tappedUnit == selected ? null : tappedUnit);
      return;
    }
    final enemyHere = enemyArmyAt(controller.visibleState, slot, x, y);
    if (selected == null || selected >= realm.troops.length) {
      _toast(
        enemyHere
            ? tr('game.selectTroopFirstEnemy')
            : tr('game.selectTroopFirst'),
      );
      return;
    }
    final shown = preview.value;
    if (shown != null) {
      // Second tap on the previewed army attacks; anywhere else only drops
      // the preview, so a stray tap never sends the unit off.
      if ((shown.x, shown.y) == (x, y)) {
        await preview.attack();
      } else {
        preview.clear();
      }
      return;
    }
    if (enemyHere) {
      HapticFeedback.selectionClick();
      preview.show(
        WarAttackTarget(
          slot: slot,
          unitIndex: selected,
          unitId: realm.troops[selected].id,
          x: x,
          y: y,
          attack: () => _marchToward(controller, slot, selected, x, y),
        ),
      );
      return;
    }
    await _marchToward(controller, slot, selected, x, y);
  }

  /// "Hierhin ziehen" (true) or "Diese auswählen" (false); null when the
  /// dialog was dismissed.
  Future<bool?> _askJoin(gc.Troop target) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('war.ownTroopTitle', {'unit': target.name})),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('war.selectThis')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr('war.mergeHere')),
        ),
      ],
    ),
  );

  /// Marches the selected unit toward (tx, ty): ONE engine `WarMarch`
  /// walks the whole order — shortest passable route, as far as the round's
  /// Züge reach, around enemy stacks it was not sent to fight, and by ship
  /// through a harbor when the sea is the faster way (`marchWarUnit`).
  ///
  /// `[2026-08-24]` The routing used to be split: the engine walked the
  /// land while the CLIENT decided the sea legs, so the AI — which cannot
  /// run client code — never used a harbor at all. Both sides now share
  /// the engine's planner, and the tap simply forwards the order.
  Future<void> _marchToward(
    GameController controller,
    int slot,
    int unitIndex,
    int tx,
    int ty,
  ) async {
    final report = <gc.GameEvent>[];
    try {
      final result = await controller.applyWarAction(
        gc.WarMarch(slot: slot, unitIndex: unitIndex, x: tx, y: ty),
      );
      report.addAll(result.events);
    } on gc.ActionException catch (e) {
      // Only a march that could not move AT ALL throws; one that ran out
      // of Züge part-way keeps the ground it won and reports nothing.
      _toast(e.message);
    }

    // The march may have ended with the unit destroyed — drop a stale
    // selection so the ring never marks a different unit.
    final troops = controller.state.realm(slot).troops;
    if (unitIndex >= troops.length) controller.selectWarUnit(null);

    if (!mounted) return;
    await showWarReport(
      context,
      report,
      viewerSlot: slot,
      state: controller.visibleState,
    );
    // A capital capture ends the war mid-march: resume the paused AI turn.
    if (controller.state.activeWar == null) {
      await controller.resumeAfterWar();
      // Coercion choices from a capture come immediately.
      if (mounted) await promptDecisionsFor(context, controller, slot);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final game = _game;
    if (controller == null || game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // The full-screen blockers (busy, handoff, victory) live OUTSIDE the
    // SafeArea: inside it they leave the system-inset strips (status bar,
    // gesture nav) uncovered, and the map shines through there — a hot-seat
    // handoff must hide the predecessor's screen completely.
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: GameWidget(game: game)),
                      // One bar across the top (design 2026-12-04): the HUD
                      // (realm, year and vitals in a Wrap, so narrow phones
                      // or large text push the values onto a second line),
                      // during a war the war bar with the same menu, and
                      // while a tile pick is active the target-mode bar
                      // (design review M07). The warn line hangs below.
                      // Edge to edge and opaque; the map scrolls until its
                      // first row lies below it ([MapGame.topInset]).
                      if (!controller.handoffPending && !controller.gameOver)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: HeightReporter(
                            onHeight: (height) => game.topInset = height,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (controller.tilePickActive)
                                  TargetModeBar(
                                    instruction: _pickInstruction(controller),
                                    onCancel: !controller.tilePickCancellable
                                        ? null
                                        : controller.transferTargetSlot != null
                                        ? controller.cancelTransferSelection
                                        : controller.cancelTilePick,
                                  )
                                else if (controller.state.activeWar == null)
                                  _hud(controller)
                                else
                                  WarBar(
                                    controller: controller,
                                    offline: _liveOffline,
                                    leading: _hudMenu(controller),
                                  ),
                                if (controller.state.activeWar == null &&
                                    !controller.tilePickActive)
                                  _warnLine(controller),
                              ],
                            ),
                          ),
                        ),
                      if (!controller.handoffPending && !controller.gameOver)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: ValueListenableBuilder(
                            valueListenable: game.unseenMarch,
                            builder: (context, tile, _) => tile == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: FilledButton.tonalIcon(
                                      onPressed: () =>
                                          game.focusOnTile(tile.$1, tile.$2),
                                      icon: Transform.rotate(
                                        angle: game.directionTo(
                                          tile.$1,
                                          tile.$2,
                                        ),
                                        child: const Icon(Icons.arrow_forward),
                                      ),
                                      label: Text(tr('war.showMove')),
                                    ),
                                  ),
                          ),
                        ),
                      // Bottom: notices and the floating undo / messages /
                      // "place more" buttons (design review M01; a full-
                      // width SnackBar covered the menu, user report
                      // 2026-12-04), and under them the tutorial card, so
                      // the card never hides the undo button. The card is
                      // kept in the tree (just hidden) during handoffs so
                      // the step survives; keyed, so siblings appearing
                      // above never recreate it and reset the progress.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                child: _floatingControls(controller),
                              ),
                            ),
                            if (widget.tutorial)
                              Visibility(
                                key: const ValueKey('tutorial-overlay'),
                                visible:
                                    !controller.handoffPending &&
                                    !controller.gameOver,
                                maintainState: true,
                                child: TutorialOverlay(
                                  controller: controller,
                                  // Finishing and quitting leave the practice
                                  // game (ephemeral, never saved).
                                  onFinish: () => Navigator.of(context).pop(),
                                  onQuit: () => Navigator.of(context).pop(),
                                  onStartOwnGame: _startOwnGameAfterTutorial,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // War controls docked above the status row: full width,
                // an extension of the bottom menu block instead of an
                // overlay hiding the map.
                if (controller.state.activeWar != null &&
                    !controller.handoffPending)
                  WarPanel(controller: controller, offline: _liveOffline),
                // The dock (design review M01): one bar with the menus and
                // "Runde beenden"; during a multi-tile pick its confirm
                // bar, in build mode the build bar. Hidden (not greyed)
                // while a single-tile pick runs.
                if (!controller.handoffPending &&
                    !controller.gameOver &&
                    controller.state.activeWar == null)
                  if (controller.tilePickActive)
                    if (controller.transferTargetSlot != null)
                      TargetConfirmBar(
                        label: controller.transferSelection.isEmpty
                            ? tr('ux.pickTilesFirst')
                            : tr('ux.transferTilesCount', {
                                'n': controller.transferSelection.length,
                              }),
                        onConfirm: controller.transferSelection.isEmpty
                            ? null
                            : () => _confirmTransferTiles(controller),
                        onCancel: controller.cancelTransferSelection,
                      )
                    else
                      const SizedBox.shrink()
                  else if (controller.buildMode case final building?)
                    _buildModeBar(controller, building)
                  else
                    _actionBar(controller),
              ],
            ),
          ),
          if (controller.busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      // Ending the turn lets every other realm move, which
                      // takes a moment: say so instead of a bare spinner.
                      if (controller.advancing) ...[
                        const SizedBox(height: 16),
                        Text(
                          tr('ux.othersMoving'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (controller.handoffPending && !controller.gameOver)
            // BlockSemantics: the blocker hides the predecessor's turn only
            // visually — without it a screen reader still reads the HUD
            // and menus underneath.
            Positioned.fill(child: BlockSemantics(child: _handoff(controller))),
          if (controller.gameOver) Positioned.fill(child: _victory(controller)),
        ],
      ),
    );
  }

  /// The target-mode bar's text: the pick's hint, with the running count
  /// for the "Felder übertragen" multi-select.
  String _pickInstruction(GameController controller) {
    final hint = controller.tilePickHint ?? '';
    final selected = controller.transferSelection.length;
    return controller.transferTargetSlot != null && selected > 0
        ? tr('menus.transferTileHintCount', {'hint': hint, 'n': selected})
        : hint;
  }

  /// The warn line under the HUD: the most severe warning, "+n" for the
  /// rest, the whole line opens the sheet with every warning.
  Widget _warnLine(GameController controller) {
    if (controller.readOnly) return const SizedBox.shrink();
    final warnings = warningsFor(controller.state, controller.currentSlot);
    if (warnings.isEmpty) return const SizedBox.shrink();
    return WarnLine(
      warning: warnings.first,
      more: warnings.skip(1).toList(),
      onFix: (fix) {
        if (fix == WarnFix.commerce) showCommerceMenu(context, controller);
      },
    );
  }

  /// Notices plus the floating buttons above the dock: messages (online),
  /// undo — only while there is something to take back, or greyed with
  /// its reason after an irreversible action — and the offer to place
  /// more of the field just built (build mode).
  Widget _floatingControls(GameController controller) {
    final pk = context.pk;
    final hidden = controller.handoffPending || controller.gameOver;
    // During a war the war panel's action row carries its own undo.
    final showUndo =
        controller.supportsUndo &&
        !controller.readOnly &&
        controller.state.activeWar == null &&
        (controller.canUndo || controller.undoBlocked);
    final offer = controller.buildOffer;
    // Wood plate so the buttons read as buttons on any map background.
    Widget plate(Widget child) => Material(
      color: pk.eiche,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: pk.fuge),
      ),
      child: child,
    );
    final buttons = <Widget>[
      if (_online case final online?)
        plate(
          MessageButton(
            api: online.api,
            matchId: online.matchId,
            playerId: online.playerId,
            onOpenChanged: (open) => _messagesOpen = open,
          ),
        ),
      if (showUndo)
        plate(
          IconButton(
            onPressed: controller.canUndo
                // The notice of the action taken back would be stale.
                ? () {
                    clearGameToasts();
                    controller.undo();
                  }
                : () => _toast(controller.undoUnavailableReason),
            icon: const Icon(Icons.undo),
            color: controller.canUndo ? pk.leinen : pk.leinenSchwach,
            tooltip: controller.canUndo
                ? tr('undo')
                : controller.undoUnavailableReason,
          ),
        ),
      if (offer != null && !controller.tilePickActive)
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: pk.eiche,
            foregroundColor: pk.messing,
            side: BorderSide(color: pk.messingDunkel),
          ),
          onPressed: controller.startBuildMode,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: Text(
            tr('ux.buildMore', {'building': buildingName(offer)}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ToastStack(),
        if (!hidden && buttons.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: buttons),
        ],
      ],
    );
  }

  /// Build mode's bar in place of the dock: which field, the moves left,
  /// "Fertig".
  Widget _buildModeBar(GameController controller, int building) {
    final pk = context.pk;
    return Material(
      color: pk.eiche,
      shape: Border(top: BorderSide(color: pk.messing, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.add_location_alt_outlined, color: pk.messing),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('ux.buildModeTitle', {
                      'building': buildingName(building),
                    }),
                    style: Theme.of(context).textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    tr('ux.buildModeHint', {
                      'n': controller.currentRealm.movementPoints,
                    }),
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: controller.endBuildMode,
              child: Text(tr('ux.done')),
            ),
          ],
        ),
      ),
    );
  }

  /// The HUD bar over the map's top edge: menu, the realm's shield, name
  /// and year, then treasury, moves and popularity as icon + number (the
  /// words go to screen readers only).
  ///
  /// The name block centers the map on the royal seat ("zu mir", UX test
  /// 2026-12); the values open "Mein Reich", where every value is listed.
  Widget _hud(GameController controller) {
    final pk = context.pk;
    final realm = controller.currentRealm;
    final lowPopularity = realm.popularity < 30;

    Widget value(Widget icon, String text, String semantics, {Color? color}) =>
        Semantics(
          label: semantics,
          excludeSemantics: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: pk.fuge)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTheme.merge(
                  data: IconThemeData(size: 17, color: color ?? pk.leinenMatt),
                  child: icon,
                ),
                const SizedBox(width: 5),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFeatures: pkTabular,
                    color: color ?? pk.leinen,
                  ),
                ),
              ],
            ),
          ),
        );

    final identity = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => _game?.centerOnTile(realm.capitalX, realm.capitalY),
      child: Semantics(
        hint: tr('game.centerOnSeat'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 10, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RealmShield.of(controller.currentSlot, state: controller.state),
              const SizedBox(width: 7),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Long names ("Brandenburg") shrink a little so the
                    // values stay on the same row.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        realmName(controller.currentSlot),
                        maxLines: 1,
                        style: pkTitle(19, color: pk.leinen),
                      ),
                    ),
                    Text(
                      tr('game.anno', {'year': controller.state.year}),
                      style: TextStyle(fontSize: 13, color: pk.leinenMatt),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final values = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => showInfoMenu(context, controller),
      child: Semantics(
        button: true,
        hint: tr('game.hudOpenRealm'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            value(
              // Circled "T" for Taler, as on the coins.
              Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: pk.leinenMatt, width: 1.5),
                ),
                child: Text(
                  'T',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: pk.leinenMatt,
                  ),
                ),
              ),
              tr('game.talerAmount', {'n': realm.treasury}),
              '${tr('treasury')}: ${realm.treasury} Taler',
              // Debt is a critical value like low popularity.
              color: realm.treasury < 0 ? pk.zinnober : null,
            ),
            value(
              const Icon(Icons.construction),
              '${realm.movementPoints}',
              '${tr('moves')}: ${realm.movementPoints}',
            ),
            Tooltip(
              message: lowPopularity
                  ? tr('game.popularityDangerLow')
                  : tr('popularity'),
              child: value(
                Icon(
                  lowPopularity
                      ? Icons.heart_broken_outlined
                      : Icons.favorite_border,
                ),
                '${realm.popularity}',
                '${tr('popularity')}: ${realm.popularity}'
                    '${lowPopularity ? ' — ${tr('game.dangerouslyLow')}' : ''}',
                color: lowPopularity ? pk.zinnober : null,
              ),
            ),
          ],
        ),
      ),
    );

    return Material(
      color: pk.eiche,
      shape: Border(bottom: BorderSide(color: pk.fuge)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: LayoutBuilder(
          builder: (context, box) {
            // One row when the values and the name (at 80 % at least)
            // fit; otherwise, on narrow screens or with large text, the
            // values wrap under the name.
            if (_hudFitsOneRow(context, controller, box.maxWidth)) {
              return Row(
                children: [
                  _hudMenu(controller),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: identity,
                    ),
                  ),
                  values,
                ],
              );
            }
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _hudMenu(controller),
                      Flexible(child: identity),
                    ],
                  ),
                ),
                values,
              ],
            );
          },
        ),
      ),
    );
  }

  /// Measures the HUD's parts for [_hud]: menu button, shield, the realm
  /// name (allowed to shrink to 80 %) or the year, and the three values
  /// with their icon, gap, padding and divider.
  bool _hudFitsOneRow(
    BuildContext context,
    GameController controller,
    double maxWidth,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final realm = controller.currentRealm;
    const valueStyle = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
    final values = [
      tr('game.talerAmount', {'n': realm.treasury}),
      '${realm.movementPoints}',
      '${realm.popularity}',
    ].fold(0.0, (sum, t) => sum + width(t, valueStyle) + 17 + 5 + 16 + 1);
    final name = width(realmName(controller.currentSlot), pkTitle(19)) * 0.8;
    final year = width(
      tr('game.anno', {'year': controller.state.year}),
      const TextStyle(fontSize: 13),
    );
    final identity = 2 + 20 + 7 + math.max(name, year) + 10;
    return 48 + identity + values <= maxWidth;
  }

  /// The HUD's menu button: back to the royal seat, "Mein Reich" (the only
  /// way there during a war, when the category bar is hidden) and leaving
  /// the game, which moved here from the bottom row.
  Widget _hudMenu(GameController controller) {
    final realm = controller.currentRealm;
    return PopupMenuButton<void Function()>(
      tooltip: tr('game.menu'),
      icon: const Icon(Icons.menu),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: () => _game?.centerOnTile(realm.capitalX, realm.capitalY),
          child: ListTile(
            leading: const Icon(Icons.my_location),
            title: Text(tr('game.menuToSeat')),
          ),
        ),
        PopupMenuItem(
          value: () => showInfoMenu(this.context, controller),
          child: ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(tr('game.menuMyRealm')),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: _confirmLeaveGame,
          child: ListTile(
            leading: Icon(Icons.logout, color: context.pk.zinnober),
            title: Text(tr('game.leaveGame')),
          ),
        ),
      ],
    );
  }

  /// Asks for confirmation, then leaves the game back to the main menu —
  /// every completed turn is auto-saved, so leaving is always safe.
  Future<void> _confirmLeaveGame() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('game.leaveGameQuestion')),
        content: Text(
          _controller?.isOnline == true
              ? tr('game.leaveGameOnlineBody')
              : tr('game.leaveGameLocalBody'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('game.leaveGame')),
          ),
        ],
      ),
    );
    if (sure == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  /// The dock (design review M01): the four menus and "Runde beenden" in
  /// one bar. The moves stay in the HUD only; "Mein Reich"/Info opens from
  /// the HUD values and its menu. With very large text the tab labels
  /// move into tooltips. Locked during a war pause.
  Widget _actionBar(GameController controller) {
    final pk = context.pk;
    final locked = controller.warPauseActive || controller.tilePickActive;
    final compact = MediaQuery.textScalerOf(context).scale(10) > 15;
    // Tutorial coach mark: a brass ring around the control the active
    // step talks about (design review 03/06).
    Widget ringed(TutorialTarget target, Widget child) => !widget.tutorial
        ? child
        : ValueListenableBuilder<TutorialTarget?>(
            valueListenable: tutorialTarget,
            builder: (context, active, child) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: active == target
                    ? Border.all(color: pk.messing, width: 2)
                    : null,
              ),
              child: child,
            ),
            child: child,
          );
    Widget item(
      IconData icon,
      String label,
      void Function(BuildContext, GameController) open,
      TutorialTarget target,
    ) => Expanded(
      child: ringed(
        target,
        Tooltip(
          message: compact ? label : '',
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              onTap: locked ? null : () => open(context, controller),
              child: Opacity(
                opacity: locked ? 0.4 : 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 24, color: pk.leinenMatt),
                        if (!compact) ...[
                          const SizedBox(height: 3),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: pk.leinenMatt,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      color: pk.eiche,
      shape: Border(top: BorderSide(color: pk.fuge)),
      child: Row(
        children: [
          item(
            Icons.storefront_outlined,
            tr('commerce'),
            showCommerceMenu,
            TutorialTarget.commerce,
          ),
          item(
            Icons.shield_outlined,
            tr('military'),
            showMilitaryMenu,
            TutorialTarget.military,
          ),
          item(
            Icons.visibility_outlined,
            tr('espionage'),
            showEspionageMenu,
            TutorialTarget.espionage,
          ),
          item(
            Icons.account_tree_outlined,
            tr('misc'),
            showMiscMenu,
            TutorialTarget.dynasty,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            child: ringed(
              TutorialTarget.endTurn,
              FilledButton(
                key: const ValueKey('end-turn'),
                onPressed: locked || controller.readOnly
                    ? null
                    : () => _endTurn(controller),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    tr('endTurn'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Krieg !" orientation popup when the device is handed to the
  /// defender of a freshly started (or save-resumed) war: names the
  /// attacker and explains the war controls before the war panel takes
  /// over. The attacker started the war themselves and needs no briefing.
  Future<void> _maybeShowWarAlert(GameController controller, int slot) async {
    final war = controller.state.activeWar;
    // Brief the defender exactly once per war: an explicit marker on the
    // controller (which outlives the per-turn GameScreen rebuilds) instead
    // of inferring freshness from the recap contents. After an app restart
    // mid-war the briefing may show once more — by design, it doubles as
    // the save-resume orientation.
    if (war == null || !controller.takeWarBriefing(slot)) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.gavel, color: context.pk.zinnober),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('game.warTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        // Long briefing — must scroll on small screens / large text scale.
        content: SingleChildScrollView(
          child: Text(
            tr(
              controller.state.isClassic
                  ? 'game.warBriefingClassic'
                  : 'game.warBriefing',
              {'attacker': realmName(war.attackerSlot)},
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('game.toArms')),
          ),
        ],
      ),
    );
  }

  /// Hot-seat handoff blocker: hides the predecessor's screen, shows the
  /// recap card, then prompts pending decisions (PROJECT_REQUIREMENTS).
  Widget _handoff(GameController controller) {
    final slot = controller.handoffToSlot;
    final ruler = controller.state.person(controller.state.realm(slot).rulerId);
    // With a single human there is nobody to pass the device to: the
    // blocker stays as the turn's start screen, titled with year + realm.
    final title = _controller?.isOnline == true
        ? tr('onlineYourTurn')
        : controller.humanCount <= 1
        ? tr('game.annoRealm', {
            'year': controller.state.year,
            'realm': realmName(slot),
          })
        : tr('handoff');
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.swap_horiz, size: 56),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(
              '${realmName(slot)}'
              '${ruler == null ? '' : ' — ${ruler.name}'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _startTurn(controller),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(tr('yourTurn')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The turn-start popups: war briefing, then report and decisions.
  Future<void> _openTurn(GameController controller, int slot) async {
    // Only the seat is chosen here, the turn starts later.
    if (controller.seatChoiceSlot != null) return;
    await _maybeShowWarAlert(controller, slot);
    if (!mounted) return;
    await showRecapAndDecisions(context, controller, slot);
  }

  /// Plain-language reason for the defeat screen, keyed off the
  /// `humansDefeated` event's `reason` payload (set by `advanceUntilHuman`).
  String _defeatReasonText(String? reason) {
    final tail = tr('game.defeatTail');
    final cause = switch (reason) {
      'internalStrife' => tr('game.defeatInternalStrife'),
      'bankruptcy' => tr('game.defeatBankruptcy'),
      'islamicSuccessionCrisis' => tr('game.defeatSuccessionCrisis'),
      'realmInherited' => tr('game.defeatRealmInherited'),
      'rulerCaptured' => tr('game.defeatRulerCaptured'),
      'realmOverrun' => tr('game.defeatRealmOverrun'),
      'dynastyExtinct' || 'totalExtinction' => tr('game.defeatDynastyExtinct'),
      _ => null,
    };
    return cause == null ? tail : '$cause\n\n$tail';
  }

  /// Tutorial end: a new game's setup, prefilled with the tutorial's
  /// realm and founder (design review flow 1), replacing the practice game.
  void _startOwnGameAfterTutorial() {
    final local = _local;
    if (local == null) return;
    final founder = tutorialSetup().humans.first;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SetupScreen(
          saves: local.saves,
          initialRealm: founder.countrySlot,
          initialName: founder.founderName,
        ),
      ),
    );
  }

  Widget _victory(GameController controller) {
    final event = controller.gameEndEvent!;
    final draw = event.type == 'gameDraw';
    // A realm transfer ends the game in the same action that eliminates the
    // former human seat. The resulting gameWon event is public so the
    // recipient can see it online, but the player who gave up the last realm
    // must see a defeat modal instead of a victory modal. During a local
    // action the engine's currentPlayer remains the source slot; online the
    // receiving player's filtered view is keyed to their own slot.
    final transferredSource = event.payload['sourceSlot'];
    final defeat =
        event.type == 'humansDefeated' ||
        (event.type == 'gameWon' &&
            transferredSource is int &&
            transferredSource == controller.currentSlot);
    final kind = defeat
        ? GameEndKind.defeat
        : draw
        ? GameEndKind.draw
        : GameEndKind.victory;
    final slot = draw ? controller.viewerSlot : event.slot;
    final local = _local;
    return GameEndView(
      kind: kind,
      // Unentschieden had the title "Sieg!" (design review 13/19).
      body: switch (kind) {
        GameEndKind.defeat => _defeatReasonText(
          event.payload['reason'] as String?,
        ),
        GameEndKind.draw => tr('game.drawBody'),
        GameEndKind.victory => tr('game.victoryBody', {
          'realm': realmName(slot),
        }),
      },
      // Not the seat-filtered view: in hot-seat the winner is often not the
      // seat at the turn, and the filter zeroed its population and treasury
      // on the certificate. The game is over, nothing is secret any more;
      // online `state` is the server's per-seat view anyway.
      state: controller.state,
      slot: slot,
      onMainMenu: () => Navigator.of(context).maybePop(),
      onChronicle: () => showEventFeed(context, controller),
      onNewGame: local != null && !widget.tutorial
          ? () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => SetupScreen(saves: local.saves),
              ),
            )
          : null,
    );
  }
}
