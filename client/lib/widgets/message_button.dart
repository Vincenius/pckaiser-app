import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../screens/messages_screen.dart';
import '../services/api_client.dart';

/// Letter icon with the number of unread messages of one online match.
class MessageButton extends StatefulWidget {
  const MessageButton({
    super.key,
    required this.api,
    required this.matchId,
    required this.playerId,
    this.onOpenChanged,
  });

  final ApiClient api;
  final String matchId;
  final String playerId;

  /// The host pauses its own popups and polls while messages are open.
  final void Function(bool open)? onOpenChanged;

  @override
  State<MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends State<MessageButton> {
  late final UnreadMessages _unread = UnreadMessages.acquire(
    widget.api,
    widget.matchId,
    widget.playerId,
  );

  @override
  void dispose() {
    _unread.release();
    super.dispose();
  }

  Future<void> _open() async {
    widget.onOpenChanged?.call(true);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MessagesScreen(
          api: widget.api,
          matchId: widget.matchId,
          playerId: widget.playerId,
        ),
      ),
    );
    widget.onOpenChanged?.call(false);
    await _unread.refresh();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: _unread,
    builder: (context, unread, _) => IconButton(
      tooltip: unread == 0
          ? tr('messages.title')
          : tr('messages.unread', {'n': unread}),
      onPressed: _open,
      visualDensity: VisualDensity.compact,
      icon: UnreadBadge(
        count: unread,
        child: Icon(unread > 0 ? Icons.mail : Icons.mail_outline),
      ),
    ),
  );
}

/// The unread count of one match for one player, shared by every
/// [MessageButton] of that match. Each button used to poll on its own, so a
/// button on a route below the chat kept its old count after reading.
class UnreadMessages extends ValueNotifier<int> {
  UnreadMessages._(this._api, this.matchId, this.playerId) : super(0);

  static const Duration interval = Duration(seconds: 20);
  static final Map<String, UnreadMessages> _shared = {};

  static String _key(String matchId, String playerId) => '$matchId/$playerId';

  /// The count for [matchId]; polls while at least one holder is left.
  /// Pair every call with [release].
  static UnreadMessages acquire(
    ApiClient api,
    String matchId,
    String playerId,
  ) {
    final unread = _shared.putIfAbsent(
      _key(matchId, playerId),
      () => UnreadMessages._(api, matchId, playerId),
    );
    if (unread._holders++ == 0) {
      unread._timer = Timer.periodic(interval, (_) => unread.refresh());
      // Polls skip the background, so catch up when the app comes back.
      unread._lifecycle = AppLifecycleListener(onResume: unread.refresh);
      unread.refresh();
    }
    return unread;
  }

  /// Takes a count the messages screen just loaded, so every button shows
  /// it without waiting for the next poll.
  static void report(String matchId, String playerId, int unread) =>
      _shared[_key(matchId, playerId)]?.value = unread;

  /// Asks the server again, e.g. right after a conversation was read.
  static Future<void> refreshFor(String matchId, String playerId) async =>
      _shared[_key(matchId, playerId)]?.refresh();

  final ApiClient _api;
  final String matchId;
  final String playerId;
  int _holders = 0;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _loading = false;

  /// A refresh asked for while one runs: that one may carry the count from
  /// before the reading.
  bool _again = false;

  void release() {
    if (--_holders > 0) return;
    _timer?.cancel();
    _lifecycle?.dispose();
    _shared.remove(_key(matchId, playerId));
    dispose();
  }

  Future<void> refresh() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    try {
      do {
        _again = false;
        final inbox = await _api.inbox(matchId, playerId);
        if (_holders > 0) value = inbox['unread'] as int? ?? 0;
      } while (_again && _holders > 0);
    } on ApiError {
      // The next poll tries again; a missing count must not disturb the game.
    } finally {
      _loading = false;
    }
  }
}

class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: count > 0,
    label: Text(count > 99 ? '99+' : '$count'),
    child: child,
  );
}
