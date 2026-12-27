import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/labels.dart' show realmName;
import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../services/settings_service.dart';
import '../theme/pk_theme.dart';
import '../widgets/connection_error.dart';
import '../widgets/message_button.dart' show UnreadBadge, UnreadMessages;
import '../widgets/message_reactions.dart';

/// `ref` of the conversation with every seat ("An alle"), as on the server.
const String groupRef = 'all';

/// "An alle" on top, then the players of a match in turn order. A fixed
/// order: sorting by the last message made testers write to the wrong one.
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

  /// "An alle"; null from a server without it.
  Map<String, dynamic>? _group;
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
      // Former seats (no order) last.
      contacts.sort((a, b) {
        final oa = a['order'] as int?, ob = b['order'] as int?;
        if ((oa == null) != (ob == null)) return oa == null ? 1 : -1;
        final order = (oa ?? 0).compareTo(ob ?? 0);
        if (order != 0) return order;
        return (a['name'] as String).compareTo(b['name'] as String);
      });
      UnreadMessages.reportInbox(widget.matchId, widget.playerId, inbox);
      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _group = (inbox['group'] as Map?)?.cast<String, dynamic>();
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
          slot: contact['slot'] as int?,
          players: contact['ref'] == groupRef
              ? contact['players'] as int? ?? 0
              : null,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _groupTile(Map<String, dynamic> group) {
    final last = group['last'] as String?;
    final by = group['last_name'] as String?;
    return ListTile(
      leading: UnreadBadge(
        count: group['unread'] as int? ?? 0,
        child: const Icon(Icons.groups),
      ),
      title: Text(tr('messages.groupTitle', {'n': group['players']})),
      subtitle: last == null
          ? null
          : Text(
              by == null ? last : '$by: $last',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      onTap: () => _open({...group, 'name': tr('messages.group')}),
    );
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
            if (contacts != null && contacts.isNotEmpty && _group != null)
              _groupTile(_group!),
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

/// The private conversation with one player, or "An alle".
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.api,
    required this.matchId,
    required this.playerId,
    required this.ref,
    required this.name,
    this.slot,
    this.players,
  });

  final ApiClient api;
  final String matchId;
  final String playerId;

  /// The other player's stand-in id.
  final String ref;
  final String name;

  /// The other player's realm, named next to them; null when unknown.
  final int? slot;

  /// Seats of the match in "An alle"; null in a private conversation.
  final int? players;

  bool get group => players != null;

  /// "Bernd (Böhmen)": a tester wrote to the wrong player twice, so the
  /// recipient is named with the realm wherever the message is typed.
  String get recipient => slot == null ? name : '$name (${realmName(slot!)})';

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  static const int _maxLength = 500;

  final TextEditingController _text = TextEditingController();
  List<Map<String, dynamic>>? _messages;
  late int _players = widget.players ?? 0;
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
    final messages = [
      for (final m in thread['messages'] as List)
        (m as Map).cast<String, dynamic>(),
    ];
    // Reading marked new messages as read: update the badges at once.
    final before = _messages;
    if (before == null ||
        (messages.isNotEmpty &&
            (before.isEmpty || before.last['id'] != messages.last['id']))) {
      UnreadMessages.refreshFor(widget.matchId, widget.playerId);
    }
    setState(() {
      _blocked = thread['blocked'] == true;
      _players = thread['players'] as int? ?? _players;
      _messages = messages;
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

  /// The chat rules were confirmed on this device. Until then they stand
  /// as a hint inside the chat — read BEFORE typing, never a dialog that
  /// blocks the first send (design review 2026-12-04, 14/23).
  late bool _rulesAccepted =
      SettingsService.instance?.chatRulesAccepted ?? false;

  Future<void> _acceptRules() async {
    if (_rulesAccepted) return;
    setState(() => _rulesAccepted = true);
    await SettingsService.instance?.acceptChatRules();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    // Sending under the visible rules hint counts as agreeing to them.
    await _acceptRules();
    if (!mounted) return;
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

  /// [ref] and [name] name the sender of a message in "An alle".
  Future<void> _report({int? messageId, String? ref, String? name}) async {
    final report = await showDialog<({String reason, String comment})>(
      context: context,
      builder: (_) =>
          ReportDialog(name: name ?? widget.name, group: widget.group),
    );
    if (report == null) return;
    try {
      await widget.api.reportPlayer(
        matchId: widget.matchId,
        playerId: widget.playerId,
        ref: ref ?? widget.ref,
        reason: report.reason,
        comment: report.comment,
        messageId: messageId,
      );
      _toast(tr('messages.reported'));
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  /// Not while blocked, and not on a server without reactions.
  bool _canReact(Map<String, dynamic> message) =>
      !_blocked && message['reactions'] != null;

  Future<void> _react(Map<String, dynamic> message, String? emoji) async {
    _changes++;
    try {
      final thread = await widget.api.reactToMessage(
        matchId: widget.matchId,
        playerId: widget.playerId,
        ref: widget.ref,
        messageId: message['id'] as int,
        emoji: emoji,
      );
      _changes++;
      _take(thread);
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  /// Long press: react to any message; report the others', and in "An alle"
  /// block their sender.
  Future<void> _messageMenu(Map<String, dynamic> message) async {
    final mine = message['mine'] == true;
    final name = message['name'] as String? ?? '?';
    final reacted = myReaction(message);
    String? picked;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_canReact(message))
                QuickReactions(
                  mine: reacted,
                  onSelected: (emoji) {
                    picked = emoji;
                    Navigator.pop(context, 'react');
                  },
                  onMore: () => Navigator.pop(context, 'more'),
                ),
              if (!mine)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(tr('messages.report')),
                  onTap: () => Navigator.pop(context, 'report'),
                ),
              if (!mine && widget.group)
                ListTile(
                  leading: const Icon(Icons.block),
                  title: Text(tr('messages.blockName', {'name': name})),
                  onTap: () => Navigator.pop(context, 'block'),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'more') picked = await pickEmoji(context);
    if (choice == 'react' || choice == 'more') {
      if (picked == null || !mounted) return;
      // The chosen one again takes it back.
      await _react(message, picked == reacted ? null : picked);
      return;
    }
    if (!widget.group) {
      await _report(messageId: message['id'] as int);
      return;
    }
    final ref = message['ref'] as String?;
    if (ref == null) return;
    if (choice == 'report') {
      await _report(messageId: message['id'] as int, ref: ref, name: name);
    } else if (choice == 'block') {
      _changes++;
      try {
        await widget.api.blockPlayer(
          matchId: widget.matchId,
          playerId: widget.playerId,
          ref: ref,
          blocked: true,
        );
        _toast(tr('messages.blockedName', {'name': name}));
      } on ApiError catch (e) {
        _toast(e.message);
      }
      _changes++;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messages = _messages;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.group
              ? tr('messages.groupTitle', {'n': _players})
              : tr('messages.to', {'name': widget.recipient}),
        ),
        actions: [
          if (!widget.group)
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
                  : ListView(
                      // Newest at the bottom, next to the input; the rules
                      // hint sits right above the input until confirmed.
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      children: [
                        if (!_rulesAccepted) _rulesHint(theme),
                        if (messages.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              widget.group
                                  ? tr('messages.groupEmpty')
                                  : tr('messages.empty', {'name': widget.name}),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        for (final m in messages.reversed) _bubble(theme, m),
                      ],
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

  Widget _rulesHint(ThemeData theme) {
    final pk = context.pk;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: pk.kobaltGrund,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: pk.kobalt.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: pk.kobalt),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('messages.rulesTitle'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: pk.leinen,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              tr('messages.rulesBody'),
              style: theme.textTheme.bodyMedium?.copyWith(color: pk.leinen),
            ),
            const SizedBox(height: 4),
            Text(
              tr('uxl.rulesBySending'),
              style: theme.textTheme.bodySmall?.copyWith(color: pk.leinenMatt),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _acceptRules,
                child: Text(tr('uxl.rulesGotIt')),
              ),
            ),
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
              hintText: widget.group
                  ? tr('messages.groupHint')
                  : tr('messages.hint', {'name': widget.recipient}),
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
    final reactions = [
      for (final r in message['reactions'] as List? ?? const [])
        (r as Map).cast<String, dynamic>(),
    ];
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Card(
              color: mine
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onLongPress: mine && !_canReact(message)
                    ? null
                    : () => _messageMenu(message),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.group && !mine)
                        _sender(theme, message, foreground),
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
            if (reactions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ReactionChips(
                  reactions: reactions,
                  onTap: _canReact(message)
                      ? (emoji, own) => _react(message, own ? null : emoji)
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// "Bernd (Böhmen)" above a message in "An alle".
  Widget _sender(
    ThemeData theme,
    Map<String, dynamic> message,
    Color foreground,
  ) {
    final name = message['name'] as String? ?? '?';
    final slot = message['slot'] as int?;
    return Text(
      slot == null ? name : '$name (${realmName(slot)})',
      style: theme.textTheme.labelMedium?.copyWith(
        color: foreground,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// Reason and optional comment of a report.
class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key, required this.name, this.group = false});

  final String name;

  /// The report comes from "An alle": that conversation goes along.
  final bool group;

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

  /// No reason chosen in advance: a preset one ended up in reports unread.
  String? _reason;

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
          Text(
            tr(
              widget.group ? 'messages.reportBodyGroup' : 'messages.reportBody',
              {'name': widget.name},
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            hint: Text(tr('messages.reasonHint')),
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
        onPressed: _reason == null
            ? null
            : () => Navigator.pop(context, (
                reason: _reason!,
                comment: _comment.text.trim(),
              )),
        child: Text(tr('messages.report')),
      ),
    ],
  );
}
