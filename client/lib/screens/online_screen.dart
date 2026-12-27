import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart' show tr;
import '../services/api_client.dart';
import '../services/match_setup.dart';
import '../services/online_service.dart';
import '../widgets/championship_banner.dart';
import '../widgets/connection_error.dart';
import '../widgets/lobby_game_row.dart';
import '../widgets/room_card.dart';
import 'online_match_screen.dart';
import 'online_setup_screen.dart';

/// Online lobby (V2): configure the server + name once (a build-time
/// `--dart-define=PCKAISER_SERVER_URL` skips the address step), then
/// create matches, join via match ID and open a match — playing happens
/// on the regular game screen when it is your turn (ARCHITECTURE.md
/// "Turn Flow (online)").
class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key});

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  OnlineService? _service;
  List<dynamic> _matches = const [];

  /// Server-hosted matchmaking rooms (`settings.template`) — always open,
  /// joined without a room code. Shown in their own section.
  List<dynamic> _rooms = const [];

  /// Player-hosted public games.
  List<dynamic> _publicMatches = const [];
  bool _loading = true;

  /// Last failed server call — kept as the typed error so the lobby can
  /// tell "you are offline" from "the server rejected this".
  ApiError? _error;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final service = await OnlineService.load();
    if (!mounted) return;
    setState(() => _service = service);
    if (!service.isConfigured) {
      setState(() => _loading = false);
      return;
    }
    await _reload();
    if (!mounted) return;
    // Clients poll on foreground (no WebSockets in V2's first cut).
    _refresh = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _reload(silent: true),
    );
  }

  bool _reloading = false;

  Future<void> _reload({bool silent = false}) async {
    final service = _service;
    // Callers reload after a request or a pushed route; the lobby may have
    // been closed meanwhile (setState below would run on a dead state).
    if (!mounted || service == null || !service.isConfigured) return;
    // No overlap: on a slow network the 20s poll could otherwise race a
    // running reload and a stale response would win the setState.
    if (_reloading) return;
    _reloading = true;
    if (!silent) setState(() => _loading = true);
    try {
      final matches = await service.api.myMatches(service.playerId!);
      // Open public games anyone may join — best-effort: an older server
      // without the endpoint shouldn't break the player's own match list.
      List<dynamic> public = const [];
      try {
        public = await service.api.publicMatches();
      } on ApiError {
        public = const [];
      }
      if (!mounted) return;
      // Hide public games the player already joined (they appear above).
      final mine = {for (final m in matches.cast<Map>()) m['id']};
      final open = [
        for (final m in public.cast<Map>())
          if (!mine.contains(m['id'])) m,
      ];
      setState(() {
        _matches = matches;
        // Matchmaking rooms are hosted by the server (they carry a template
        // key) and get their own, visually distinct section.
        _rooms = [
          for (final m in open)
            if ((m['settings'] as Map?)?['template'] != null) m,
        ];
        _publicMatches = [
          for (final m in open)
            if ((m['settings'] as Map?)?['template'] == null) m,
        ];
        _error = null;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    } finally {
      _reloading = false;
    }
  }

  Future<void> _configure() async {
    final service = _service;
    if (service == null) return;
    final urlController = TextEditingController(
      text: service.serverUrl ?? 'http://',
    );
    final nameController = TextEditingController(
      text: service.displayName ?? '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Players only ever pick their name — the server address is a
        // dev concern: hidden with a build-time URL, otherwise tucked away
        // under "Erweitert" (design review 2026-12-04, 04/02).
        title: Text(tr('online.choosePlayerName')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLength: 20,
                decoration: InputDecoration(labelText: tr('online.yourName')),
              ),
              if (kEnvServerUrl.isEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  // Nothing to connect to yet: open from the start.
                  initiallyExpanded: service.serverUrl == null,
                  title: Text(tr('uxl.advanced')),
                  children: [
                    TextField(
                      controller: urlController,
                      decoration: InputDecoration(
                        labelText: tr('online.serverAddress'),
                        hintText: 'https://kaiser.example.com',
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('online.connect')),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await service.configure(
        serverUrl: urlController.text.trim(),
        displayName: nameController.text.trim(),
      );
      // First-time setup: ask for notification permission right away and
      // upload the FCM token (ARCHITECTURE.md "FCM").
      await service.syncPushToken();
      if (!mounted) return;
      setState(() {});
      await _reload();
      _refresh ??= Timer.periodic(
        const Duration(seconds: 20),
        (_) => _reload(silent: true),
      );
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  /// Opens the full-screen setup (same design as the local new-game
  /// screen) and pops back with the player's choices — no dialog.
  Future<OnlineSetupResult?> _askSetup(
    OnlineSetupMode mode, {
    String? matchId,
  }) {
    return Navigator.of(context).push<OnlineSetupResult>(
      MaterialPageRoute(
        builder: (_) => OnlineSetupScreen(
          mode: mode,
          displayName: _service?.displayName,
          // Lets the setup screen grey out countries already taken in the
          // match (public join: known id; by-code: looked up once entered).
          api: mode == OnlineSetupMode.host ? null : _service?.api,
          matchId: matchId,
        ),
      ),
    );
  }

  Future<void> _createMatch() async {
    final result = await _askSetup(OnlineSetupMode.host);
    if (result == null) return;
    final setup = result.setup;
    final service = _service!;
    try {
      final view = await service.api.createMatch(
        playerId: service.playerId!,
        settings: setup.settingsJson(),
        setup: setup.setupJson(),
      );
      await _reload();
      if (!mounted) return;
      await _open(view['id'] as String);
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _open(String matchId) async {
    final service = _service;
    // A double tap on a row: the first tap's route is already on top.
    if (service == null || ModalRoute.of(context)?.isCurrent == false) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineMatchScreen(service: service, matchId: matchId),
      ),
    );
    await _reload();
  }

  /// Join via room code — the setup screen asks for code and empire in one.
  Future<void> _joinMatch() async {
    final result = await _askSetup(OnlineSetupMode.joinByCode);
    if (result == null) return;
    await _join(result.roomCode!, result.setup);
  }

  /// Join a public game straight from the open-games list (no code needed).
  Future<void> _joinPublic(String id) async {
    final result = await _askSetup(OnlineSetupMode.joinPublic, matchId: id);
    if (result == null) return;
    await _join(id, result.setup);
  }

  Future<void> _join(String id, MatchSetup setup) async {
    final service = _service!;
    try {
      await service.api.joinMatch(
        matchId: id,
        playerId: service.playerId!,
        setup: setup.setupJson(),
      );
      await _reload();
      if (mounted) await _open(id);
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  /// Leave/delete with a status-appropriate, destructive confirmation: a
  /// waiting match dies with its creator, a running seat falls to the AI.
  Future<void> _leaveMatch(
    String matchId, {
    required String status,
    required bool isCreator,
  }) async {
    final sure = await confirmLeaveMatch(
      context,
      status: status,
      isCreator: isCreator,
    );
    if (!sure) return;
    final service = _service;
    if (service == null) return;
    try {
      await service.api.leaveMatch(
        matchId: matchId,
        playerId: service.playerId!,
      );
      await _reload();
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _service;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('online')),
        actions: [
          IconButton(
            tooltip: kEnvServerUrl.isEmpty
                ? tr('online.serverAndName')
                : tr('online.playerNameTooltip'),
            onPressed: _configure,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: service == null
          ? const Center(child: CircularProgressIndicator())
          : !service.isConfigured
          ? _setupPrompt(theme)
          : _lobby(theme, service),
      // Pinned (like the setup screens' start button): create/join stay
      // reachable however long the match list grows.
      bottomNavigationBar: service != null && service.isConfigured
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: _createMatch,
                    icon: const Icon(Icons.add),
                    label: Text(tr('online.newMatch')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _joinMatch,
                    icon: const Icon(Icons.login),
                    label: Text(tr('online.joinByCode')),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Widget _setupPrompt(ThemeData theme) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_outlined, size: 56),
          const SizedBox(height: 12),
          Text(tr('online.pitchTitle'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(tr('online.pitchBody'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _configure,
            icon: const Icon(Icons.person),
            label: Text(tr('online.choosePlayerName')),
          ),
        ],
      ),
    ),
  );

  Widget _lobby(ThemeData theme, OnlineService service) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_error != null)
            ConnectionErrorTile(error: _error!, onRetry: _reload),
          ListTile(
            title: Text(
              tr('online.signedInAs', {'name': service.displayName}),
              style: theme.textTheme.labelLarge,
            ),
          ),
          // The yearly Weltmeisterschaft, while its sign-up is open.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ChampionshipBanner(onJoined: _reload),
          ),
          const Divider(height: 1),
          if (_matches.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(tr('online.noMatchesYet')),
            ),
          // Title = status, subtitle = room + deadline, war as a chip;
          // the whole row opens, copy/leave sit in the ⋮ menu (04/04).
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [for (final m in _matches.cast<Map>()) _matchRow(m)],
            ),
          ),
          // Server-hosted rooms: no code, no host, automatic start — set
          // apart from the player-hosted games below (widgets/room_card.dart).
          if (_rooms.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                tr('online.officialGames'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            for (final m in _rooms.cast<Map>())
              RoomCard(
                match: m.cast<String, dynamic>(),
                onJoin: () => _joinPublic(m['id'] as String),
              ),
          ],
          if (_publicMatches.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                tr('online.publicGames'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            for (final m in _publicMatches.cast<Map>())
              _publicMatchTile(theme, m),
          ],
        ],
      ),
    );
  }

  Widget _matchRow(Map m) {
    final status = m['status'] as String;
    final deletes = status == 'waiting' && m['is_creator'] == true;
    return LobbyGameRow(
      icon: status == 'waiting' && m['template'] != null
          // A matchmaking room keeps its own icon while it waits, so it is
          // recognizable in the player's list too.
          ? roomIcon(m['template'] as String?)
          : onlineMatchIcon(m),
      highlight: m['your_turn'] == true,
      title: onlineMatchTitle(m),
      subtitle: onlineMatchSubtitle(m),
      chip: warChipLabel(m['war'] as Map?),
      badgeCount: m['unread_messages'] as int? ?? 0,
      onTap: () => _open(m['id'] as String),
      actions: [
        LobbyRowAction(
          label: tr('online.copyRoomCode'),
          icon: Icons.copy,
          onSelected: () {
            Clipboard.setData(ClipboardData(text: m['id'] as String));
            _toast(tr('online.roomCodeCopied'));
          },
        ),
        LobbyRowAction(
          label: deletes ? tr('online.deleteGame') : tr('online.leaveGame'),
          icon: deletes ? Icons.delete_outline : Icons.logout,
          destructive: true,
          onSelected: () => _leaveMatch(
            m['id'] as String,
            status: status,
            isCreator: m['is_creator'] == true,
          ),
        ),
      ],
    );
  }

  Widget _publicMatchTile(ThemeData theme, Map m) {
    final settings = (m['settings'] as Map?)?.cast<String, dynamic>() ?? {};
    final hours = settings['turn_timeout_hours'] as int?;
    final timer = hours == null
        ? tr('online.noTimeLimit')
        : hours == 168
        ? tr('online.sevenDaysPerTurn')
        : tr('online.hoursPerTurn', {'hours': hours});
    final host = m['creator_name'] as String?;
    return ListTile(
      leading: const Icon(Icons.public),
      title: Text(
        host != null
            ? tr('online.gameBy', {'name': host})
            : tr('online.openGame'),
      ),
      subtitle: Text(
        '${tr('onlineRoom', {'id': m['id']})} · '
        '${tr('online.joinedCount', {'n': m['joined']})} · $timer',
      ),
      trailing: OutlinedButton(
        onPressed: () => _joinPublic(m['id'] as String),
        child: Text(tr('online.join')),
      ),
      onTap: () => _joinPublic(m['id'] as String),
    );
  }
}
