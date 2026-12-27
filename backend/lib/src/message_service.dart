/// Private messages between the players of a match, plus blocking and
/// reporting (ARCHITECTURE.md "Messages"). Kept apart from the game state:
/// a message must never touch a turn, a deadline or the match's age.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'match_service.dart';
import 'models.dart';
import 'push_service.dart';
import 'report_notifier.dart';
import 'serial_lock.dart';
import 'store.dart';

/// What other seats see instead of a player id. The id itself is the
/// player's only credential, so it must never reach anybody else.
String seatRef(String matchId, String playerId) => sha256
    .convert(utf8.encode('$matchId:$playerId'))
    .toString()
    .substring(0, 32);

const int _emojiMaxRunes = 10;

final RegExp _emoji = () {
  const pictograph =
      r'\p{Extended_Pictographic}(?:\u{FE0F}|\p{Emoji_Modifier})?';
  return RegExp(
    '^(?:$pictograph(?:\\u{200D}$pictograph)*'
    r'|\p{Regional_Indicator}{2}'
    r'|[0-9#*]\u{FE0F}?\u{20E3}'
    // England, Scotland, Wales: a black flag plus invisible letters.
    r'|\u{1F3F4}[\u{E0061}-\u{E007A}]{5}\u{E007F})$',
    unicode: true,
  );
}();

/// Exactly one emoji. Reactions must not become a way to send text past the
/// message limits and writing bans.
bool isSingleEmoji(String text) =>
    text.runes.length <= _emojiMaxRunes && _emoji.hasMatch(text);

class MessageService {
  MessageService(this._store, this._push, this._notifier,
      {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final GameStore _store;
  final PushService _push;
  final ReportNotifier _notifier;
  final DateTime Function() _clock;
  final SerialLock _lock = SerialLock();

  static const int maxLength = 500;
  static const int maxPerMinute = 10;
  static const int maxReportsPerDay = 10;
  static const int keptPerPair = 200;
  static const Duration reportRetention = Duration(days: 90);

  static const Set<String> reasons = {
    'insult',
    'hate',
    'sexual',
    'threat',
    'spam',
    'name',
    'other',
  };

  static const String _moderationKey = '#moderation';

  /// `:ref` of the conversation with every seat of the match ("An alle").
  static const String groupRef = 'all';

  Future<(MatchRecord, ChatRecord)> _open(String id, String playerId) async {
    final match = await _store.match(id.length == 5 ? id.toUpperCase() : id);
    if (match == null) throw ApiException(404, 'api.unknownMatch');
    if (match.playerById(playerId) == null) {
      throw ApiException(403, 'api.notInMatch');
    }
    return (match, await _store.chat(match.id));
  }

  /// Current seats plus former ones this player has a conversation with.
  Set<String> _partners(MatchRecord match, ChatRecord chat, String me) => {
        for (final p in match.players) p.playerId,
        for (final m in chat.messages)
          if (m.from == me && !m.toEveryone) m.to else if (m.to == me) m.from,
      }..remove(me);

  String _resolve(MatchRecord match, ChatRecord chat, String me, String ref) =>
      _partners(match, chat, me).firstWhere(
        (id) => seatRef(match.id, id) == ref,
        orElse: () => throw ApiException(404, 'api.playerNotInMatch'),
      );

  /// Private unread messages; see [_unreadGroup] for "An alle".
  int _unread(ChatRecord chat, String me, Moderation mod, {String? from}) =>
      chat.messages
          .where((m) =>
              m.to == me &&
              (from == null || m.from == from) &&
              !mod.hasBlocked(me, m.from) &&
              m.id > chat.readUpTo(me, m.from))
          .length;

  int _unreadGroup(ChatRecord chat, String me, Moderation mod) {
    final read = chat.readUpTo(me, ChatMessage.everyone);
    return chat.messages
        .where((m) =>
            m.toEveryone &&
            m.from != me &&
            m.id > read &&
            !mod.hasBlocked(me, m.from))
        .length;
  }

  int _unreadAll(ChatRecord chat, String me, Moderation mod) =>
      _unread(chat, me, mod) + _unreadGroup(chat, me, mod);

  Future<int> unreadCount(String matchId, String playerId) async {
    final chat = await _store.chat(matchId);
    return _unreadAll(chat, playerId, await _store.moderation());
  }

  Future<String> _name(MatchRecord match, String playerId) async =>
      (await _store.player(playerId))?.displayName ??
      match.playerById(playerId)?.founderName ??
      '?';

  /// "An alle" without the messages of players [me] blocked.
  List<ChatMessage> _groupFor(ChatRecord chat, Moderation mod, String me) => [
        for (final m in chat.group)
          if (!mod.hasBlocked(me, m.from)) m,
      ];

  Future<Map<String, dynamic>> inbox(String matchId, String me) async {
    final (match, chat) = await _open(matchId, me);
    final mod = await _store.moderation();
    final contacts = <Map<String, dynamic>>[];
    for (final id in _partners(match, chat, me)) {
      final seat = match.playerById(id);
      final between = chat.between(me, id);
      contacts.add({
        'ref': seatRef(match.id, id),
        'name': await _name(match, id),
        'slot': seat?.slot,
        // The client lists seats in this order, former seats last.
        'order': seat?.turnOrder,
        'unread': _unread(chat, me, mod, from: id),
        'blocked': mod.hasBlocked(me, id),
        'last': between.isEmpty ? null : between.last.text,
        'last_at':
            between.isEmpty ? null : between.last.at.toIso8601String(),
      });
    }
    final group = _groupFor(chat, mod, me);
    final last = group.isEmpty ? null : group.last;
    return {
      'unread': _unreadAll(chat, me, mod),
      'group': {
        'ref': groupRef,
        'players': match.players.length,
        'unread': _unreadGroup(chat, me, mod),
        'last': last?.text,
        'last_at': last?.at.toIso8601String(),
        'last_name': last == null || last.from == me
            ? null
            : await _name(match, last.from),
      },
      'contacts': contacts,
    };
  }

  /// The reactions on [m] as [me] sees them, one entry per emoji: whether it
  /// is (also) mine and the names of the others. [names] caches lookups.
  Future<List<Map<String, dynamic>>> _reactions(MatchRecord match,
      ChatMessage m, Moderation mod, String me, Map<String, String> names) async {
    final byEmoji = <String, Map<String, dynamic>>{};
    for (final MapEntry(key: id, value: emoji) in m.reactions.entries) {
      if (mod.hasBlocked(me, id)) continue;
      final entry = byEmoji[emoji] ??= {
        'emoji': emoji,
        'mine': false,
        'names': <String>[],
      };
      if (id == me) {
        entry['mine'] = true;
      } else {
        (entry['names'] as List<String>)
            .add(names[id] ??= await _name(match, id));
      }
    }
    return byEmoji.values.toList();
  }

  /// "An alle": every message names its sender and realm. Only names and
  /// realms, which every seat already sees in the inbox.
  Future<Map<String, dynamic>> _groupThread(
      MatchRecord match, ChatRecord chat, Moderation mod, String me) async {
    final names = <String, String>{};
    final messages = <Map<String, dynamic>>[];
    for (final m in _groupFor(chat, mod, me)) {
      final mine = m.from == me;
      messages.add({
        'id': m.id,
        'mine': mine,
        'text': m.text,
        'at': m.at.toIso8601String(),
        'reactions': await _reactions(match, m, mod, me, names),
        if (!mine) ...{
          'ref': seatRef(match.id, m.from),
          'name': names[m.from] ??= await _name(match, m.from),
          'slot': match.playerById(m.from)?.slot,
        },
      });
    }
    return {
      'blocked': false,
      'group': true,
      'players': match.players.length,
      'messages': messages,
    };
  }

  Future<Map<String, dynamic>> _thread(MatchRecord match, ChatRecord chat,
      Moderation mod, String me, String other) async {
    final names = <String, String>{};
    return {
      'blocked': mod.hasBlocked(me, other),
      'messages': [
        for (final m in chat.between(me, other))
          {
            'id': m.id,
            'mine': m.from == me,
            'text': m.text,
            'at': m.at.toIso8601String(),
            'reactions': await _reactions(match, m, mod, me, names),
          },
      ],
    };
  }

  /// The conversation with [ref]; marks it as read.
  Future<Map<String, dynamic>> thread(String matchId, String me, String ref) =>
      _lock.run(matchId.toUpperCase(), () async {
        final (match, chat) = await _open(matchId, me);
        final mod = await _store.moderation();
        if (ref == groupRef) {
          if (_unreadGroup(chat, me, mod) > 0) {
            chat.markRead(me, ChatMessage.everyone);
            await _store.saveChat(match.id, chat);
          }
          return _groupThread(match, chat, mod, me);
        }
        final other = _resolve(match, chat, me, ref);
        if (_unread(chat, me, mod, from: other) > 0) {
          chat.markRead(me, other);
          await _store.saveChat(match.id, chat);
        }
        return _thread(match, chat, mod, me, other);
      });

  Future<Map<String, dynamic>> send(
          String matchId, String me, String ref, String rawText) =>
      _lock.run(matchId.toUpperCase(), () async {
        final (match, chat) = await _open(matchId, me);
        final text = rawText.trim();
        if (text.isEmpty || text.runes.length > maxLength) {
          throw ApiException(400, 'api.messageLength', {'n': maxLength});
        }
        final mod = await _store.moderation();
        final now = _clock();
        if (mod.mutedUntil(me, now) != null) {
          throw ApiException(403, 'api.messagesMuted');
        }
        _checkRate(chat, me, now);
        if (ref == groupRef) {
          return _sendToGroup(match, chat, mod, me, text, now);
        }
        final other = _resolve(match, chat, me, ref);
        _checkAccepts(match, mod, me, other);
        // One push per unread conversation, not one per message.
        final firstUnread = _unread(chat, other, mod, from: me) == 0;
        chat.add(me, other, text, now, keep: keptPerPair);
        await _store.saveChat(match.id, chat);
        final target = await _store.player(other);
        if (firstUnread &&
            target != null &&
            target.wantsPush(PushKind.message)) {
          final sender = await _store.player(me);
          await _push.messageReceived(
              target, match, sender?.displayName ?? '?');
        }
        return _thread(match, chat, mod, me, other);
      });

  /// Sets [me]'s one reaction on a message, or removes it ([emoji] null).
  /// Never unread, never a push.
  Future<Map<String, dynamic>> react(
          String matchId, String me, String ref, int messageId,
          String? emoji) =>
      _lock.run(matchId.toUpperCase(), () async {
        if (emoji != null && !isSingleEmoji(emoji)) {
          throw ApiException(400, 'api.badRequest');
        }
        final (match, chat) = await _open(matchId, me);
        final mod = await _store.moderation();
        final other =
            ref == groupRef ? null : _resolve(match, chat, me, ref);
        final message = [
          for (final m in other == null
              ? _groupFor(chat, mod, me)
              : chat.between(me, other))
            if (m.id == messageId) m,
        ].firstOrNull;
        if (message == null) throw ApiException(404, 'api.messageGone');
        // Taking a reaction back is always allowed.
        if (emoji != null) {
          if (mod.mutedUntil(me, _clock()) != null) {
            throw ApiException(403, 'api.messagesMuted');
          }
          if (other != null) _checkAccepts(match, mod, me, other);
        }
        if (message.reactions[me] != emoji) {
          message.reactions.remove(me);
          if (emoji != null) message.reactions[me] = emoji;
          await _store.saveChat(match.id, chat);
        }
        return other == null
            ? _groupThread(match, chat, mod, me)
            : _thread(match, chat, mod, me, other);
      });

  /// Neither side blocked the other and [other] still plays.
  void _checkAccepts(
      MatchRecord match, Moderation mod, String me, String other) {
    if (mod.hasBlocked(me, other)) {
      throw ApiException(403, 'api.messageYouBlocked');
    }
    if (mod.hasBlocked(other, me) || match.playerById(other) == null) {
      throw ApiException(403, 'api.messageNotAccepted');
    }
  }

  /// Private and "An alle" messages share one limit.
  void _checkRate(ChatRecord chat, String me, DateTime now) {
    final lastMinute = now.subtract(const Duration(minutes: 1));
    if (chat.messages
            .where((m) => m.from == me && m.at.isAfter(lastMinute))
            .length >=
        maxPerMinute) {
      throw ApiException(429, 'api.messageTooFast');
    }
  }

  Future<Map<String, dynamic>> _sendToGroup(MatchRecord match, ChatRecord chat,
      Moderation mod, String me, String text, DateTime now) async {
    // One push per seat with no unread "An alle" message yet.
    final notify = [
      for (final p in match.players)
        if (p.playerId != me &&
            !mod.hasBlocked(p.playerId, me) &&
            _unreadGroup(chat, p.playerId, mod) == 0)
          p.playerId,
    ];
    chat.add(me, ChatMessage.everyone, text, now, keep: keptPerPair);
    await _store.saveChat(match.id, chat);
    String? sender;
    for (final id in notify) {
      final target = await _store.player(id);
      if (target == null || !target.wantsPush(PushKind.message)) continue;
      sender ??= await _name(match, me);
      await _push.messageReceived(target, match, sender);
    }
    return _groupThread(match, chat, mod, me);
  }

  Future<Map<String, dynamic>> setBlocked(
      String matchId, String me, String ref, bool blocked) async {
    final (match, chat) = await _open(matchId, me);
    final other = _resolve(match, chat, me, ref);
    return _lock.run(_moderationKey, () async {
      final mod = await _store.moderation();
      mod.setBlocked(me, other, blocked);
      await _store.saveModeration(mod);
      return _thread(match, chat, mod, me, other);
    });
  }

  /// Stores the report with a copy of the conversation, so deleting or
  /// losing the match cannot destroy the evidence.
  Future<void> report(String matchId, String me, String ref,
      {required String reason, String comment = '', int? messageId}) async {
    if (!reasons.contains(reason) ||
        comment.runes.length > maxLength) {
      throw ApiException(400, 'api.badRequest');
    }
    final (match, chat) = await _open(matchId, me);
    // Anyone who wrote to everyone can be reported, former seats included.
    final other = {
      ..._partners(match, chat, me),
      for (final m in chat.group)
        if (m.from != me) m.from,
    }.firstWhere(
      (id) => seatRef(match.id, id) == ref,
      orElse: () => throw ApiException(404, 'api.playerNotInMatch'),
    );
    final reported = [
      for (final m in chat.messages)
        if (m.id == messageId) m,
    ].firstOrNull;
    // A reported "An alle" message brings that whole conversation along.
    final group = reported != null && reported.toEveryone
        ? chat.group
        : const <ChatMessage>[];
    final names = <String, String>{};
    for (final m in group) {
      for (final id in {m.from, ...m.reactions.keys}) {
        if (id != me && id != other) names[id] ??= await _name(match, id);
      }
    }
    await _lock.run(_moderationKey, () async {
      final all = await _store.reports();
      final now = _clock();
      ReportRecord? open;
      for (final r in all) {
        if (!r.closed && r.reporter == me && r.target == other &&
            r.matchId == match.id) {
          open = r;
        }
      }
      if (open == null &&
          all
                  .where((r) =>
                      r.reporter == me &&
                      now.difference(r.createdAt) < const Duration(days: 1))
                  .length >=
              maxReportsPerDay) {
        throw ApiException(429, 'api.tooManyReports');
      }
      final report = ReportRecord(
        id: open?.id ?? uuidV4(),
        matchId: match.id,
        reporter: me,
        target: other,
        reporterName: (await _store.player(me))?.displayName ?? '?',
        targetName: (await _store.player(other))?.displayName ?? '?',
        reason: reason,
        comment: comment.trim(),
        messageId: messageId ?? open?.messageId,
        // Messages deleted since the first report stay in evidence.
        messages: {
          for (final m in [
            ...?open?.messages,
            ...chat.between(me, other),
            ...group,
          ])
            m.id: m,
        }.values.toList()
          ..sort((a, b) => a.id.compareTo(b.id)),
        createdAt: open?.createdAt ?? now,
        log: open?.log,
        names: {...?open?.names, ...names},
      );
      await _store.saveReport(report);
      if (open == null) {
        try {
          await _notifier.reportReceived(report);
        } on Object catch (e) {
          // The stored report must survive a failing notification.
          print('[report] notification failed: $e');
        }
      }
    });
  }

  // --- Moderation (admin.dart) -------------------------------------------

  Future<List<Map<String, dynamic>>> reportsForAdmin() async {
    final all = await _store.reports();
    final mod = await _store.moderation();
    final now = _clock();
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    String nameIn(ReportRecord r, String id) => id == r.target
        ? r.targetName
        : id == r.reporter
            ? r.reporterName
            : r.names[id] ?? '?';
    return [
      for (final r in all)
        {
          'id': r.id,
          'match': r.matchId,
          'reason': r.reason,
          'comment': r.comment,
          'created_at': r.createdAt.toIso8601String(),
          'closed': r.closed,
          'reporter': r.reporterName,
          'target': r.targetName,
          'target_now': (await _store.player(r.target))?.displayName ?? '?',
          'target_reports': all.where((o) => o.target == r.target).length,
          'muted_until':
              mod.mutedUntil(r.target, now)?.toIso8601String(),
          'message_id': r.messageId,
          // Player ids are credentials: they never leave the server.
          'messages': [
            for (final m in r.messages)
              {
                'id': m.id,
                'by_target': m.from == r.target,
                'by': nameIn(r, m.from),
                'to_all': m.toEveryone,
                'text': m.text,
                'at': m.at.toIso8601String(),
                'reactions': [
                  for (final e in m.reactions.entries)
                    {'emoji': e.value, 'by': nameIn(r, e.key)},
                ],
              },
          ],
          'log': r.log,
        },
    ];
  }

  /// One admin decision. Returns false for an unknown report or action.
  Future<bool> moderate(String reportId, String action,
          {int? messageId,
          required Future<void> Function(String playerId) resetName}) =>
      _lock.run(_moderationKey, () async {
        final found = [
          for (final r in await _store.reports())
            if (r.id == reportId) r,
        ];
        if (found.isEmpty) return false;
        final report = found.single;
        final now = _clock();
        Future<void> mute(Duration? length) async {
          final mod = await _store.moderation();
          mod.muted[report.target] =
              length == null ? Moderation.forever : now.add(length);
          await _store.saveModeration(mod);
        }

        switch (action) {
          case 'close':
            report.closed = true;
          case 'reopen':
            report.closed = false;
          case 'mute_1d':
            await mute(const Duration(days: 1));
          case 'mute_7d':
            await mute(const Duration(days: 7));
          case 'mute_forever':
            await mute(null);
          case 'unmute':
            final mod = await _store.moderation();
            mod.muted.remove(report.target);
            await _store.saveModeration(mod);
          case 'reset_name':
            await resetName(report.target);
          case 'delete_message':
            if (!report.messages
                .any((m) => m.id == messageId && m.from == report.target)) {
              return false;
            }
            await _lock.run(report.matchId.toUpperCase(), () async {
              final chat = await _store.chat(report.matchId);
              chat.messages.removeWhere(
                  (m) => m.id == messageId && m.from == report.target);
              await _store.saveChat(report.matchId, chat);
            });
          default:
            return false;
        }
        report.log.add({
          'at': now.toIso8601String(),
          'action': action,
          if (messageId != null) 'message_id': messageId,
        });
        await _store.saveReport(report);
        return true;
      });

  /// Drops old handled reports — unless the player is still muted, because
  /// the report is where a mute is lifted.
  Future<int> sweepReports() => _lock.run(_moderationKey, () async {
        final now = _clock();
        final mod = await _store.moderation();
        var removed = 0;
        for (final r in await _store.reports()) {
          if (!r.closed || mod.mutedUntil(r.target, now) != null) continue;
          final last = r.log.isEmpty
              ? r.createdAt
              : DateTime.parse(r.log.last['at'] as String);
          if (now.difference(last) < reportRetention) continue;
          await _store.deleteReport(r.id);
          removed++;
        }
        return removed;
      });
}
