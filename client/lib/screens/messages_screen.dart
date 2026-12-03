import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/labels.dart' show realmName;
import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../services/settings_service.dart';
import '../widgets/connection_error.dart';
import '../widgets/message_button.dart' show UnreadBadge;

/// The players of a match to write to, unread conversations first.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({
    super.key,
    required this.api,
    required this.matchId,
    required this.playerId,
  });

  final ApiClient api;
  final String matchId;
  final String playerId;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<Map<String, dynamic>>? _contacts;
  ApiError? _error;
  late final Timer _timer;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final inbox = await widget.api.inbox(widget.matchId, widget.playerId);
      final contacts = [
        for (final c in inbox['contacts'] as List)
          (c as Map).cast<String, dynamic>(),
      ];
      contacts.sort((a, b) {
        final unread = (b['unread'] as int).compareTo(a['unread'] as int);
        if (unread != 0) return unread;
        final last = (b['last_at'] as String? ?? '').compareTo(
          a['last_at'] as String? ?? '',
        );
        if (last != 0) return last;
        return (a['name'] as String).compareTo(b['name'] as String);
      });
      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _error = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _loading = false;
    }
  }

  Future<void> _open(Map<String, dynamic> contact) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ConversationScreen(
          api: widget.api,
          matchId: widget.matchId,
          playerId: widget.playerId,
          ref: contact['ref'] as String,
          name: contact['name'] as String,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts;
    return Scaffold(
      appBar: AppBar(title: Text(tr('messages.title'))),
      body: SafeArea(
        child: ListView(
          children: [
            if (_error != null)
              ConnectionErrorTile(error: _error!, onRetry: _load),
            if (contacts == null && _error == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (contacts != null && contacts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('messages.noPlayers')),
              ),
            for (final c in contacts ?? const <Map<String, dynamic>>[])
              ListTile(
                leading: UnreadBadge(
                  count: c['unread'] as int,
                  child: Icon(
                    c['blocked'] == true ? Icons.block : Icons.person,
                  ),
                ),
                title: Text(
                  c['slot'] == null
                      ? c['name'] as String
                      : '${c['name']} (${realmName(c['slot'] as int)})',
                ),
                subtitle: c['blocked'] == true
                    ? Text(tr('messages.blocked'))
                    : c['last'] == null
                    ? null
                    : Text(
                        c['last'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _open(c),
              ),
          ],
        ),
      ),
    );
  }
}

/// The private conversation with one player.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.api,
    required this.matchId,
    required this.playerId,
    required this.ref,
    required this.name,
  });

  final ApiClient api;
  final String matchId;
  final String playerId;

  /// The other player's stand-in id.
  final String ref;
  final String name;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  static const int _maxLength = 500;

  final TextEditingController _text = TextEditingController();
  List<Map<String, dynamic>>? _messages;
  bool _blocked = false;
  bool _sending = false;
  bool _loading = false;
  ApiError? _error;

  /// Raised by every change of this device: a poll that started before it
  /// must not bring the old list back.
  int _changes = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer.cancel();
    _text.dispose();
    super.dispose();
  }

  void _take(Map<String, dynamic> thread) {
    if (!mounted) return;
    setState(() {
      _blocked = thread['blocked'] == true;
      _messages = [
        for (final m in thread['messages'] as List)
          (m as Map).cast<String, dynamic>(),
      ];
      _error = null;
    });
  }

  Future<void> _load() async {
    // Reading marks messages as read, so not while the app is in the back.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (_loading ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _loading = true;
    final changes = _changes;
    try {
      final thread = await widget.api.conversation(
        widget.matchId,
        widget.playerId,
        widget.ref,
      );
      if (changes == _changes) _take(thread);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _loading = false;
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _acceptRules() async {
    final settings = SettingsService.instance;
    if (settings?.chatRulesAccepted ?? false) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('messages.rulesTitle')),
        content: Text(tr('messages.rulesBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('messages.rulesAccept')),
          ),
        ],
      ),
    );
    if (ok == true) await settings?.acceptChatRules();
    return ok == true;
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    if (!await _acceptRules() || !mounted) return;
    setState(() => _sending = true);
    _changes++;
    try {
      final thread = await widget.api.sendMessage(
        matchId: widget.matchId,
        playerId: widget.playerId,
        ref: widget.ref,
        text: text,
      );
      _changes++;
      if (!mounted) return;
      _text.clear();
      _take(thread);
    } on ApiError catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _setBlocked(bool blocked) async {
    _changes++;
    try {
      final thread = await widget.api.blockPlayer(
        matchId: widget.matchId,
        playerId: widget.playerId,
        ref: widget.ref,
        blocked: blocked,
      );
      _changes++;
      _take(thread);
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _report({int? messageId}) async {
    final report = await showDialog<({String reason, String comment})>(
      context: context,
      builder: (_) => ReportDialog(name: widget.name),
    );
    if (report == null) return;
    try {
      await widget.api.reportPlayer(
        matchId: widget.matchId,
        playerId: widget.playerId,
        ref: widget.ref,
        reason: report.reason,
        comment: report.comment,
        messageId: messageId,
      );
      _toast(tr('messages.reported'));
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messages = _messages;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (choice) => switch (choice) {
              'report' => _report(),
              _ => _setBlocked(!_blocked),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'report',
                child: Text(tr('messages.reportPlayer')),
              ),
              PopupMenuItem(
                value: 'block',
                child: Text(
                  tr(_blocked ? 'messages.unblock' : 'messages.block'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_error != null)
              ConnectionErrorTile(error: _error!, onRetry: _load),
            Expanded(
              child: messages == null
                  ? (_error == null
                        ? const Center(child: CircularProgressIndicator())
                        : const SizedBox.shrink())
                  : messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('messages.empty', {'name': widget.name}),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: messages.length,
                      itemBuilder: (_, i) =>
                          _bubble(theme, messages[messages.length - 1 - i]),
                    ),
            ),
            if (_blocked)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(child: Text(tr('messages.youBlocked'))),
                    TextButton(
                      onPressed: () => _setBlocked(false),
                      child: Text(tr('messages.unblock')),
                    ),
                  ],
                ),
              )
            else
              _input(),
          ],
        ),
      ),
    );
  }

  Widget _input() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            maxLength: _maxLength,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr('messages.hint'),
              border: const OutlineInputBorder(),
              isDense: true,
              counterText: '',
            ),
          ),
        ),
        IconButton(
          tooltip: tr('messages.send'),
          onPressed: _sending ? null : _send,
          icon: const Icon(Icons.send),
        ),
      ],
    ),
  );

  Widget _bubble(ThemeData theme, Map<String, dynamic> message) {
    final mine = message['mine'] == true;
    final colors = theme.colorScheme;
    final foreground = mine ? colors.onPrimaryContainer : colors.onSurface;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Card(
          color: mine
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onLongPress: mine
                ? null
                : () => _report(messageId: message['id'] as int),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message['text'] as String,
                    style: TextStyle(color: foreground),
                  ),
                  Text(
                    formatTimestamp(message['at'] as String),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reason and optional comment of a report.
class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key, required this.name});

  final String name;

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  /// Keep in sync with the server's `MessageService.reasons`.
  static const List<String> _reasons = [
    'insult',
    'hate',
    'sexual',
    'threat',
    'spam',
    'name',
    'other',
  ];

  final TextEditingController _comment = TextEditingController();
  String _reason = _reasons.first;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('messages.reportTitle', {'name': widget.name})),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('messages.reportBody', {'name': widget.name})),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            items: [
              for (final r in _reasons)
                DropdownMenuItem(
                  value: r,
                  child: Text(tr('messages.reason.$r')),
                ),
            ],
            onChanged: (r) => setState(() => _reason = r ?? _reason),
          ),
          TextField(
            controller: _comment,
            maxLength: 500,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(
              labelText: tr('messages.reportComment'),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (
          reason: _reason,
          comment: _comment.text.trim(),
        )),
        child: Text(tr('messages.report')),
      ),
    ],
  );
}
