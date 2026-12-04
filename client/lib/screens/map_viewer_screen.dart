import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../game/map_game.dart';
import '../game/realm_palette.dart';
import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../services/game_session.dart';
import '../services/online_game_session.dart';
import '../state/game_controller.dart';
import '../state/map_zoom_memory.dart';
import '../widgets/connection_error.dart';
import '../widgets/decisions.dart' show promptSeatChoice;
import '../widgets/menus.dart';
import '../widgets/message_button.dart';
import '../widgets/war_panel.dart';

/// What the viewer shows about the running match.
typedef ViewerStatus = ({String? waitingFor, String? warStatus, bool yourTurn});

/// Read-only view of the seat's realm(s) while it is another player's turn
/// in an online match: the Flame map with pan/zoom plus the Info menu
/// (Mein Reich, Ereignisse, Siedlungen, Dynastien, Kaiserchronik) — no
/// actions. The state is the server's per-seat filtered copy, so foreign
/// realms stay fuzzed exactly as in play. A player holding several realms
/// (control follows the ruler) can switch between them.
class MapViewerScreen extends StatefulWidget {
  const MapViewerScreen({
    super.key,
    required this.session,
    required this.viewerSlot,
    this.waitingFor,
    this.warStatus,
    this.chooseSeat = false,
    this.focusSlot,
    this.poll,
  });

  /// Holds the seat's visible game state (already filtered by the
  /// server). Never submitted to — the controller runs read-only.
  final GameSession session;

  /// The seat's realm slot; the initially viewed/focused realm.
  final int viewerSlot;

  /// Who is currently at the turn ("Anna (Sachsen) ist am Zug …"), so the
  /// view explains why it is read-only.
  final String? waitingFor;

  /// The running war of other players; replaces [waitingFor].
  final String? warStatus;

  /// Opened to choose a new royal seat for [viewerSlot]; closes afterwards.
  final bool chooseSeat;

  /// Realm the map opens on; the viewed realm by default.
  final int? focusSlot;

  /// Refreshes [session] from the server. Null = nothing new was applied;
  /// throws [ApiError] when the server cannot be reached.
  final Future<ViewerStatus?> Function()? poll;

  @override
  State<MapViewerScreen> createState() => _MapViewerScreenState();
}

class _MapViewerScreenState extends State<MapViewerScreen> {
  late final GameController _controller = GameController.readOnly(
    widget.session,
    viewSlot: widget.viewerSlot,
  );
  /// The seat's zoom from its own turns, so the scale does not jump
  /// between playing and watching.
  late final MapZoomMemory? _zoomMemory = MapZoomMemory.forSession(
    widget.session,
  );
  late final MapGame _game = MapGame(
    initial: _controller.visibleState,
    focusSlot: widget.focusSlot ?? widget.viewerSlot,
    initialZoom: _zoomMemory?.read(widget.viewerSlot),
  );

  late ViewerStatus _status = (
    waitingFor: widget.waitingFor,
    warStatus: widget.warStatus,
    yourTurn: false,
  );
  ApiError? _error;
  Timer? _timer;
  bool _polling = false;

  Future<void> _poll() async {
    final poll = widget.poll;
    // An armed pick works on the state it was started with.
    if (poll == null ||
        _polling ||
        _controller.busy ||
        _controller.tilePickActive) {
      return;
    }
    _polling = true;
    try {
      final status = await poll();
      if (!mounted) return;
      _error = null;
      if (status != null) _status = status;
      _controller.stateRefreshed();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _polling = false;
    }
  }

  /// Polls faster while the own war is being prepared: its start is near
  /// and the seat must not see it late (online test 2026-12-04).
  Duration get pollInterval => _controller.warPrepSlot != null
      ? const Duration(seconds: 3)
      : const Duration(seconds: 10);

  void _schedulePoll() {
    _timer = Timer(pollInterval, () async {
      await _poll();
      if (mounted) _schedulePoll();
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.poll != null) _schedulePoll();
    // The viewer is not fully static: during a WAR PREPARATION the seat
    // may select own units and set their stance (the panel below) — the
    // controller then notifies, and the selection ring must follow.
    _controller.addListener(_onControllerChanged);
    // Picking an army from the panel's list centers the map on it here
    // too — lining up troops happens mostly from this read-only viewer.
    _controller.focusTile = _game.focusOnTile;
    _game.onTileTap = _onTileTap;
    if (widget.chooseSeat) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _chooseSeat());
    }
  }

  /// An armed pick (placing a mobilized troop, march target) takes the tap
  /// first; otherwise it selects an own troop during a war preparation.
  Future<void> _onTileTap(int x, int y) async {
    if (await _controller.resolveTilePick(x, y)) return;
    _controller.selectPrepTroopAt(x, y);
  }

  Future<void> _chooseSeat() async {
    try {
      await promptSeatChoice(
        _controller,
        widget.viewerSlot,
        cancellable: true,
      );
    } on gc.ActionException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    _game.updateState(_controller.visibleState);
    _game.highlightTiles = _controller.seatPickCandidates;
    final slot = _controller.warPrepSlot;
    final selected = _controller.selectedWarUnit;
    if (slot != null && selected != null) {
      final troops = _controller.state.realm(slot).troops;
      _game.selectedTile = selected < troops.length
          ? (troops[selected].x, troops[selected].y)
          : null;
    } else {
      _game.selectedTile = null;
    }
  }

  @override
  void dispose() {
    if (_game.isLoaded) _zoomMemory?.write(widget.viewerSlot, _game.zoom);
    _timer?.cancel();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  /// Where the running war is fought: the last move's target, else the
  /// defender's royal seat. Null without a war.
  (int, int)? _warFocus() {
    final war = _controller.state.activeWar;
    if (war == null) return null;
    if (war.steps.isNotEmpty) return (war.steps.last.toX, war.steps.last.toY);
    final defender = _controller.state.realm(war.defenderSlot);
    return (defender.capitalX, defender.capitalY);
  }

  void _switchRealm(int slot) {
    setState(() => _controller.setViewSlot(slot));
    _game.focusOnRealm(slot);
  }

  @override
  Widget build(BuildContext context) {
    final ownedSlots = _controller.ownedSlots.toList()..sort();
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('setup.mapTitle', {'year': _controller.state.year})),
            if (_status.waitingFor != null && _status.warStatus == null)
              Text(
                _status.waitingFor!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          if (widget.session case final OnlineGameSession online
              when !widget.chooseSeat)
            MessageButton(
              api: online.api,
              matchId: online.matchId,
              playerId: online.playerId,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_error != null) ConnectionErrorTile(error: _error!, compact: true),
            if (_status.yourTurn)
              Material(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.play_circle),
                  title: Text(tr('onlineYourTurn')),
                  trailing: FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(tr('online.playTurn')),
                  ),
                ),
              ),
            if (_status.warStatus != null)
              ListTile(
                dense: true,
                leading: const Icon(Icons.gavel),
                title: Text(_status.warStatus!),
                trailing: _warFocus() == null
                    ? null
                    : Tooltip(
                        message: tr('online.showWarOnMap'),
                        child: const Icon(Icons.my_location, size: 20),
                      ),
                onTap: switch (_warFocus()) {
                  (final x, final y) => () => _game.focusOnTile(x, y),
                  null => null,
                },
              ),
            Expanded(child: GameWidget(game: _game)),
            if (_controller.tilePickActive)
              ListTile(
                dense: true,
                leading: const Icon(Icons.touch_app),
                title: Text(_controller.tilePickHint ?? ''),
                trailing: TextButton(
                  onPressed: _controller.cancelTilePick,
                  child: Text(tr('cancel')),
                ),
              ),
            // War preparation involving this seat: the one interactive
            // element of the viewer — answer the war plan and set every
            // troop's stance individually while studying the own land
            // (the server accepts these out of turn during the
            // preparation window). Docked above the status row, like the
            // war panel in the game screen. Also shown once the war is
            // running if this seat's side was handed to the no-show
            // autopilot — the panel then offers taking command back
            // (user request 2026-08-24).
            if (_controller.warPrepSlot != null ||
                _controller.warAutoSlot != null)
              WarPanel(controller: _controller),
            _statusRow(ownedSlots),
            _menuBar(),
          ],
        ),
      ),
    );
  }

  /// Realm chip (tap for the "Mein Reich" info sheet), realm switcher for
  /// seats holding several realms, and the read-only marker.
  Widget _statusRow(List<int> ownedSlots) {
    final theme = Theme.of(context);
    final slot = _controller.currentSlot;
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Flexible(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showInfoMenu(context, _controller),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 6,
                        backgroundColor: RealmPalette.colorFor(slot,
                            state: _controller.state),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          realmName(slot),
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (ownedSlots.length > 1)
              PopupMenuButton<int>(
                tooltip: tr('setup.switchRealm'),
                icon: const Icon(Icons.swap_horiz, size: 20),
                onSelected: _switchRealm,
                itemBuilder: (context) => [
                  for (final s in ownedSlots)
                    PopupMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 6,
                            backgroundColor: RealmPalette.colorFor(s,
                                state: _controller.state),
                          ),
                          const SizedBox(width: 8),
                          Text(realmName(s)),
                          if (s == slot) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.check, size: 16),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            const Spacer(),
            Icon(
              Icons.lock_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              tr('setup.viewOnly'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The game screen's category bar in read-only form: the action menus
  /// (they issue actions for a running turn) stay locked, only the Info
  /// menu — pure reads — opens.
  Widget _menuBar() {
    final theme = Theme.of(context);
    Widget item(
      IconData icon,
      String label,
      void Function(BuildContext, GameController)? open,
    ) => Expanded(
      child: InkWell(
        onTap: open == null ? null : () => open(context, _controller),
        child: Opacity(
          opacity: open == null ? 0.4 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20),
                Text(
                  label,
                  style: theme.textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          item(Icons.storefront, tr('commerce'), null),
          item(Icons.shield, tr('military'), null),
          item(Icons.visibility, tr('espionage'), null),
          item(Icons.church, tr('misc'), null),
          item(Icons.info_outline, tr('info'), showInfoMenu),
        ],
      ),
    );
  }
}
