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
  static const Duration _interval = Duration(seconds: 20);

  late final Timer _timer;
  int _unread = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(_interval, (_) => _load());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (_loading ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _loading = true;
    try {
      final inbox = await widget.api.inbox(widget.matchId, widget.playerId);
      if (mounted) setState(() => _unread = inbox['unread'] as int? ?? 0);
    } on ApiError {
      // The next poll tries again; a missing count must not disturb the game.
    } finally {
      _loading = false;
    }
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
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _unread == 0
        ? tr('messages.title')
        : tr('messages.unread', {'n': _unread}),
    onPressed: _open,
    visualDensity: VisualDensity.compact,
    icon: UnreadBadge(
      count: _unread,
      child: Icon(_unread > 0 ? Icons.mail : Icons.mail_outline),
    ),
  );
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
