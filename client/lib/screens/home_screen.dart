import 'dart:async';

import 'package:flutter/material.dart';

import '../app_version.dart';
import '../l10n/strings.dart';
import '../release_notes.dart';
import '../services/api_client.dart';
import '../services/championship_topic.dart';
import '../services/online_service.dart';
import '../services/push_service.dart';
import '../services/save_service.dart';
import '../services/settings_service.dart';
import '../widgets/championship_banner.dart';
import '../widgets/connection_error.dart';
import '../widgets/decisions.dart' show formatWarStartTime;
import '../widgets/war_status.dart';
import '../widgets/whats_new_dialog.dart';
import 'about_screen.dart';
import 'championship_screen.dart';
import 'game_screen.dart';
import 'online_match_screen.dart';
import 'online_screen.dart';
import 'options_screen.dart';
import 'setup_screen.dart';

/// Landing screen: hero header, the primary actions (new local game,
/// online lobby, interactive tutorial), the player's running online
/// matches and the named game slots — resume or delete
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
      PushService.instance?.onMatchOpened(_openOnlineMatch);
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

  Future<void> _openOnlineMatch(String matchId) async {
    final online = _online;
    if (online == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineMatchScreen(service: online, matchId: matchId),
      ),
    );
    _load();
  }

  Future<void> _openGame(String slotName) async {
    final saves = _saves;
    if (saves == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen.resume(slotName: slotName, saves: saves),
      ),
    );
    _load();
  }

  Future<void> _newGame() async {
    final saves = _saves;
    if (saves == null) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => SetupScreen(saves: saves)));
    _load();
  }

  /// Starts the tutorial game (ephemeral — never saved).
  Future<void> _tutorial() async {
    final saves = _saves;
    if (saves == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.tutorial(saves: saves)),
    );
    _load();
  }

  Future<void> _deleteSlot(SaveSlotInfo slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('deleteSlotQuestion', {'name': slot.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          // Error colour: deleting cannot be undone (U19).
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _saves!.delete(slot.name);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
            const SizedBox(height: 24),
            _header(theme),
            const SizedBox(height: 20),
            // The yearly Weltmeisterschaft — only while its sign-up is open.
            ChampionshipBanner(
              key: _championshipBanner,
              // Not just _reloadOnlineMatches: signing up may have created
              // the online profile, which [_online] does not know yet.
              onJoined: _refreshOnline,
            ),
            const SizedBox(height: 8),
            // The two ways to PLAY first (local, online), learning last.
            // Without any save the player is most likely new: the tutorial
            // then leads as the filled button and "Neues Spiel" steps back.
            if (_firstLaunch) ...[
              _tutorialButton(primary: true),
              const SizedBox(height: 10),
              _newGameButton(primary: false),
            ] else
              _newGameButton(primary: true),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: () async {
                await Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const OnlineScreen()));
                if (mounted) await _load();
              },
              icon: const Icon(Icons.cloud),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(tr('online')),
              ),
            ),
            if (!_firstLaunch) ...[
              const SizedBox(height: 10),
              _tutorialButton(primary: false),
            ],
            if (_onlineMatches.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text(tr('onlineGames'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              // A stale list plus a failed refresh: keep the matches, note
              // that they may be out of date.
              if (_onlineError != null)
                ConnectionErrorTile(error: _onlineError!, compact: true),
              for (final m in _onlineMatches) _onlineMatchCard(theme, m),
            ] else if (_onlineError != null) ...[
              const SizedBox(height: 28),
              Text(tr('onlineGames'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              ConnectionErrorTile(
                error: _onlineError!,
                onRetry: _reloadOnlineMatches,
              ),
            ] else if (_onlineLoading) ...[
              const SizedBox(height: 28),
              _onlineLoadingCard(theme),
            ],
            const SizedBox(height: 28),
            if (_saves == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_slots.isEmpty)
              _emptyState(theme)
            else ...[
              Text(tr('savedGames'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final slot in _slots) _slotCard(theme, slot),
            ],
            const SizedBox(height: 16),
            // Small "About" link: description, version and credits.
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
                child: Text(
                  tr('about'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
              ],
            ),
            // Trophy in the top-left corner: the championship hall of fame.
            Positioned(
              top: 0,
              left: 4,
              child: IconButton(
                icon: const Icon(Icons.emoji_events_outlined),
                tooltip: tr('championship.hallOfFame'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ChampionshipScreen(),
                  ),
                ),
              ),
            ),
            // Gear in the top-right corner: the Options sub-menu
            // (language, …) without taking a slot in the button column.
            Positioned(
              top: 0,
              right: 4,
              child: IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: tr('options'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OptionsScreen()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// No saved game (once the list has loaded): a newcomer's home screen.
  bool get _firstLaunch => _saves != null && _slots.isEmpty;

  Widget _newGameButton({required bool primary}) {
    final label = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(tr('newGame')),
    );
    return primary
        ? FilledButton.icon(
            onPressed: _newGame,
            icon: const Icon(Icons.add),
            label: label,
          )
        : OutlinedButton.icon(
            onPressed: _newGame,
            icon: const Icon(Icons.add),
            label: label,
          );
  }

  Widget _tutorialButton({required bool primary}) {
    final label = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(tr('tutorial')),
    );
    return primary
        ? FilledButton.icon(
            onPressed: _tutorial,
            icon: const Icon(Icons.school),
            label: label,
          )
        : OutlinedButton.icon(
            onPressed: _tutorial,
            icon: const Icon(Icons.school),
            label: label,
          );
  }

  Widget _header(ThemeData theme) {
    return Column(
      children: [
        const SizedBox(height: 16),
        // The round app icon (same asset as the launcher icon), decoded at
        // display size instead of the full 512 px (image-cache footprint).
        ClipOval(
          child: Image.asset(
            'assets/icon/icon_small.png',
            width: 88,
            height: 88,
            fit: BoxFit.cover,
            cacheWidth: (88 * MediaQuery.devicePixelRatioOf(context)).round(),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr('appTitle'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            letterSpacing: 2,
            fontWeight: FontWeight.w600,
          ),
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
      padding: const EdgeInsets.symmetric(vertical: 24),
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

  Widget _onlineMatchCard(ThemeData theme, Map<String, dynamic> m) {
    final yourTurn = m['your_turn'] == true;
    final waiting = m['status'] == 'waiting';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: CircleAvatar(
          backgroundColor: yourTurn
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            waiting
                ? Icons.hourglass_top
                : yourTurn
                ? Icons.play_circle
                : Icons.schedule,
            size: 22,
            color: yourTurn
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
        title: Text(
          waiting
              ? '${tr('onlineWaitingForPlayers')} (${m['joined']})'
              : yourTurn
              ? tr('onlineYourTurn')
              : m['war'] != null
              ? warStatusLine(
                      m['war'] as Map,
                      awaitedName: m['awaited_name'] as String?,
                    ) ??
                    tr('onlineInProgress')
              // A server without 'war' in its list.
              : m['awaited_name'] != null
              ? '${m['awaited_name']} ${tr('onlineIsPlaying')}'
              // Nobody awaited: with a running war preparation that is the
              // duel waiting for its (agreed) start — not "other players".
              : m['war_scheduled_at'] != null
              ? '${tr('onlineWarScheduledPrefix')}'
                    '${formatWarStartTime(DateTime.parse(m['war_scheduled_at'] as String).millisecondsSinceEpoch)}'
              : m['war_preparing'] == true
              ? tr('onlineWarPending')
              : tr('onlineInProgress'),
        ),
        subtitle: Text(tr('onlineRoom', {'id': m['id']})),
        onTap: () => _openOnlineMatch(m['id'] as String),
      ),
    );
  }

  Widget _slotCard(ThemeData theme, SaveSlotInfo slot) {
    // Save written by a newer app version: keep it listed (and deletable)
    // but refuse to open it — loading would fail or corrupt the game.
    final needsUpdate = !slot.isSupported;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            needsUpdate ? Icons.system_update : Icons.castle,
            size: 22,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        title: Text(slot.name),
        subtitle: Text(
          needsUpdate
              ? tr('saveNeedsUpdate')
              // Older saves carry no player names — fall back to the count.
              : '${tr('slotSubtitleYear', {'year': slot.year})} · '
                    '${slot.playerNames.isEmpty ? tr('slotSubtitlePlayers', {'n': slot.humanCount}) : slot.playerNames.join(', ')} · '
                    '${formatTimestamp(slot.savedAt.toIso8601String())}',
        ),
        onTap: needsUpdate
            ? () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(tr('saveNeedsUpdate'))))
            : () => _openGame(slot.name),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: tr('delete'),
          onPressed: () => _deleteSlot(slot),
        ),
      ),
    );
  }
}
