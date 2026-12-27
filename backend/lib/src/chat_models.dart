/// Stored records behind messages and reports (message_service.dart).
library;

class ChatMessage {
  ChatMessage(this.id, this.from, this.to, this.text, this.at,
      {Map<String, String>? reactions})
      : reactions = reactions ?? {};

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        json['id'] as int,
        json['from'] as String,
        json['to'] as String,
        json['text'] as String,
        DateTime.parse(json['at'] as String),
        reactions: {
          ...(json['reactions'] as Map? ?? const {}).cast<String, String>(),
        },
      );

  /// [to] of a message for every seat of the match ("An alle").
  static const String everyone = '*';

  final int id;
  final String from;
  final String to;
  final String text;
  final DateTime at;

  /// Player id → their one emoji on this message, oldest first.
  final Map<String, String> reactions;

  bool isBetween(String a, String b) =>
      (from == a && to == b) || (from == b && to == a);

  bool get toEveryone => to == everyone;

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        'text': text,
        'at': at.toIso8601String(),
        if (reactions.isNotEmpty) 'reactions': reactions,
      };
}

/// All messages of one match.
class ChatRecord {
  ChatRecord() : messages = [], _read = {}, _nextId = 1;

  ChatRecord.fromJson(Map<String, dynamic> json)
      : messages = [
          for (final m in json['messages'] as List? ?? const [])
            ChatMessage.fromJson((m as Map).cast<String, dynamic>()),
        ],
        _read = (json['read'] as Map? ?? const {}).cast<String, int>(),
        _nextId = json['next_id'] as int? ?? 1;

  final List<ChatMessage> messages;

  /// `reader>sender` → highest message id read.
  final Map<String, int> _read;
  int _nextId;

  Iterable<ChatMessage> _pair(String a, String b) =>
      messages.where((m) => m.isBetween(a, b));

  List<ChatMessage> between(String a, String b) => _pair(a, b).toList();

  List<ChatMessage> get group => [
        for (final m in messages)
          if (m.toEveryone) m,
      ];

  int readUpTo(String reader, String sender) => _read['$reader>$sender'] ?? 0;

  void markRead(String reader, String sender) =>
      _read['$reader>$sender'] = _nextId - 1;

  void add(String from, String to, String text, DateTime at,
      {required int keep}) {
    messages.add(ChatMessage(_nextId++, from, to, text, at));
    final toEveryone = to == ChatMessage.everyone;
    bool sameThread(ChatMessage m) =>
        toEveryone ? m.toEveryone : m.isBetween(from, to);
    final thread = messages.where(sameThread).toList();
    if (thread.length > keep) {
      final cut = thread[thread.length - keep].id;
      messages.removeWhere((m) => sameThread(m) && m.id < cut);
    }
  }

  Map<String, dynamic> toJson() => {
        'messages': [for (final m in messages) m.toJson()],
        'read': _read,
        'next_id': _nextId,
      };
}

/// Who blocked whom, and who may not write. Not part of the player record:
/// that one is sent to the player's device.
class Moderation {
  Moderation() : _blocks = {}, muted = {};

  Moderation.fromJson(Map<String, dynamic> json)
      : _blocks = {
          for (final e in (json['blocks'] as Map? ?? const {}).entries)
            e.key as String: {...(e.value as List).cast<String>()},
        },
        muted = {
          for (final e in (json['muted'] as Map? ?? const {}).entries)
            e.key as String: DateTime.parse(e.value as String),
        };

  static final DateTime forever = DateTime.utc(9999);

  final Map<String, Set<String>> _blocks;
  final Map<String, DateTime> muted;

  bool hasBlocked(String player, String other) =>
      _blocks[player]?.contains(other) ?? false;

  void setBlocked(String player, String other, bool blocked) {
    if (blocked) {
      _blocks.putIfAbsent(player, () => {}).add(other);
    } else {
      _blocks[player]?.remove(other);
    }
  }

  DateTime? mutedUntil(String player, DateTime now) {
    final until = muted[player];
    return until != null && until.isAfter(now) ? until : null;
  }

  Map<String, dynamic> toJson() => {
        'blocks': {
          for (final e in _blocks.entries)
            if (e.value.isNotEmpty) e.key: e.value.toList(),
        },
        'muted': {
          for (final e in muted.entries) e.key: e.value.toIso8601String(),
        },
      };
}

class ReportRecord {
  ReportRecord({
    required this.id,
    required this.matchId,
    required this.reporter,
    required this.target,
    required this.reporterName,
    required this.targetName,
    required this.reason,
    required this.comment,
    required this.messageId,
    required this.messages,
    required this.createdAt,
    this.closed = false,
    List<Map<String, dynamic>>? log,
    Map<String, String>? names,
  })  : log = log ?? [],
        names = names ?? {};

  factory ReportRecord.fromJson(Map<String, dynamic> json) => ReportRecord(
        id: json['id'] as String,
        matchId: json['match_id'] as String,
        reporter: json['reporter'] as String,
        target: json['target'] as String,
        reporterName: json['reporter_name'] as String,
        targetName: json['target_name'] as String,
        reason: json['reason'] as String,
        comment: json['comment'] as String,
        messageId: json['message_id'] as int?,
        messages: [
          for (final m in json['messages'] as List)
            ChatMessage.fromJson((m as Map).cast<String, dynamic>()),
        ],
        createdAt: DateTime.parse(json['created_at'] as String),
        closed: json['closed'] as bool? ?? false,
        log: [
          for (final e in json['log'] as List? ?? const [])
            (e as Map).cast<String, dynamic>(),
        ],
        names: (json['names'] as Map? ?? const {}).cast<String, String>(),
      );

  final String id;
  final String matchId;
  final String reporter;
  final String target;

  /// Names at the time of the report: a later rename must not hide them.
  final String reporterName;
  final String targetName;
  final String reason;
  final String comment;

  /// The message the report was made on, or null for the whole player.
  final int? messageId;
  final List<ChatMessage> messages;
  final DateTime createdAt;
  bool closed;
  final List<Map<String, dynamic>> log;

  /// Names of the other senders of reported "An alle" messages, keyed by
  /// player id, at the time of the report.
  final Map<String, String> names;

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'reporter': reporter,
        'target': target,
        'reporter_name': reporterName,
        'target_name': targetName,
        'reason': reason,
        'comment': comment,
        'message_id': messageId,
        'messages': [for (final m in messages) m.toJson()],
        'created_at': createdAt.toIso8601String(),
        'closed': closed,
        'log': log,
        if (names.isNotEmpty) 'names': names,
      };
}
