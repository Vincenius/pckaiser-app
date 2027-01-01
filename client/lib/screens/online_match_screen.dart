import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart' show realmName, rulerLabel;
import '../l10n/strings.dart' show formatTimestamp, tr;
import '../services/api_client.dart';
import '../services/online_game_session.dart';
import '../services/online_service.dart';
import '../state/game_controller.dart';
import '../state/drama_memory.dart';
import '../theme/pk_theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/lobby_game_row.dart' show confirmLeaveMatch;
import '../widgets/lobby_messages_row.dart';
import '../widgets/lobby_status_card.dart';
import '../widgets/lobby_values.dart';
import '../widgets/map_size_picker.dart';
import '../widgets/decisions.dart'
    show decisionNeedsMap, formatWarStartTime, promptDecisionsFor;
import '../widgets/event_feed.dart'
    show isForeignWarNews, showDramaPopupsFor, showWarNews;
import '../widgets/realm_shield.dart';
import '../widgets/war_status.dart';
import '../widgets/room_card.dart'
    show formatCountdown, roomIcon, roomStartLine, roomTitle;
import '../widgets/update_banner.dart';
import '../widgets/waiting_overview.dart';
import 'game_screen.dart';
import 'map_viewer_screen.dart';
import 'options_screen.dart';

/// One row of the turn order: a realm and the seat that plays it.
typedef _TurnRow = ({
  int slot,
  String realm,
  String? name,
  String? ruler,
  String? playerId,
  int idleTurns,
  bool isYou,
  bool isAwaited,
  int? turnsAhead,
});

/// One online match: polls the server while waiting (for players or for
/// the other seats' turns) and opens the regular game screen on this
/// seat's turn. Out-of-turn pending decisions (marriage consent, …) are
/// prompted right from the waiting view.
class OnlineMatchScreen extends StatefulWidget {
  const OnlineMatchScreen({
    super.key,
    required this.service,
    required this.matchId,
  });

  final OnlineService service;
  final String matchId;

  @override
  State<OnlineMatchScreen> createState() => _OnlineMatchScreenState();
}

class _OnlineMatchScreenState extends State<OnlineMatchScreen> {
  Map<String, dynamic>? _view;

  /// Last failed server call — typed so the screen can distinguish a
  /// transport failure (retryable, nothing happened) from a rejection.
  ApiError? _error;
  Timer? _poll;
  bool _playing = false;

  /// Long player lists start shortened to the rows that matter.
  bool _showAllPlayers = false;
  bool _promptingDecisions = false;
  bool _refreshing = false;

  /// Drama popups this seat already saw — shared with the turn start and
  /// kept across app restarts, so the 10 s poll never re-pops the same
  /// coronation and the turn start does not repeat it.
  late final DramaMemory _drama = DramaMemory.forMatch(widget.matchId);

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_playing) _refresh();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Poll/manual/return-from-play entry point. Guards against overlapping
  /// refreshes (the 10 s poll firing while a manual refresh — or a slow
  /// request, or an open drama/decision dialog — is still in flight): an
  /// older response resolving last would clobber a newer _view with stale
  /// state. The post-decision re-fetch below runs nested via [_fetchView],
  /// which bypasses this guard but is already serialized under it.
  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await _fetchView();
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _fetchView() async {
    try {
      final view = await widget.service.api.match(
        widget.matchId,
        widget.service.playerId!,
      );
      if (!mounted) return;
      setState(() {
        _view = view;
        _error = null;
      });
      await _maybeShowDrama(view);
      await _maybePromptDecisions(view);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  /// Strong, story-worthy events (a coronation of THIS player, a human
  /// player losing their realm or ruler) get a popup the moment they happen
  /// — even while this seat is only watching — instead of waiting for the
  /// next own turn. Each is shown once (tracked by absolute event position).
  Future<void> _maybeShowDrama(Map<String, dynamic> view) async {
    if (_playing || _promptingDecisions) return;
    if (view['status'] != 'active') return;
    final stateJson = view['state'];
    if (stateJson == null) return;
    final session = OnlineGameSession(
      api: widget.service.api,
      matchId: widget.matchId,
      playerId: widget.service.playerId!,
      view: view,
    );
    final mySlot = session.yourSlot;
    final state = session.state;
    final base = state.prunedEventCount;

    // On the player's own turn the turn-start recap (GameScreen handoff)
    // tells the news and marks its popups.
    if (view['your_turn'] == true) return;
    // Everything before the seat's unseen recap was in an earlier turn
    // start: news since the last own turn pops up here once, older never.
    final baseline = state.recapBaselines[mySlot] ?? 0;
    final held = state.recapHeld[mySlot];
    final recapStart = held != null && held < baseline ? held : baseline;

    // The realm-loss family ('internalStrife' … 'seatLost') is only
    // popup-worthy when a HUMAN seat fell — the payload flag decides in
    // showDramaPopupsFor; listing them here just feeds the candidates.
    const strong = {
      'crowned',
      'kaiserDeposed',
      'realmOverrun',
      'rulerCaptured',
      'playerKicked',
      'internalStrife',
      'bankruptcy',
      'islamicSuccessionCrisis',
      'dynastyExtinct',
      'seatLost',
      // A player's answer to the own marriage proposal.
      'wedding',
      'marriageRejected',
    };
    final fresh = <gc.GameEvent>[];
    final warNews = <gc.GameEvent>[];
    final handled = <int>[];
    final mine = gc.humanControlledSlots(state, mySlot);
    for (var i = 0; i < state.events.length; i++) {
      final pos = base + i;
      if (pos < recapStart) continue;
      final e = state.events[i];
      final isStrong = strong.contains(e.type);
      final isWarNews = isForeignWarNews(state, e, mine);
      if (!isStrong && !isWarNews) continue;
      if (_drama.isShown(mySlot, pos)) continue; // already handled
      handled.add(pos);
      if (isStrong) fresh.add(e);
      if (isWarNews) warNews.add(e);
    }
    _drama.markShown(mySlot, handled, floor: recapStart);
    if ((fresh.isEmpty && warNews.isEmpty) || !mounted) return;
    _promptingDecisions = true; // reuse the lock so dialogs never overlap
    try {
      await showDramaPopupsFor(context, fresh, mySlot);
      if (mounted) await showWarNews(context, warNews);
    } finally {
      _promptingDecisions = false;
    }
  }

  /// The own war's captures and losses were in the war report while the
  /// player watched or played — no second popup afterwards.
  void _markOwnWarShown(gc.GameState state, int mySlot) {
    _drama.markShown(mySlot, [
      for (var i = 0; i < state.events.length; i++)
        if (_ownWarDrama(state.events[i], mySlot)) state.prunedEventCount + i,
    ]);
  }

  static bool _ownWarDrama(gc.GameEvent e, int slot) =>
      (e.type == 'realmOverrun' || e.type == 'rulerCaptured') &&
      (e.slot == slot || e.payload['loserSlot'] == slot);

  /// Decisions the player put off ("decide later") — the poll must not ask
  /// again every few seconds; the war panel still offers the answer.
  final Set<String> _postponedDecisions = {};

  /// Decisions addressed to this seat are answerable out of turn
  /// (marriage consent, convert-or-die) — prompt them from the waiting
  /// view instead of letting them sit until the next own turn.
  Future<void> _maybePromptDecisions(Map<String, dynamic> view) async {
    if (_playing || _promptingDecisions) return;
    if (view['status'] != 'active' || view['your_turn'] == true) return;
    // An outdated build may not submit anything (the server would 426 the
    // answer) — the update banner explains the situation instead.
    if (view['update_required'] == true) return;
    final stateJson = view['state'];
    if (stateJson == null) return;
    final session = OnlineGameSession(
      api: widget.service.api,
      matchId: widget.matchId,
      playerId: widget.service.playerId!,
      view: view,
    );
    final mySlot = session.yourSlot;
    // This screen has no map to tap: a lost seat gets its own card, troop
    // gifts wait for the own turn.
    final mine = gc.humanControlledSlots(session.state, mySlot);
    _postponedDecisions.addAll([
      for (final d in session.state.pendingDecisions)
        if (mine.contains(d.decidingSlot) && decisionNeedsMap(d)) d.id,
    ]);
    final pending = session.state.pendingDecisions.any(
      (d) =>
          mine.contains(d.decidingSlot) && !_postponedDecisions.contains(d.id),
    );
    if (!pending) return;
    _promptingDecisions = true;
    try {
      final controller = GameController(session);
      if (mounted) {
        await promptDecisionsFor(
          context,
          controller,
          mySlot,
          postponed: _postponedDecisions,
        );
      }
    } on gc.ActionException catch (e) {
      // The server rejected the answer (decision already resolved, turn
      // advanced, transport failure). Without feedback the identical
      // dialog re-pops on every 10 s poll and the answer silently
      // vanishes; the re-fetch below drops a stale decision for good.
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      _promptingDecisions = false;
    }
    // Re-fetch to reflect the answered decision. Nested inside the guarded
    // _refresh, so call _fetchView directly (the guard is already held).
    if (mounted) await _fetchView();
  }

  Future<void> _play() async {
    final view = _view;
    if (view == null ||
        view['your_turn'] != true ||
        view['update_required'] == true) {
      return;
    }
    final session = OnlineGameSession(
      api: widget.service.api,
      matchId: widget.matchId,
      playerId: widget.service.playerId!,
      view: view,
    );
    await _openGame(session);
  }

  Future<void> _watchWar() async {
    final view = _view;
    if (view == null) return;
    await _openGame(
      OnlineGameSession(
        api: widget.service.api,
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
        view: view,
      ),
    );
  }

  Future<void> _openGame(OnlineGameSession session) async {
    // A double tap on "Zug spielen" pushed two play screens on the same turn.
    if (_playing) return;
    _playing = true;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.online(session: session)),
    );
    _playing = false;
    _markOwnWarShown(session.state, session.yourSlot);
    await _refresh();
  }

  void _copyCode() {
    Clipboard.setData(
      ClipboardData(text: _view?['id'] as String? ?? widget.matchId),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr('online.roomCodeCopied'))));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = _view;
    final pk = context.pk;
    final deletes =
        view?['status'] == 'waiting' &&
        view?['creator_id'] == widget.service.playerId;
    return Scaffold(
      // No danger next to "Aktualisieren" (design review 2026-12-04, M05):
      // leaving sits in the ⋮ menu, in vermilion, behind a confirmation.
      appBar: AppBar(
        title: Text(tr('online.matchTitle')),
        actions: [
          IconButton(
            tooltip: tr('online.refresh'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          PopupMenuButton<String>(
            tooltip: tr('uxl.moreActions'),
            onSelected: (choice) => switch (choice) {
              'copy' => _copyCode(),
              'notify' => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const OptionsScreen())),
              _ => _leave(),
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    const Icon(Icons.copy, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(tr('online.copyRoomCode'))),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'notify',
                child: Row(
                  children: [
                    const Icon(Icons.notifications_outlined, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(tr('notifications'))),
                  ],
                ),
              ),
              if (view != null)
                PopupMenuItem(
                  value: 'leave',
                  child: Row(
                    children: [
                      Icon(
                        deletes ? Icons.delete_outline : Icons.logout,
                        size: 20,
                        color: pk.zinnober,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          deletes
                              ? tr('online.deleteGame')
                              : tr('online.leaveGame'),
                          style: TextStyle(color: pk.zinnober),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: view == null
          ? (_error == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [_errorCard()],
                  ))
          : _body(theme, view),
      bottomNavigationBar: view == null ? null : _bottomBar(view),
    );
  }

  /// The status card in its error state: what failed, and a retry.
  Widget _errorCard() {
    final error = _error!;
    return LobbyStatusCard(
      kind: LobbyStatusKind.error,
      icon: error.isOffline ? Icons.cloud_off : Icons.error_outline,
      title: error.isOffline
          ? tr('online.offlineBanner')
          : tr('online.errServerTitle'),
      lines: [error.message],
      // Through the overlap guard: a retry next to a running poll could
      // otherwise let the older answer overwrite the newer view.
      onRetry: _refresh,
    );
  }

  Widget _body(ThemeData theme, Map<String, dynamic> view) {
    final pk = context.pk;
    final status = view['status'] as String;
    final yourTurn = view['your_turn'] == true;
    final players = (view['players'] as List).cast<Map>();
    Map? awaitedSeat;
    for (final p in players) {
      if (p['player_id'] == view['awaited_player_id']) awaitedSeat = p;
    }
    // An older server omits display_name — fall back to the generic
    // waiting line / plain country names instead of showing "null".
    final awaitedName = awaitedSeat == null
        ? null
        : awaitedSeat['display_name'] as String?;
    // The exact realm being played — when the awaited player holds several
    // realms it differs from their home slot. Falls back to the home slot
    // for older servers that don't send it.
    final awaitedSlot =
        view['awaited_slot'] as int? ?? awaitedSeat?['dynasty_index'] as int?;
    final updateRequired = view['update_required'] == true;
    final myId = widget.service.playerId;
    final started = status != 'waiting';
    // Matchmaking room (widgets/room_card.dart): server-hosted, no host to
    // wait for — it starts when it is full or when its deadline passes.
    final template = ((view['settings'] as Map?)?['template']) as String?;
    final roomSeats = view['seats'] as int? ?? 0;
    final awaitedPid = view['awaited_player_id'];
    // War context for the status card; the deadline label below also
    // flips to "Kriegsbeginn" during the preparation.
    final warJson = (view['state'] as Map?)?['activeWar'] as Map?;
    final warPreparing = warJson?['phase'] == 'preparation';

    // One row PER controlled realm, so a seat holding several realms (control
    // follows the ruler after a conquest/inheritance) appears at each realm's
    // own turn position. Within a game year the seats play in SLOT order
    // (realm 1 → 30), not join order, so the rows are sorted by slot once the
    // game has started. Eliminated seats (no realm) get a single trailing row.
    // Before the start every seat controls only its home realm → one row each.
    final rows = <_TurnRow>[];
    final eliminated = <({String? name, bool isYou})>[];
    for (final p in players) {
      final controlled =
          (p['controlled_slots'] as List?)?.cast<int>() ??
          [p['dynasty_index'] as int];
      final name = p['display_name'] as String?;
      final isYou = p['player_id'] == myId;
      if (controlled.isEmpty) {
        eliminated.add((name: name, isYou: isYou));
        continue;
      }
      for (final s in controlled) {
        rows.add((
          slot: s,
          realm: realmName(s),
          name: name,
          ruler: started
              ? _rulerLine(view, s)
              // An older server omits founder_name.
              : switch (p['founder_name']) {
                  final String founder => tr('online.rulerLine', {
                    'name': founder,
                  }),
                  _ => null,
                },
          playerId: p['player_id'] as String?,
          idleTurns: p['idle_turns'] as int? ?? 0,
          isYou: isYou,
          isAwaited:
              status == 'active' &&
              p['player_id'] == awaitedPid &&
              s == awaitedSlot,
          turnsAhead: isYou && status == 'active'
              ? _turnsAhead(view, players, s)
              : null,
        ));
      }
    }
    // The creator may replace a persistently idle seat (3 missed turns) with
    // the AI — mirrors the server's kick guard.
    final iAmCreator = started && view['creator_id'] == myId;
    if (started) rows.sort((a, b) => a.slot.compareTo(b.slot));
    final active = status == 'active';
    final state = active ? _stateOf(view) : null;
    final mySlots = [
      for (final row in rows)
        if (row.isYou) row.slot,
    ];
    final myRulerSlot = mySlots.contains(view['your_slot'])
        ? view['your_slot'] as int
        : mySlots.firstOrNull;
    // Short enough to keep the own realm on the first screen.
    const shortList = 6;
    final shorten = active && rows.length + eliminated.length > shortList;
    bool shown(bool matters) => !shorten || _showAllPlayers || matters;
    bool mayKick(int idleTurns, bool isYou, String? playerId) =>
        iAmCreator && !isYou && idleTurns >= 3 && playerId != null;
    // During a preparation this is the war's start, shown in the war card.
    final deadline = warPreparing ? null : view['turn_deadline'] as String?;
    final timeLeft = formatCountdown(deadline);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          _errorCard()
        else
          _statusCard(
            view,
            rows: rows,
            awaitedName: awaitedName,
            awaitedSlot: awaitedSlot,
            timeLeft: timeLeft,
            warJson: warJson,
            mySlots: mySlots,
            players: players,
            template: template,
            roomSeats: roomSeats,
          ),
        // Messages as a row with the newest message and the unread count.
        LobbyMessagesRow(
          api: widget.service.api,
          matchId: widget.matchId,
          playerId: widget.service.playerId!,
          onOpenChanged: (open) {
            _playing = open;
            if (!open && mounted) _refresh();
          },
        ),
        if (active && eliminated.any((e) => e.isYou))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('online.eliminatedTitle'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(tr('online.eliminatedBody')),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _leave,
                    icon: const Icon(Icons.logout),
                    label: Text(tr('online.leaveGame')),
                  ),
                ],
              ),
            ),
          ),
        if (status == 'active' && warJson != null)
          WarStatusCard(
            war: warJson,
            state: state,
            statusLine: warStatusLine(
              warJson,
              awaitedName: awaitedName,
              awaitedSlot: awaitedSlot,
            ),
            startLine: warPreparing ? _warStartLine(view) : null,
            // The war paused this player's own year turn.
            noteLine: mySlots.contains(state?.currentPlayer)
                ? tr('war.turnResumesAfterWar')
                : null,
            playerOf: (slot) {
              for (final row in rows) {
                if (row.slot == slot) return row.name;
              }
              return null;
            },
          ),
        if (status == 'active' && !yourTurn && !updateRequired)
          for (final slot in _lostSeats(view))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_lostSeatLine(view, slot)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => _viewMap(view, chooseSeatFor: slot),
                      icon: const Icon(Icons.location_city),
                      label: Text(tr('online.chooseSeat')),
                    ),
                  ],
                ),
              ),
            ),
        if (updateRequired)
          UpdateRequiredBanner(
            serverVersion: view['server_app_version'] as String?,
          ),
        if (status == 'waiting') ...[
          _roomCodeCard(theme, view),
          _settingsCard(theme, view, players),
        ],
        const SizedBox(height: 8),
        Text(
          '${started ? tr('online.turnOrder') : tr('online.players')}'
          '${state == null ? '' : ' · ${tr('game.anno', {'year': state.year})}'}',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        for (final r in rows)
          if (shown(
            r.isAwaited || r.isYou || mayKick(r.idleTurns, r.isYou, r.playerId),
          ))
            _turnRowTile(
              theme,
              r,
              state: state,
              kick: mayKick(r.idleTurns, r.isYou, r.playerId),
              onTap: active && !yourTurn && state != null
                  ? () => _viewMap(view, focusSlot: r.slot)
                  : null,
            ),
        for (final r in eliminated)
          if (shown(r.isYou))
            ListTile(
              dense: true,
              leading: Icon(
                Icons.person_off,
                size: 18,
                color: pk.leinenSchwach,
              ),
              title: Text(
                '${r.name != null ? '${r.name} — ' : ''}'
                '${tr('online.eliminated')}'
                '${r.isYou ? tr('online.youSuffix') : ''}',
              ),
            ),
        if (shorten)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () =>
                  setState(() => _showAllPlayers = !_showAllPlayers),
              child: Text(
                _showAllPlayers
                    ? tr('online.fewerPlayers')
                    : tr('online.allPlayers', {
                        'n': rows.length + eliminated.length,
                      }),
              ),
            ),
          ),
        if (state != null && myRulerSlot != null) ...[
          const SizedBox(height: 8),
          MyRealmsCard(state: state, slots: mySlots),
          RecentEventsCard(
            controller: GameController.readOnly(
              _sessionFor(view),
              viewSlot: myRulerSlot,
            ),
            slots: mySlots,
          ),
        ],
        if (status == 'waiting' &&
            view['creator_id'] == widget.service.playerId &&
            players.length == 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr('online.soloStartHint'),
              textAlign: TextAlign.center,
            ),
          ),
        // A matchmaking room has no host to wait for — say what actually
        // makes it start (the server sends no creator_id for one).
        if (status == 'waiting' && template != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              // The championship starts on its date, not at a seat count.
              template == 'championship' && view['auto_start_at'] != null
                  ? tr('championship.roomWaiting', {
                      'time': formatTimestamp(view['auto_start_at'] as String),
                    })
                  : tr('online.roomWaiting', {'n': roomSeats}),
              textAlign: TextAlign.center,
            ),
          )
        else if (status == 'waiting' &&
            view['creator_id'] != widget.service.playerId)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tr('online.waitForHost'), textAlign: TextAlign.center),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  /// Who moves, how long is left, what comes next (design review
  /// 2026-12-04, M05) — one card instead of a 12 sp line in the list.
  Widget _statusCard(
    Map<String, dynamic> view, {
    required List<_TurnRow> rows,
    required String? awaitedName,
    required int? awaitedSlot,
    required String? timeLeft,
    required Map? warJson,
    required List<int> mySlots,
    required List<Map> players,
    required String? template,
    required int roomSeats,
  }) {
    final status = view['status'] as String;
    if (status == 'waiting') {
      return LobbyStatusCard(
        kind: LobbyStatusKind.waiting,
        icon: template != null ? roomIcon(template) : Icons.hourglass_top,
        title: switch (template) {
          // A template key only a NEWER server knows has no local name —
          // fall back like RoomCard does instead of rendering "null".
          final String t =>
            '${roomTitle(t) ?? tr('online.openGame')} · '
                '${tr('online.seatsOf', {'n': players.length, 'max': roomSeats})}',
          // An older server sends no seat cap: keep the plain count.
          _ => switch (view['seat_cap']) {
            final int cap => tr('online.waitingSeats', {
              'n': players.length,
              'max': cap,
            }),
            _ => tr('online.waitingJoined', {'n': players.length}),
          },
        },
        lines: [
          if (template != null)
            roomStartLine(
              joined: players.length,
              seats: roomSeats,
              autoStartAt: view['auto_start_at'] as String?,
            ),
        ],
        showNotifications: true,
      );
    }
    if (status != 'active') {
      final won = view['winner'] == widget.service.playerId;
      String? winner;
      for (final p in players) {
        if (view['winner'] != null && p['player_id'] == view['winner']) {
          winner = p['display_name'] as String?;
        }
      }
      return LobbyStatusCard(
        kind: LobbyStatusKind.ended,
        icon: Icons.emoji_events_outlined,
        title: won ? tr('online.victoryFinished') : tr('online.gameFinished'),
        lines: [
          if (won)
            tr('uxl.placeFirst')
          else if (winner != null)
            tr('uxl.winner', {'name': winner}),
        ],
      );
    }
    final yourTurn = view['your_turn'] == true;
    final iFight =
        mySlots.contains(warJson?['attackerSlot']) ||
        mySlots.contains(warJson?['defenderSlot']);
    String? header;
    if (warJson != null &&
        (warJson['phase'] == 'rounds' || warJson['phase'] == 'settlement')) {
      final a = warJson['attackerSlot'] as int;
      final d = warJson['defenderSlot'] as int;
      final round = (warJson['round'] as int? ?? 0) + 1;
      header = iFight
          ? tr('uxl.warWith', {
              'realm': realmName(mySlots.contains(a) ? d : a),
              'round': round,
            })
          : tr('uxl.warBetween', {
              'a': realmName(a),
              'b': realmName(d),
              'round': round,
            });
    }
    final realmLine = awaitedSlot == null
        ? null
        : [
            realmName(awaitedSlot),
            if (timeLeft != null) tr('online.timeLeft', {'time': timeLeft}),
          ].join(' · ');
    // The next seat after the one that moves (rows are in turn order).
    _TurnRow? next;
    final current = rows.indexWhere((r) => r.isAwaited);
    if (current >= 0) {
      for (var i = 1; i < rows.length; i++) {
        final r = rows[(current + i) % rows.length];
        if (r.playerId != rows[current].playerId) {
          next = r;
          break;
        }
      }
    }
    final mine = [
      for (final r in rows)
        if (r.isYou && r.turnsAhead != null) r.turnsAhead!,
    ];
    final ahead = mine.isEmpty ? null : mine.reduce((a, b) => a < b ? a : b);
    final nextLine = yourTurn
        ? (next?.name == null
              ? null
              : tr('uxl.nextName', {'name': next!.name!}))
        : next != null && next.isYou || (ahead != null && ahead <= 1)
        ? tr('uxl.nextYou')
        : ahead != null
        ? tr('online.turnsAhead', {'n': ahead})
        : null;
    return LobbyStatusCard(
      kind: yourTurn
          ? LobbyStatusKind.yourTurn
          : header != null
          ? LobbyStatusKind.war
          : LobbyStatusKind.waiting,
      header: header,
      icon: yourTurn ? Icons.play_arrow : Icons.schedule,
      title: yourTurn
          ? tr('uxl.yourTurn')
          : awaitedName != null
          ? tr('uxl.isPlaying', {'name': awaitedName})
          : warStatusLine(warJson) ?? tr('onlineInProgress'),
      lines: [?realmLine, ?nextLine],
      showNotifications: !yourTurn,
    );
  }

  /// The room code to pass on: Source Sans 3, wide spacing — Grenze
  /// Gotisch made U/N and X/K hard to tell apart (04/15).
  Widget _roomCodeCard(ThemeData theme, Map<String, dynamic> view) {
    final pk = context.pk;
    final code = view['id'] as String? ?? widget.matchId;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('online.shareRoomCode')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SelectableText(
                  code,
                  style: TextStyle(
                    fontFamily: pkBodyFont,
                    fontWeight: FontWeight.w600,
                    fontSize: 28,
                    letterSpacing: 4,
                    color: pk.leinen,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _copyCode,
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(tr('uxl.copy')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A row of the turn order: arms, player and realm, status right-aligned;
  /// "Rauswerfen" gets a line of its own below (14/09).
  Widget _turnRowTile(
    ThemeData theme,
    _TurnRow r, {
    required gc.GameState? state,
    required bool kick,
    VoidCallback? onTap,
  }) {
    final pk = context.pk;
    final status = r.isAwaited
        ? (r.isYou ? tr('uxl.rowYourTurn') : tr('uxl.rowPlaying'))
        : switch (r.turnsAhead) {
            final n? when n <= 1 => tr('uxl.rowNext'),
            final n? => tr('uxl.rowIn', {'n': n}),
            _ =>
              r.idleTurns >= 3 && !kick
                  ? tr('online.idleTurns', {'n': r.idleTurns})
                  : null,
          };
    return Material(
      color: r.isAwaited ? pk.eicheHell : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: r.isAwaited ? BorderSide(color: pk.fuge) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  RealmShield.of(r.slot, state: state, width: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${r.name != null ? '${r.name} — ' : ''}'
                          '${r.realm}${r.isYou ? tr('online.youSuffix') : ''}',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: r.isAwaited || r.isYou
                                ? FontWeight.w700
                                : null,
                          ),
                        ),
                        if (r.ruler != null)
                          Text(r.ruler!, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Text(
                        status,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: r.isAwaited ? pk.messing : pk.leinenMatt,
                          fontWeight: r.isAwaited ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (kick)
                Padding(
                  padding: const EdgeInsets.only(left: 36, top: 4),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        tr('online.idleTurns', {'n': r.idleTurns}),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: pk.zinnober,
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.person_off, size: 18),
                        label: Text(tr('online.kick')),
                        onPressed: () => _kick(r.playerId!, r.name ?? r.realm),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The ONE action of the screen, pinned below the list: start (host of a
  /// waiting match), play, watch the own war, or look at the map.
  Widget? _bottomBar(Map<String, dynamic> view) {
    Widget bar(Widget button) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: button,
      ),
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, textAlign: TextAlign.center),
    );
    // The creator opens the game once everyone joined — no fixed player
    // count; nobody can join after the start.
    if (view['status'] == 'waiting' &&
        view['creator_id'] == widget.service.playerId) {
      return bar(
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.flag),
          label: label(tr('online.startGame')),
        ),
      );
    }
    if (view['status'] != 'active') return null;
    final yourTurn = view['your_turn'] == true;
    if (yourTurn) {
      if (view['update_required'] == true) return null;
      return bar(
        FilledButton.icon(
          onPressed: _play,
          icon: const Icon(Icons.play_arrow),
          label: label(tr('online.playTurn')),
        ),
      );
    }
    if (view['state'] == null) return null;
    // During a war preparation of this seat the troops are lined up there.
    final warPhase = (view['state'] as Map)['activeWar']?['phase'];
    final deploy = warPhase == 'preparation' && _iAmWarParticipant(view);
    // An own war being fought is watched on the play screen, which unlocks
    // by itself as soon as it is this seat's turn.
    if ((warPhase == 'rounds' || warPhase == 'settlement') &&
        _iAmWarParticipant(view) &&
        view['update_required'] != true) {
      return bar(
        FilledButton.icon(
          onPressed: _watchWar,
          icon: const Icon(Icons.visibility),
          label: label(tr('online.watchWar')),
        ),
      );
    }
    return bar(
      OutlinedButton.icon(
        onPressed: () => _viewMap(view),
        icon: Icon(deploy ? Icons.gavel : Icons.map_outlined),
        label: label(
          deploy ? tr('online.warPrepDeploy') : tr('online.viewRealmAndMap'),
        ),
      ),
    );
  }

  OnlineGameSession _sessionFor(Map<String, dynamic> view) {
    if (!identical(_sessionView, view)) {
      _sessionView = view;
      _session = OnlineGameSession(
        api: widget.service.api,
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
        view: view,
      );
    }
    return _session!;
  }

  Map<String, dynamic>? _sessionView;
  OnlineGameSession? _session;

  gc.GameState? _stateOf(Map<String, dynamic> view) =>
      view['state'] == null ? null : _sessionFor(view).state;

  /// How many player turns come before realm [slot] (the running one
  /// included), or null while that realm's own turn is running. Counted from
  /// the turn's owner: a war or decision can await someone else meanwhile.
  int? _turnsAhead(Map<String, dynamic> view, List<Map> players, int slot) {
    final state = _stateOf(view);
    if (state == null || state.currentPlayer == slot) return null;
    final count = state.realmCount;
    int steps(int from, int to) => (to - from + count) % count;
    final mine = steps(state.currentPlayer, slot);
    var ahead = 0;
    for (final p in players) {
      for (final s
          in (p['controlled_slots'] as List?)?.cast<int>() ??
              [p['dynasty_index'] as int]) {
        if (steps(state.currentPlayer, s) < mine) ahead++;
      }
    }
    return ahead;
  }

  /// Whether one of this seat's controlled realms fights in the active
  /// war (drives the preparation wording of the off-turn map button).
  bool _iAmWarParticipant(Map<String, dynamic> view) {
    final warJson = (view['state'] as Map?)?['activeWar'] as Map?;
    if (warJson == null) return false;
    final mySlots = <int>{};
    for (final p in (view['players'] as List).cast<Map>()) {
      if (p['player_id'] != widget.service.playerId) continue;
      mySlots.addAll(
        (p['controlled_slots'] as List?)?.cast<int>() ??
            [p['dynasty_index'] as int],
      );
    }
    return mySlots.contains(warJson['attackerSlot'] as int?) ||
        mySlots.contains(warJson['defenderSlot'] as int?);
  }

  /// Title (or crown) and name of the realm's current ruler; null when it
  /// has none or the view carries no state.
  String? _rulerLine(Map<String, dynamic> view, int slot) {
    final state = view['state'] as Map?;
    if (state == null) return null;
    for (final realm in (state['realms'] as List).cast<Map>()) {
      if (realm['slot'] != slot) continue;
      final rulerId = realm['rulerId'];
      if (rulerId == null) return null;
      for (final p in (state['persons'] as List).cast<Map>()) {
        if (p['id'] == rulerId) {
          return rulerLabel(
            titleClass: realm['titleClass'] as int? ?? 0,
            name: '${p['name']}',
            personId: rulerId as int,
            kaiserId: state['kaiserId'] as int?,
            sultanId: state['sultanId'] as int?,
            electorIds:
                (state['kurfuerstenIds'] as List?)?.cast<int>() ?? const [],
          );
        }
      }
    }
    return null;
  }

  /// What the host chose, so joiners know what they signed up for — a
  /// two-column value list instead of running text (04/17).
  Widget _settingsCard(
    ThemeData theme,
    Map<String, dynamic> view,
    List<Map> players,
  ) {
    final settings =
        (view['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
    final ai = switch (settings['ai_difficulty']) {
      'leicht' => tr('setup.aiEasy'),
      'schwer' => tr('setup.aiHard'),
      _ => tr('setup.aiMedium'),
    };
    // Mirrors the server's `realmCountFor`: unset = the size's default.
    final size = gc.MapSize.fromName(settings['map_size'] as String?);
    final realms = ((settings['realm_count'] as int?) ?? size.defaultRealmCount)
        .clamp(size.minRealmCount, size.maxRealmCount);
    final hours = settings['turn_timeout_hours'] as int?;
    String? host;
    for (final p in players) {
      if (view['creator_id'] != null && p['player_id'] == view['creator_id']) {
        host = p['display_name'] as String?;
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('online.settingsTitle'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            LobbyValueList(
              rows: [
                if (host != null) (tr('uxl.host'), host),
                (
                  tr('setup.rulesetLabel'),
                  settings['ruleset'] == 'classic'
                      ? tr('setup.rulesetClassic')
                      : tr('setup.rulesetModern'),
                ),
                (tr('setup.mapSizeLabel'), MapSizePicker.labelFor(size)),
                (tr('uxl.realms'), '$realms'),
                (
                  tr('online.turnTimeLimit'),
                  hours == null
                      ? tr('online.off')
                      : hours == 168
                      ? tr('online.sevenDays')
                      : '$hours h',
                ),
                (
                  tr('online.warTurnTime'),
                  '${((settings['war_round_timeout'] as int? ?? 600) / 60).round()} min',
                ),
                (
                  tr('setup.warStartYearLabel'),
                  '${settings['war_start_year'] ?? gc.defaultWarStartYear}',
                ),
                (
                  tr('setup.reformationYearLabel'),
                  '${settings['reformation_year'] ?? gc.defaultReformationYear}',
                ),
                (
                  tr('setup.ottomanInvasionLabel'),
                  '${settings['ottoman_year'] ?? gc.defaultOttomanYear}',
                ),
                (tr('setup.aiStrengthLabel'), ai),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "Kriegsbeginn: …" from the preparation's deadline; null once it has
  /// passed — the status line then already says "jeden Moment".
  String? _warStartLine(Map<String, dynamic> view) {
    final raw = view['turn_deadline'] as String?;
    final start = raw == null ? null : DateTime.tryParse(raw);
    if (start == null || !start.isAfter(DateTime.now())) return null;
    return '${tr('online.warStartLabel')}: '
        '${formatWarStartTime(start.millisecondsSinceEpoch)}';
  }

  /// This seat holds no realm any more (an older server sends no
  /// `controlled_slots` — then it never counts as out).
  bool _iAmEliminated(Map<String, dynamic> view) {
    for (final p in (view['players'] as List).cast<Map>()) {
      if (p['player_id'] != widget.service.playerId) continue;
      final controlled = p['controlled_slots'] as List?;
      return controlled != null && controlled.isEmpty;
    }
    return false;
  }

  /// Own realms that may choose a new royal seat right now.
  List<int> _lostSeats(Map<String, dynamic> view) {
    final stateJson = view['state'] as Map?;
    if (stateJson == null) return const [];
    final war = stateJson['activeWar'] as Map?;
    final mine = <int>{
      for (final p in (view['players'] as List).cast<Map>())
        if (p['player_id'] == widget.service.playerId)
          ...(p['controlled_slots'] as List?)?.cast<int>() ??
              [p['dynasty_index'] as int],
    };
    return [
      for (final d
          in (stateJson['pendingDecisions'] as List? ?? const []).cast<Map>())
        if (d['type'] == 'relocateCapital' &&
            mine.contains(d['decidingSlot']) &&
            war?['attackerSlot'] != d['decidingSlot'] &&
            war?['defenderSlot'] != d['decidingSlot'])
          d['decidingSlot'] as int,
    ];
  }

  String _lostSeatLine(Map<String, dynamic> view, int slot) {
    final realm = ((view['state'] as Map)['realms'] as List)
        .cast<Map>()
        .firstWhere((r) => r['slot'] == slot);
    return tr('online.seatLost', {
      'realm': realmName(slot),
      'x': (realm['capitalX'] as int) + 1,
      'y': (realm['capitalY'] as int) + 1,
    });
  }

  /// Opens the read-only realm/map view for this seat while another player
  /// is at the turn. The viewer polls itself meanwhile, so no drama dialog pops
  /// up over it; with [focusSlot] the map opens on that realm.
  /// With [chooseSeatFor] it asks that realm for its new royal seat.
  Future<void> _viewMap(
    Map<String, dynamic> view, {
    int? chooseSeatFor,
    int? focusSlot,
  }) async {
    if (_playing) return; // a double tap must not open two viewers
    final session = OnlineGameSession(
      api: widget.service.api,
      matchId: widget.matchId,
      playerId: widget.service.playerId!,
      view: view,
    );
    final status = _viewerStatus(view);
    _playing = true;
    final play = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MapViewerScreen(
          session: session,
          viewerSlot: chooseSeatFor ?? session.yourSlot,
          focusSlot: focusSlot,
          chooseSeat: chooseSeatFor != null,
          waitingFor: status.waitingFor,
          warStatus: status.warStatus,
          poll: () async {
            final fresh = await session.refresh();
            if (fresh == null) return null;
            if (mounted) setState(() => _view = fresh);
            return _viewerStatus(fresh);
          },
        ),
      ),
    );
    _playing = false;
    _markOwnWarShown(session.state, session.yourSlot);
    if (!mounted) return;
    if (play == true) {
      await _play();
    } else {
      await _refresh();
    }
  }

  ViewerStatus _viewerStatus(Map<String, dynamic> view) {
    if (view['status'] != 'active') {
      return (
        waitingFor: tr('online.gameFinished'),
        warStatus: null,
        yourTurn: false,
      );
    }
    if (view['your_turn'] == true) {
      return (
        waitingFor: null,
        warStatus: null,
        yourTurn: view['update_required'] != true,
      );
    }
    String? waitingFor;
    String? awaitedName;
    final awaitedSlot = view['awaited_slot'] as int?;
    for (final p in (view['players'] as List).cast<Map>()) {
      if (p['player_id'] == view['awaited_player_id']) {
        final name = p['display_name'] as String?;
        awaitedName = name;
        if (name != null && awaitedSlot != null) {
          waitingFor =
              '$name (${realmName(awaitedSlot)}) ${tr('onlineIsPlaying')}';
        }
      }
    }
    // Combatants have the war panel in the viewer instead.
    final warStatus = _iAmWarParticipant(view)
        ? null
        : warStatusLine(
            (view['state'] as Map?)?['activeWar'] as Map?,
            awaitedName: awaitedName,
            awaitedSlot: awaitedSlot,
          );
    return (waitingFor: waitingFor, warStatus: warStatus, yourTurn: false);
  }

  /// Leave/delete this match (mirrors the lobby's per-match action):
  /// the creator deletes a waiting match, otherwise the seat is freed —
  /// in a running game the realm falls to the AI. Always confirmed.
  Future<void> _leave() async {
    final view = _view;
    if (view == null) return;
    final sure = await confirmLeaveMatch(
      context,
      status: view['status'] as String,
      isCreator: view['creator_id'] == widget.service.playerId,
      eliminated: _iAmEliminated(view),
    );
    if (!sure) return;
    try {
      await widget.service.api.leaveMatch(
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  /// Creator only: replace a persistently idle seat with the AI. The
  /// server enforces the same "3 missed turns" guard.
  Future<void> _kick(String targetPlayerId, String label) async {
    final sure = await confirmAction(
      context,
      title: tr('uxl.kickTitle'),
      body: tr('online.kickPlayerBody', {'name': label}),
      confirmLabel: tr('online.kick'),
      destructive: true,
    );
    if (!sure) return;
    try {
      final view = await widget.service.api.kickPlayer(
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
        targetPlayerId: targetPlayerId,
      );
      if (!mounted) return;
      setState(() {
        _view = _keepUpdateFlag(view);
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  Future<void> _start() async {
    try {
      final view = await widget.service.api.startMatch(
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
      );
      if (!mounted) return;
      setState(() {
        _view = _keepUpdateFlag(view);
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  /// The start and kick answers are views the server builds without this
  /// build's version, so their `update_required` is always false: an
  /// outdated build saw "Zug spielen" after the start, and every action of
  /// that turn failed with 426. The flag of the last polled view holds.
  Map<String, dynamic> _keepUpdateFlag(Map<String, dynamic> view) => {
    ...view,
    'update_required': _view?['update_required'] == true,
  };
}
