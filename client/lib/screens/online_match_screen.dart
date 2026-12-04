import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart' as gc;

import '../game/realm_palette.dart';
import '../l10n/labels.dart' show realmName, rulerLabel;
import '../l10n/strings.dart' show formatTimestamp, tr;
import '../services/api_client.dart';
import '../services/online_game_session.dart';
import '../services/online_service.dart';
import '../state/game_controller.dart';
import '../state/drama_memory.dart';
import '../widgets/connection_error.dart';
import '../widgets/decisions.dart'
    show decisionNeedsMap, formatWarStartTime, promptDecisionsFor;
import '../widgets/event_feed.dart'
    show isForeignWarNews, showDramaPopupsFor, showWarNews;
import '../widgets/war_status.dart';
import '../widgets/message_button.dart';
import '../widgets/room_card.dart'
    show formatCountdown, roomIcon, roomStartLine, roomSummary, roomTitle;
import '../widgets/update_banner.dart';
import '../widgets/waiting_overview.dart';
import 'game_screen.dart';
import 'map_viewer_screen.dart';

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
      'realmOverrun',
      'rulerCaptured',
      'playerKicked',
      'internalStrife',
      'bankruptcy',
      'islamicSuccessionCrisis',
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
      (d) => mine.contains(d.decidingSlot) &&
          !_postponedDecisions.contains(d.id),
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
    _playing = true;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.online(session: session)),
    );
    _playing = false;
    _markOwnWarShown(session.state, session.yourSlot);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = _view;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('online.matchTitle')),
        actions: [
          MessageButton(
            api: widget.service.api,
            matchId: widget.matchId,
            playerId: widget.service.playerId!,
            onOpenChanged: (open) {
              _playing = open;
              if (!open && mounted) _refresh();
            },
          ),
          IconButton(
            tooltip: tr('online.refresh'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          if (view != null)
            IconButton(
              tooltip:
                  view['status'] == 'waiting' &&
                      view['creator_id'] == widget.service.playerId
                  ? tr('online.deleteGame')
                  : tr('online.leaveGame'),
              onPressed: _leave,
              icon: Icon(
                view['status'] == 'waiting' &&
                        view['creator_id'] == widget.service.playerId
                    ? Icons.delete_outline
                    : Icons.logout,
              ),
            ),
        ],
      ),
      body: view == null
          ? (_error == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    children: [
                      ConnectionErrorTile(error: _error!, onRetry: _fetchView),
                    ],
                  ))
          : _body(theme, view),
      bottomNavigationBar: view == null ? null : _bottomBar(view),
    );
  }

  Widget _body(ThemeData theme, Map<String, dynamic> view) {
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
    final template =
        ((view['settings'] as Map?)?['template']) as String?;
    final roomSeats = view['seats'] as int? ?? 0;
    final awaitedPid = view['awaited_player_id'];
    // War context for the status card (see [_activeTitle]); the deadline
    // label below also flips to "Kriegsbeginn" during the preparation.
    final warJson = (view['state'] as Map?)?['activeWar'] as Map?;
    final warPreparing = warJson?['phase'] == 'preparation';

    // One row PER controlled realm, so a seat holding several realms (control
    // follows the ruler after a conquest/inheritance) appears at each realm's
    // own turn position. Within a game year the seats play in SLOT order
    // (realm 1 → 30), not join order, so the rows are sorted by slot once the
    // game has started. Eliminated seats (no realm) get a single trailing row.
    // Before the start every seat controls only its home realm → one row each.
    final rows =
        <
          ({
            int slot,
            String realm,
            String? name,
            String? ruler,
            String? playerId,
            int idleTurns,
            bool isYou,
            bool isAwaited,
            int? turnsAhead,
          })
        >[];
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
    final awaitedVisible = rows.any((row) => row.isAwaited);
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
          ConnectionErrorTile(error: _error!, onRetry: _fetchView),
        if (!active)
        Card(
          child: ListTile(
            leading: Icon(switch (status) {
              'waiting' when template != null => roomIcon(template),
              'waiting' => Icons.hourglass_top,
              _ => Icons.emoji_events,
            }),
            title: Text(switch (status) {
              // A template key only a NEWER server knows has no local name —
              // fall back like RoomCard does instead of rendering "null".
              'waiting' when template != null =>
                '${roomTitle(template) ?? tr('online.openGame')} · '
                    '${tr('online.seatsOf', {'n': players.length, 'max': roomSeats})}',
              // An older server sends no seat cap: keep the plain count.
              'waiting' => switch (view['seat_cap']) {
                final int cap => tr('online.waitingSeats', {
                  'n': players.length,
                  'max': cap,
                }),
                _ => tr('online.waitingJoined', {'n': players.length}),
              },
              _ =>
                view['winner'] == widget.service.playerId
                    ? tr('online.victoryFinished')
                    : tr('online.gameFinished'),
            }),
            subtitle: status == 'waiting' && template != null
                ? Text(roomStartLine(
                    joined: players.length,
                    seats: roomSeats,
                    autoStartAt: view['auto_start_at'] as String?,
                  ))
                : null,
          ),
        ),
        if (status == 'waiting') _settingsCard(theme, view, players),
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
          const SizedBox(height: 8),
          Text(tr('online.shareRoomCode')),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SelectableText(
                view['id'] as String? ?? widget.matchId,
                style: theme.textTheme.headlineMedium?.copyWith(
                  letterSpacing: 6,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                tooltip: tr('online.copyRoomCode'),
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(
                      text: view['id'] as String? ?? widget.matchId,
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr('online.roomCodeCopied'))),
                  );
                },
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '${started ? tr('online.turnOrder') : tr('online.players')}'
          '${state == null ? '' : ' · ${tr('game.anno', {'year': state.year})}'}',
          style: theme.textTheme.titleSmall,
        ),
        if (active && !awaitedVisible)
          Text(
            [
              awaitedName == null
                  ? tr('onlineInProgress')
                  : '$awaitedName ${tr('onlineIsPlaying')}',
              if (timeLeft != null) tr('online.timeLeft', {'time': timeLeft}),
            ].join(' · '),
          ),
        for (final r in rows)
          if (shown(
            r.isAwaited ||
                r.isYou ||
                mayKick(r.idleTurns, r.isYou, r.playerId),
          ))
            Material(
              color: r.isAwaited
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: active && !yourTurn && state != null
                    ? () => _viewMap(view, focusSlot: r.slot)
                    : null,
                leading: r.isAwaited
                    ? Icon(
                        Icons.play_circle,
                        color: theme.colorScheme.onPrimaryContainer,
                      )
                    : started
                    ? CircleAvatar(
                        radius: 6,
                        backgroundColor: RealmPalette.colorFor(
                          r.slot,
                          state: state,
                        ),
                      )
                    : const Icon(Icons.person, size: 18),
                minLeadingWidth: 24,
                title: Text(
                  '${r.name != null ? '${r.name} — ' : ''}'
                  '${r.realm}${r.isYou ? tr('online.youSuffix') : ''}',
                  style: r.isAwaited || r.isYou
                      ? TextStyle(
                          fontWeight: FontWeight.bold,
                          color: r.isAwaited
                              ? theme.colorScheme.onPrimaryContainer
                              : null,
                        )
                      : null,
                ),
                subtitle: switch ([
                  ?r.ruler,
                  if (r.isAwaited)
                    r.isYou ? tr('onlineYourTurn') : tr('onlineIsPlaying'),
                  if (r.isAwaited && timeLeft != null)
                    tr('online.timeLeft', {'time': timeLeft}),
                  if (r.turnsAhead case final n? when !r.isAwaited)
                    n <= 1
                        ? tr('online.youAreNext')
                        : tr('online.turnsAhead', {'n': n}),
                  if (r.idleTurns >= 3)
                    tr('online.idleTurns', {'n': r.idleTurns}),
                ]) {
                  final parts when parts.isNotEmpty => Text(
                    parts.join(' · '),
                    style: r.isAwaited
                        ? TextStyle(
                            color: theme.colorScheme.onPrimaryContainer,
                          )
                        : null,
                  ),
                  _ => null,
                },
                trailing: mayKick(r.idleTurns, r.isYou, r.playerId)
                    ? TextButton.icon(
                        icon: const Icon(Icons.person_off, size: 18),
                        label: Text(tr('online.kick')),
                        onPressed: () => _kick(r.playerId!, r.name ?? r.realm),
                      )
                    : null,
              ),
            ),
        for (final r in eliminated)
          if (shown(r.isYou))
            ListTile(
              dense: true,
              leading: const Icon(Icons.person_off, size: 18),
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
        const SizedBox(height: 16),
        // The creator opens the game once everyone joined — no fixed
        // player count; nobody can join after the start.
        if (status == 'waiting' &&
            view['creator_id'] == widget.service.playerId) ...[
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.flag),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(tr('online.startGame')),
            ),
          ),
          if (players.length == 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('online.soloStartHint'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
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
            child: Text(
              tr('online.waitForHost'),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  /// Play or map button, always in reach below the scrolling list.
  Widget? _bottomBar(Map<String, dynamic> view) {
    if (view['status'] != 'active') return null;
    final yourTurn = view['your_turn'] == true;
    final Widget button;
    if (yourTurn) {
      if (view['update_required'] == true) return null;
      button = FilledButton.icon(
        onPressed: _play,
        icon: const Icon(Icons.play_arrow),
        label: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(tr('online.playTurn')),
        ),
      );
    } else {
      if (view['state'] == null) return null;
      // During a war preparation of this seat the troops are lined up there.
      final deploy =
          (view['state'] as Map)['activeWar']?['phase'] == 'preparation' &&
          _iAmWarParticipant(view);
      final warPhase = (view['state'] as Map)['activeWar']?['phase'];
      // An own war being fought is watched on the play screen, which
      // unlocks by itself as soon as it is this seat's turn.
      if ((warPhase == 'rounds' || warPhase == 'settlement') &&
          _iAmWarParticipant(view) &&
          view['update_required'] != true) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: FilledButton.icon(
              onPressed: _watchWar,
              icon: const Icon(Icons.visibility),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(tr('online.watchWar')),
              ),
            ),
          ),
        );
      }
      button = OutlinedButton.icon(
        onPressed: () => _viewMap(view),
        icon: Icon(deploy ? Icons.gavel : Icons.map_outlined),
        label: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            deploy
                ? tr('online.warPrepDeploy')
                : tr('online.viewRealmAndMap'),
          ),
        ),
      );
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: button,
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
            electorIds: (state['kurfuerstenIds'] as List?)?.cast<int>() ??
                const [],
          );
        }
      }
    }
    return null;
  }

  /// What the host chose, so joiners know what they signed up for.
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
            Text(
              roomSummary({...settings, 'realm_count': realms}),
            ),
            Text(
              tr('online.settingsRules', {
                'war': settings['war_start_year'] ?? 1010,
                'reformation': settings['reformation_year'] ?? 1020,
                'ottoman': settings['ottoman_year'] ?? 1040,
                'ai': ai,
              }),
            ),
            if (host != null) Text(tr('online.hostLine', {'name': host})),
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
      for (final d in (stateJson['pendingDecisions'] as List? ?? const [])
          .cast<Map>())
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
  /// in a running game the realm falls to the AI.
  Future<void> _leave() async {
    final view = _view;
    if (view == null) return;
    final status = view['status'] as String;
    final deletes =
        status == 'waiting' && view['creator_id'] == widget.service.playerId;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(deletes ? tr('online.deleteGameQ') : tr('online.leaveGameQ')),
        content: Text(switch (status) {
          'waiting' when deletes => tr('online.deleteWaitingBody'),
          'waiting' => tr('online.leaveWaitingBody'),
          // Nothing left for the computer to take over.
          'active' when _iAmEliminated(view) =>
            tr('online.leaveEliminatedBody'),
          'active' => tr('online.leaveActiveBody'),
          _ => tr('online.removeFinishedBody'),
        }),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr(deletes ? 'delete' : 'online.leave')),
          ),
        ],
      ),
    );
    if (sure != true) return;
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
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('online.kickPlayerQ')),
        content: Text(tr('online.kickPlayerBody', {'name': label})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('online.kick')),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      final view = await widget.service.api.kickPlayer(
        matchId: widget.matchId,
        playerId: widget.service.playerId!,
        targetPlayerId: targetPlayerId,
      );
      if (!mounted) return;
      setState(() {
        _view = view;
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
        _view = view;
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }
}
