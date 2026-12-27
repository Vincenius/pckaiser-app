import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_version.dart';
import '../l10n/strings.dart';
import '../release_notes.dart';
import '../services/api_client.dart';
import '../services/championship_topic.dart';
import '../services/online_service.dart';
import '../services/push_service.dart';
import '../services/save_service.dart';
import '../services/settings_service.dart';
import '../theme/pk_theme.dart';
import '../widgets/championship_banner.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/connection_error.dart';
import '../widgets/lobby_game_row.dart';
import '../widgets/update_banner.dart' show showUpdateHintDialog;
import '../widgets/war_status.dart';
import '../widgets/whats_new_dialog.dart';
import 'about_screen.dart';
import 'achievements_screen.dart';
import 'championship_screen.dart';
import 'game_screen.dart';
import 'online_match_screen.dart';
import 'online_screen.dart';
import 'options_screen.dart';
import 'setup_screen.dart';

/// Landing screen (design review 2026-12-04, M08): logo, a "Weiterspielen"
/// card with the most urgent game, the equal-ranked ways to start
/// (new local game, online lobby, tutorial), the compact championship
/// row, then the running online matches and the named game slots —
/// resume, or delete/leave via the row's ⋮ menu
/// (PROJECT_REQUIREMENTS "Multiple named game slots").
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  SaveService? _saves;
  List<SaveSlotInfo> _slots = const [];
  OnlineService? _online;
  List<Map<String, dynamic>> _onlineMatches = const [];

  /// Last failed online refresh (null = fine) — surfaced as a compact
  /// line so a dead server never reads as "no online games".
  ApiError? _onlineError;
  Timer? _onlinePoll;
  bool _pushWired = false;
  // True while the first online-match fetch is in flight, so the home
  // screen can show a loading hint instead of silently nothing.
  bool _onlineLoading = false;

  /// Reloaded with the rest of the screen (sign-up counts, "you're in").
  final _championshipBanner = GlobalKey<ChampionshipBannerState>();
  bool _championshipChecked = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Shows the release-notes modal once per app version: no notes for this
  /// version, or a version already dismissed, both short-circuit. The
  /// version is marked seen only after the dialog closes, so a crash while
  /// it is open still re-shows it on the next launch.
  ///
  /// A FIRST launch is silently marked as seen instead: "Was ist neu"
  /// makes no sense to somebody who has never played a single turn.
  /// Absent settings alone do not prove a fresh install (a returning
  /// player who never touched the language or the modal has no settings
  /// file either), so the save slots decide: no settings AND no saves.
  Future<void> _maybeShowWhatsNew({required bool hasSaves}) async {
    final settings = SettingsService.instance;
    if (settings == null) return;
    final note = releaseNotesFor(appVersion);
    if (note == null) return;
    if (settings.lastSeenWhatsNewVersion == note.version) return;
    if (!settings.hadStoredSettings && !hasSaves) {
      await settings.markWhatsNewSeen(note.version);
      return;
    }
    if (!mounted) return;
    await showWhatsNewDialog(context, note);
    if (!mounted) return;
    await settings.markWhatsNewSeen(note.version);
  }

  @override
  void dispose() {
    _onlinePoll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final saves = await SaveService.open();
    final slots = await saves.listSlots();
    if (!mounted) return;
    setState(() {
      _saves = saves;
      _slots = slots;
    });
    // Needs the save slots to tell a first launch from a returning player
    // (see [_maybeShowWhatsNew]), so it runs here and not in initState.
    await _maybeShowWhatsNew(hasSaves: slots.isNotEmpty);
    if (!mounted) return;
    // Once per launch: the one-time championship notification question,
    // then converge the device's announcement-topic subscription.
    if (!_championshipChecked) {
      _championshipChecked = true;
      await maybeAskChampionshipConsent(context);
      unawaited(syncChampionshipTopic());
      if (!mounted) return;
    }
    unawaited(_championshipBanner.currentState?.reload());
    await _refreshOnline();
  }

  /// Reloads the online profile (it may have been configured on the
  /// online screen since the last visit), enrols for push once and
  /// fetches the player's matches.
  Future<void> _refreshOnline() async {
    final online = await OnlineService.load();
    if (!mounted) return;
    _online = online;
    if (!online.isConfigured) {
      setState(() {
        _onlineMatches = const [];
        _onlineLoading = false;
      });
      return;
    }
    // Show the loading hint until the first fetch resolves.
    setState(() => _onlineLoading = true);
    if (!_pushWired) {
      _pushWired = true;
      // Permission prompt + token upload (ARCHITECTURE.md "FCM": token
      // updated on launch); taps on a push open the match directly.
      await online.syncPushToken();
      PushService.instance?.onMatchOpened(
        (matchId) => _openOnlineMatch(matchId, fromPush: true),
      );
      // Same foreground polling as the lobby — keeps "your turn" fresh.
      _onlinePoll ??= Timer.periodic(
        const Duration(seconds: 20),
        (_) => _reloadOnlineMatches(),
      );
    }
    await _reloadOnlineMatches();
  }

  Future<void> _reloadOnlineMatches() async {
    final online = _online;
    if (online == null || !online.isConfigured) return;
    try {
      final all = (await online.api.myMatches(online.playerId!))
          .cast<Map>()
          .map((m) => m.cast<String, dynamic>())
          .where((m) => m['status'] != 'finished');
      if (!mounted) return;
      setState(() {
        // Matches where it is your turn first, rest in server order.
        _onlineMatches = [
          ...all.where((m) => m['your_turn'] == true),
          ...all.where((m) => m['your_turn'] != true),
        ];
        _onlineLoading = false;
        _onlineError = null;
      });
    } on ApiError catch (e) {
      // Server unreachable: say so instead of showing an empty "Online-
      // Partien" section (user request 2026-08-08) — silently swallowing
      // it looked exactly like "you have no online games".
      if (mounted) {
        setState(() {
          _onlineLoading = false;
          _onlineError = e;
        });
      }
    } on Object {
      // Unknown failure type: no cause to show — clear a stale ApiError
      // from an earlier refresh rather than mislabeling this one.
      if (mounted) {
        setState(() {
          _onlineLoading = false;
          _onlineError = null;
        });
      }
    }
  }

  /// False once a route covers the home screen. A double tap on a row or
  /// button reaches it again while the first tap's route still animates in
  /// — and opened the same save twice, where the screen left behind kept
  /// playing (and auto-saving) the stale state over the newer one.
  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  /// [fromPush]: opened by a notification tap, which may come while another
  /// screen is on top — that one is not a double tap.
  Future<void> _openOnlineMatch(String matchId, {bool fromPush = false}) async {
    final online = _online;
    if (online == null || !mounted || (!fromPush && !_onTop)) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineMatchScreen(service: online, matchId: matchId),
      ),
    );
    _load();
  }

  Future<void> _openGame(String slotName) async {
    final saves = _saves;
    if (saves == null || !_onTop) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen.resume(slotName: slotName, saves: saves),
      ),
    );
    _load();
  }

  Future<void> _newGame() async {
    final saves = _saves;
    if (saves == null || !_onTop) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => SetupScreen(saves: saves)));
    _load();
  }

  /// Starts the tutorial game (ephemeral — never saved).
  Future<void> _tutorial() async {
    final saves = _saves;
    if (saves == null || !_onTop) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.tutorial(saves: saves)),
    );
    _load();
  }

  Future<void> _deleteSlot(SaveSlotInfo slot) async {
    final confirmed = await confirmAction(
      context,
      title: tr('uxl.deleteSaveTitle'),
      body: tr('uxl.deleteSaveBody', {'name': slot.name}),
      confirmLabel: tr('delete'),
      destructive: true,
    );
    if (confirmed) {
      await _saves!.delete(slot.name);
      _load();
    }
  }

  Future<void> _openOnline() async {
    if (!_onTop) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OnlineScreen()));
    if (mounted) await _load();
  }

  void _copyCode(String id) {
    Clipboard.setData(ClipboardData(text: id));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr('online.roomCodeCopied'))));
  }

  /// Leave (or, as the creator of a waiting match, delete) an online match
  /// right from the main menu — destructive, so always confirmed.
  Future<void> _leaveMatch(Map<String, dynamic> m) async {
    final online = _online;
    if (online == null) return;
    final sure = await confirmLeaveMatch(
      context,
      status: m['status'] as String,
      isCreator: m['is_creator'] == true,
    );
    if (!sure) return;
    try {
      await online.api.leaveMatch(
        matchId: m['id'] as String,
        playerId: online.playerId!,
      );
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    await _reloadOnlineMatches();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final continueCard = _continueCard();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            const SizedBox(height: 24),
            _header(theme),
            const SizedBox(height: 24),
            // ONE filled button per state (design review 2026-12-04, M08):
            // the most urgent game, or — for a newcomer — the tutorial.
            if (continueCard != null) ...[
              continueCard,
              const SizedBox(height: 16),
            ] else if (_firstLaunch) ...[
              _bigButton(
                filled: true,
                icon: Icons.school,
                label: tr('tutorial'),
                onPressed: _tutorial,
              ),
              const SizedBox(height: 10),
            ],
            _bigButton(
              // Only saves this build cannot open: nothing to continue, no
              // newcomer either — the new game leads.
              filled: continueCard == null && !_firstLaunch && _saves != null,
              icon: Icons.add,
              label: tr('newGame'),
              onPressed: _newGame,
            ),
            const SizedBox(height: 10),
            _bigButton(
              filled: false,
              icon: Icons.cloud_outlined,
              label: tr('online'),
              onPressed: _openOnline,
            ),
            if (!_firstLaunch || continueCard != null) ...[
              const SizedBox(height: 4),
              Center(
                child: TextButton.icon(
                  onPressed: _tutorial,
                  icon: const Icon(Icons.school_outlined),
                  label: Text(tr('tutorial')),
                ),
              ),
            ],
            const SizedBox(height: 12),
            // The yearly Weltmeisterschaft — one compact row, only while
            // its sign-up is open; below the main actions so the matches
            // where it is your turn stay above the fold.
            ChampionshipBanner(
              key: _championshipBanner,
              // Not just _reloadOnlineMatches: signing up may have created
              // the online profile, which [_online] does not know yet.
              onJoined: _refreshOnline,
            ),
            // Online matches and local saves stay two sections — same row
            // design, whole row opens, everything else in the ⋮ menu.
            if (_onlineMatches.isNotEmpty) ...[
              const SizedBox(height: 20),
              _sectionTitle(theme, tr('onlineGames')),
              // A stale list plus a failed refresh: keep the matches, note
              // that they may be out of date.
              if (_onlineError != null)
                ConnectionErrorTile(error: _onlineError!, compact: true),
              for (final m in _onlineMatches) _onlineMatchRow(m),
            ] else if (_onlineError != null) ...[
              const SizedBox(height: 20),
              _sectionTitle(theme, tr('onlineGames')),
              ConnectionErrorTile(
                error: _onlineError!,
                onRetry: _reloadOnlineMatches,
              ),
            ] else if (_onlineLoading) ...[
              const SizedBox(height: 20),
              _onlineLoadingCard(theme),
            ],
            const SizedBox(height: 20),
            if (_saves == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_slots.isEmpty)
              _emptyState(theme)
            else ...[
              _sectionTitle(theme, tr('savedGames')),
              for (final slot in _slots) _slotRow(slot),
            ],
            const SizedBox(height: 16),
            // Labelled instead of bare corner icons (design review 01/01).
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AchievementsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.military_tech_outlined),
                  label: Text(tr('ach.title')),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ChampionshipScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.emoji_events_outlined),
                  label: Text(tr('championship.hallOfFame')),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OptionsScreen()),
                  ),
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(tr('options')),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                  icon: const Icon(Icons.info_outline),
                  label: Text(tr('about')),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// No saved game (once the list has loaded): a newcomer's home screen.
  bool get _firstLaunch => _saves != null && _slots.isEmpty;

  /// The most urgent game: an online match where it is the player's turn,
  /// then a running online war, then the last saved local game. Null on a
  /// first start (the tutorial leads then).
  Widget? _continueCard() {
    final active = _onlineMatches.where((m) => m['status'] == 'active');
    final turn = active.where((m) => m['your_turn'] == true).firstOrNull;
    if (turn != null) {
      return LobbyContinueCard(
        title: tr('uxl.yourTurn'),
        subtitle: onlineMatchSubtitle(turn, online: true),
        actionLabel: tr('online.playTurn'),
        actionIcon: Icons.play_arrow,
        onAction: () => _openOnlineMatch(turn['id'] as String),
      );
    }
    final war = active
        .where(
          (m) => switch ((m['war'] as Map?)?['phase']) {
            'rounds' || 'settlement' => true,
            _ => false,
          },
        )
        .firstOrNull;
    if (war != null) {
      return LobbyContinueCard(
        title:
            warStatusLine(
              war['war'] as Map,
              awaitedName: war['awaited_name'] as String?,
            ) ??
            tr('uxl.warRunning'),
        subtitle: onlineMatchSubtitle(war, online: true),
        actionLabel: tr('online.watchWar'),
        actionIcon: Icons.visibility,
        onAction: () => _openOnlineMatch(war['id'] as String),
      );
    }
    final slot = _slots.where((s) => s.isSupported).firstOrNull;
    if (slot != null) {
      return LobbyContinueCard(
        title: slot.name,
        subtitle: _slotSubtitle(slot),
        actionLabel: tr('uxl.resume'),
        actionIcon: Icons.play_arrow,
        onAction: () => _openGame(slot.name),
      );
    }
    return null;
  }

  /// "Neues Spiel", "Online spielen" and the newcomer's tutorial: 52 dp,
  /// full width, filled only when it is the screen's one main action.
  Widget _bigButton({
    required bool filled,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final text = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(label, textAlign: TextAlign.center),
    );
    return filled
        ? FilledButton.icon(onPressed: onPressed, icon: Icon(icon), label: text)
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: text,
          );
  }

  Widget _sectionTitle(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: theme.textTheme.titleMedium),
  );

  Widget _header(ThemeData theme) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const LobbyLogo(),
        const SizedBox(height: 14),
        Text(
          tr('appTitle'),
          textAlign: TextAlign.center,
          style: pkTitle(40, color: context.pk.leinen),
        ),
        const SizedBox(height: 4),
        Text(
          tr('tagline'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _emptyState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Icon(
            Icons.history_edu,
            size: 40,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(tr('noSaves'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            tr('noSavesHint'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _onlineLoadingCard(ThemeData theme) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text(tr('onlineLoading')),
      ),
    );
  }

  Widget _onlineMatchRow(Map<String, dynamic> m) {
    final deletes = m['status'] == 'waiting' && m['is_creator'] == true;
    return LobbyGameRow(
      icon: onlineMatchIcon(m),
      highlight: m['your_turn'] == true,
      title: onlineMatchTitle(m),
      subtitle: onlineMatchSubtitle(m),
      chip: warChipLabel(m['war'] as Map?),
      badgeCount: m['unread_messages'] as int? ?? 0,
      onTap: () => _openOnlineMatch(m['id'] as String),
      actions: [
        LobbyRowAction(
          label: tr('online.copyRoomCode'),
          icon: Icons.copy,
          onSelected: () => _copyCode(m['id'] as String),
        ),
        LobbyRowAction(
          label: deletes ? tr('online.deleteGame') : tr('online.leaveGame'),
          icon: deletes ? Icons.delete_outline : Icons.logout,
          destructive: true,
          onSelected: () => _leaveMatch(m),
        ),
      ],
    );
  }

  String _slotSubtitle(SaveSlotInfo slot) => [
    tr('uxl.kindLocal'),
    tr('slotSubtitleYear', {'year': slot.year}),
    // Older saves carry no player names — fall back to the count.
    if (slot.playerNames.isEmpty)
      tr('slotSubtitlePlayers', {'n': slot.humanCount})
    else
      slot.playerNames.join(', '),
    formatTimestamp(slot.savedAt.toIso8601String()),
  ].join(' · ');

  Widget _slotRow(SaveSlotInfo slot) {
    // Save written by a newer app version: keep it listed (and deletable)
    // but refuse to open it — loading would fail or corrupt the game.
    final needsUpdate = !slot.isSupported;
    return LobbyGameRow(
      icon: Icons.castle_outlined,
      locked: needsUpdate,
      title: slot.name,
      subtitle: needsUpdate ? tr('saveNeedsUpdate') : _slotSubtitle(slot),
      onTap: needsUpdate
          ? () => showUpdateHintDialog(context)
          : () => _openGame(slot.name),
      actions: [
        LobbyRowAction(
          label: tr('delete'),
          icon: Icons.delete_outline,
          destructive: true,
          onSelected: () => _deleteSlot(slot),
        ),
      ],
    );
  }
}
