import 'dart:convert';
import 'dart:io';

import 'package:backend/backend.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

class _Notifier implements ReportNotifier {
  final List<String> sent = [];
  bool fails = false;

  @override
  Future<void> reportReceived(ReportRecord report) async {
    if (fails) throw StateError('mail down');
    sent.add(report.id);
  }
}

class _Push extends LogPushService {
  final List<String> to = [];

  @override
  Future<void> messageReceived(
          PlayerRecord player, MatchRecord match, String senderName) async =>
      to.add(player.id);
}

Matcher _rejects(int status) =>
    throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', status));

void main() {
  late GameStore store;
  late MatchService matches;
  late MessageService messages;
  late _Notifier notifier;
  late DateTime now;
  late PlayerRecord a, b, c, outsider;
  late String match;

  Map<String, dynamic> setup(String name, int slot) => {
        'founder_name': name,
        'gender': 1,
        'country_slot': slot,
        'dorf_name': '${name}dorf',
      };

  Future<void> init(GameStore s) async {
    store = s;
    now = DateTime.utc(2026, 12, 3, 12);
    notifier = _Notifier();
    matches = MatchService(store, LogPushService(), clock: () => now);
    messages =
        MessageService(store, LogPushService(), notifier, clock: () => now);
    a = await matches.registerPlayer(displayName: 'Anna');
    b = await matches.registerPlayer(displayName: 'Berta');
    c = await matches.registerPlayer(displayName: 'Cora');
    outsider = await matches.registerPlayer(displayName: 'Otto');
    match = (await matches.createMatch(
            playerId: a.id,
            settings: MatchSettings(seed: 1),
            setup: setup('Anna', 1)))
        .id;
    await matches.joinMatch(
        matchId: match, playerId: b.id, setup: setup('Berta', 2));
    await matches.joinMatch(
        matchId: match, playerId: c.id, setup: setup('Cora', 3));
  }

  setUp(() => init(InMemoryStore()));

  String ref(PlayerRecord p) => seatRef(match, p.id);
  Future<void> send(PlayerRecord from, PlayerRecord to, [String text = 'Hi']) =>
      messages.send(match, from.id, ref(to), text);
  Future<List> read(PlayerRecord me, PlayerRecord other) async =>
      (await messages.thread(match, me.id, ref(other)))['messages'] as List;
  Future<Map<String, dynamic>> only() async =>
      (await messages.reportsForAdmin()).single;
  Future<bool> moderate(String id, String action, {int? messageId}) =>
      messages.moderate(id, action,
          messageId: messageId,
          resetName: (p) async {
            await matches.updatePlayer(p, displayName: 'Spieler 1');
          });

  test('no view contains the id of another player', () async {
    await send(b, a);
    for (final started in [false, true]) {
      if (started) await matches.startMatch(matchId: match, playerId: a.id);
      for (final me in [a, b, c]) {
        final json = jsonEncode([
          await matches.view(match, me.id),
          await messages.inbox(match, me.id),
          await matches.matchesForPlayer(me.id),
        ]);
        for (final other in [a, b, c]) {
          if (other != me) expect(json, isNot(contains(other.id)));
        }
      }
    }
  });

  test('a stand-in id gives no access and works for kicking', () async {
    await expectLater(matches.view(match, ref(b)), _rejects(403));
    await expectLater(messages.inbox(match, ref(b)), _rejects(403));
    await matches.startMatch(matchId: match, playerId: a.id);
    // Found, but not idle long enough: 400 instead of 404.
    await expectLater(
        matches.kickPlayer(
            matchId: match, requesterId: a.id, targetPlayerId: ref(b)),
        _rejects(400));
  });

  test('only the two people involved can read a message', () async {
    await send(a, b, 'geheim');
    expect((await read(b, a)).single['text'], 'geheim');
    expect(await read(c, a), isEmpty);
    expect(await read(c, b), isEmpty);
    await expectLater(
        messages.thread(match, outsider.id, ref(a)), _rejects(403));
    await expectLater(
        messages.send(match, outsider.id, ref(a), 'x'), _rejects(403));
    await expectLater(messages.send(match, a.id, ref(a), 'x'), _rejects(404));
  });

  test('unread count rises and clears on reading', () async {
    await send(a, b);
    await send(a, b);
    expect(await messages.unreadCount(match, b.id), 2);
    expect(await messages.unreadCount(match, a.id), 0);
    await read(b, a);
    expect(await messages.unreadCount(match, b.id), 0);
  });

  test('a message leaves the game alone', () async {
    final before = (await store.match(match))!;
    final (revision, updated) = (before.revision, before.updatedAt);
    now = now.add(const Duration(hours: 1));
    await send(a, b);
    final after = (await store.match(match))!;
    expect(after.revision, revision);
    expect(after.updatedAt, updated);
  });

  test('length and speed limits', () async {
    await expectLater(send(a, b, '   '), _rejects(400));
    await expectLater(send(a, b, 'x' * 501), _rejects(400));
    await Future.wait([
      for (var i = 0; i < MessageService.maxPerMinute; i++) send(a, b),
    ]);
    await expectLater(send(a, c), _rejects(429));
    now = now.add(const Duration(minutes: 2));
    await send(a, c);
  });

  test('blocking stops messages both ways and hides unread ones', () async {
    await send(a, b);
    await messages.setBlocked(match, b.id, ref(a), true);
    expect(await messages.unreadCount(match, b.id), 0);
    await expectLater(send(a, b), _rejects(403));
    await expectLater(send(b, a), _rejects(403));
    await messages.setBlocked(match, b.id, ref(a), false);
    await send(a, b);
  });

  test('a report keeps the conversation and notifies once', () async {
    await send(a, b, 'böse');
    await messages.report(match, b.id, ref(a), reason: 'insult');
    await messages.report(match, b.id, ref(a), reason: 'threat');
    expect(notifier.sent, hasLength(1));
    await store.deleteMatch(match);
    final report = await only();
    expect(report['reason'], 'threat');
    expect((report['messages'] as List).single['text'], 'böse');
    final json = jsonEncode(report);
    expect(json, isNot(contains(a.id)));
    expect(json, isNot(contains(b.id)));
  });

  test('a second report keeps messages deleted since the first', () async {
    await send(a, b, 'böse');
    final id = (await read(b, a)).single['id'] as int;
    await messages.report(match, b.id, ref(a), reason: 'insult', messageId: id);
    await moderate((await only())['id'] as String, 'delete_message',
        messageId: id);
    await send(a, b, 'noch mal');
    await messages.report(match, b.id, ref(a), reason: 'threat');
    final report = await only();
    expect([for (final m in report['messages'] as List) m['text']],
        ['böse', 'noch mal']);
    expect(report['message_id'], id);
  });

  test('a failing notification does not lose the report', () async {
    notifier.fails = true;
    await messages.report(match, b.id, ref(a), reason: 'name');
    expect((await only())['closed'], isFalse);
  });

  test('a former player can still be reported', () async {
    await matches.startMatch(matchId: match, playerId: a.id);
    await send(c, b, 'böse');
    await matches.leaveMatch(matchId: match, playerId: c.id);
    await messages.report(match, b.id, ref(c), reason: 'hate');
    expect((await only())['target'], 'Cora');
    await expectLater(send(b, c), _rejects(403));
  });

  test('mute, unmute, delete message, reset name', () async {
    await send(a, b, 'böse');
    await messages.report(match, b.id, ref(a), reason: 'insult');
    final report = await only();
    final id = report['id'] as String;
    await moderate(id, 'mute_1d');
    await expectLater(send(a, c), _rejects(403));
    now = now.add(const Duration(days: 2));
    await send(a, c);
    await moderate(id, 'mute_forever');
    await expectLater(send(a, c), _rejects(403));
    await moderate(id, 'unmute');
    await send(a, c);
    await moderate(id, 'delete_message',
        messageId: (report['messages'] as List).single['id'] as int);
    expect(await read(b, a), isEmpty);
    await moderate(id, 'reset_name');
    expect((await only())['target_now'], 'Spieler 1');
    expect(await moderate(id, 'nonsense'), isFalse);
    expect(await moderate('x', 'close'), isFalse);
  });

  test('handled reports go after 90 days, muted players keep theirs', () async {
    await messages.report(match, b.id, ref(a), reason: 'spam');
    final id = (await only())['id'] as String;
    await moderate(id, 'mute_forever');
    await moderate(id, 'close');
    now = now.add(const Duration(days: 91));
    expect(await messages.sweepReports(), 0);
    await moderate(id, 'unmute');
    now = now.add(const Duration(days: 91));
    expect(await messages.sweepReports(), 1);
  });

  group('reactions', () {
    Future<Map<String, dynamic>> react(
            PlayerRecord me, String to, int id, String? emoji) =>
        messages.react(match, me.id, to, id, emoji);
    Future<int> sent(PlayerRecord from, PlayerRecord to) async {
      await send(from, to);
      return (await read(from, to)).last['id'] as int;
    }

    test('one per player: set, replace, take back', () async {
      final id = await sent(a, b);
      await react(b, ref(a), id, '👑');
      await react(b, ref(a), id, '⚔️');
      expect((await read(a, b)).single['reactions'], [
        {
          'emoji': '⚔️',
          'mine': false,
          'names': ['Berta'],
        },
      ]);
      await react(a, ref(b), id, '⚔️');
      expect((await read(b, a)).single['reactions'], [
        {
          'emoji': '⚔️',
          'mine': true,
          'names': ['Anna'],
        },
      ]);
      await react(b, ref(a), id, null);
      await react(a, ref(b), id, null);
      expect((await read(a, b)).single['reactions'], isEmpty);
    });

    test('only on messages of that conversation', () async {
      final id = await sent(a, b);
      await expectLater(react(c, ref(a), id, '👑'), _rejects(404));
      await expectLater(
          react(a, MessageService.groupRef, id, '👑'), _rejects(404));
      await expectLater(react(outsider, ref(a), id, '👑'), _rejects(403));
      await expectLater(react(b, ref(a), id + 1, '👑'), _rejects(404));
    });

    test('exactly one emoji, never text', () async {
      for (final ok in [
        '👍', '⚔️', '⚔', '❤️', '👍🏽', '🇩🇪', '1️⃣', '👩🏻‍❤️‍💋‍👩🏼', //
        '🏴‍☠️', '🏴󠁧󠁢󠁳󠁣󠁴󠁿',
      ]) {
        expect(isSingleEmoji(ok), isTrue, reason: ok);
      }
      for (final bad in ['', ' ', 'a', '1', 'Hi 👍', '👍👍', '👍a', '👍\n', '🇩']) {
        expect(isSingleEmoji(bad), isFalse, reason: bad);
      }
      final id = await sent(a, b);
      await expectLater(react(b, ref(a), id, 'Idiot'), _rejects(400));
    });

    test('no unread count and no writing with a ban or a block', () async {
      final id = await sent(a, b);
      await read(b, a);
      await react(b, ref(a), id, '👑');
      expect(await messages.unreadCount(match, a.id), 0);
      await messages.setBlocked(match, a.id, ref(b), true);
      await expectLater(react(b, ref(a), id, '💀'), _rejects(403));
      await react(b, ref(a), id, null);
      await messages.setBlocked(match, a.id, ref(b), false);
      await messages.report(match, a.id, ref(b), reason: 'spam');
      await moderate((await only())['id'] as String, 'mute_1d');
      await expectLater(react(b, ref(a), id, '💀'), _rejects(403));
    });

    test('"An alle": names without ids, hidden after a block', () async {
      const all = MessageService.groupRef;
      await messages.send(match, a.id, all, 'Frieden?');
      Future<Map> first(PlayerRecord me) async =>
          ((await messages.thread(match, me.id, all))['messages'] as List)
              .first as Map;
      final id = (await first(a))['id'] as int;
      await react(b, all, id, '🤝');
      await react(c, all, id, '🤝');
      final seen = await first(a);
      expect((seen['reactions'] as List).single['names'], ['Berta', 'Cora']);
      final json = jsonEncode(seen);
      expect(json, isNot(contains(b.id)));
      await messages.setBlocked(match, a.id, ref(c), true);
      expect(((await first(a))['reactions'] as List).single['names'],
          ['Berta']);
      await messages.report(match, b.id, ref(a),
          reason: 'spam', messageId: id);
      final report = await only();
      expect((report['messages'] as List).single['reactions'], [
        {'emoji': '🤝', 'by': 'Berta'},
        {'emoji': '🤝', 'by': 'Cora'},
      ]);
      expect(jsonEncode(report), isNot(contains(c.id)));
    });
  });

  test('file store round trip; a deleted match loses its messages', () async {
    final dir = Directory.systemTemp.createTempSync('pck');
    addTearDown(() => dir.deleteSync(recursive: true));
    await init(FileStore(dir.path));
    await send(a, b, 'Grüße');
    await messages.react(match, b.id, ref(a), 1, '👑');
    await messages.setBlocked(match, c.id, ref(a), true);
    await messages.report(match, b.id, ref(a), reason: 'other');
    store = FileStore(dir.path);
    expect((await store.chat(match)).messages.single.text, 'Grüße');
    expect((await store.chat(match)).messages.single.reactions, {b.id: '👑'});
    expect((await store.moderation()).hasBlocked(c.id, a.id), isTrue);
    expect(await store.reports(), hasLength(1));
    await store.deleteMatch(match);
    await store.saveChat(match, ChatRecord()..add('x', 'y', 'z', now, keep: 9));
    expect((await store.chat(match)).messages, isEmpty);
  });

  test('a new match under a reused code never inherits old messages',
      () async {
    final dir = Directory.systemTemp.createTempSync('pck');
    addTearDown(() => dir.deleteSync(recursive: true));
    await init(FileStore(dir.path));
    await send(a, b, 'Geheim');
    await store.deleteMatch(match);
    // A send that passed saveChat's check just before the delete.
    File('${dir.path}/messages/$match.json').writeAsStringSync(jsonEncode(
        (ChatRecord()..add(a.id, b.id, 'Geheim', now, keep: 9)).toJson()));
    await store.saveMatch(
        MatchRecord(id: match, settings: MatchSettings(), players: []));
    expect((await store.chat(match)).messages, isEmpty);
  });

  group('An alle', () {
    const all = MessageService.groupRef;
    Future<Map<String, dynamic>> sendAll(PlayerRecord from,
            [String text = 'Hallo alle']) =>
        messages.send(match, from.id, all, text);
    Future<List> readAll(PlayerRecord me) async =>
        (await messages.thread(match, me.id, all))['messages'] as List;

    test('reaches every seat with sender and realm, never an id', () async {
      await sendAll(a, 'Frieden?');
      final seen = await readAll(b);
      expect(seen.single['text'], 'Frieden?');
      expect(seen.single['name'], 'Anna');
      expect(seen.single['slot'], 1);
      expect(seen.single['ref'], ref(a));
      expect((await readAll(c)).single['mine'], isFalse);
      expect((await readAll(a)).single['mine'], isTrue);
      await expectLater(
          messages.thread(match, outsider.id, all), _rejects(403));
      await expectLater(
          messages.send(match, outsider.id, all, 'x'), _rejects(403));
      for (final me in [b, c]) {
        final json = jsonEncode([
          await messages.thread(match, me.id, all),
          await messages.inbox(match, me.id),
        ]);
        expect(json, isNot(contains(a.id)));
      }
      // Private conversations stay private.
      expect(await read(b, a), isEmpty);
    });

    test('the inbox lists the group with players and last message', () async {
      await sendAll(a, 'Erste');
      await sendAll(c, 'Zweite');
      final group = (await messages.inbox(match, b.id))['group'] as Map;
      expect(group['ref'], all);
      expect(group['players'], 3);
      expect(group['unread'], 2);
      expect(group['last'], 'Zweite');
      expect(group['last_name'], 'Cora');
      final contacts = (await messages.inbox(match, b.id))['contacts'] as List;
      expect([for (final c in contacts) c['order']], containsAll([0, 2]));
      expect(contacts.map((c) => c['ref']), isNot(contains(all)));
    });

    test('unread counts per player and clears on reading', () async {
      await sendAll(a);
      await send(c, b);
      expect(await messages.unreadCount(match, b.id), 2);
      expect(await messages.unreadCount(match, c.id), 1);
      expect(await messages.unreadCount(match, a.id), 0);
      await readAll(b);
      expect(await messages.unreadCount(match, b.id), 1);
      expect(await messages.unreadCount(match, c.id), 1);
      expect((await messages.inbox(match, b.id))['group']['unread'], 0);
    });

    test('a blocked sender disappears for the blocker only', () async {
      await sendAll(a, 'Spam');
      await messages.setBlocked(match, b.id, ref(a), true);
      expect(await readAll(b), isEmpty);
      expect(await messages.unreadCount(match, b.id), 0);
      expect((await messages.inbox(match, b.id))['group']['last'], isNull);
      expect(await readAll(c), hasLength(1));
      await sendAll(b, 'Trotzdem');
      expect((await readAll(c)).last['text'], 'Trotzdem');
      await messages.setBlocked(match, b.id, ref(a), false);
      expect(await readAll(b), hasLength(2));
    });

    test('length, speed and writing bans apply', () async {
      await expectLater(sendAll(a, '  '), _rejects(400));
      await expectLater(sendAll(a, 'x' * 501), _rejects(400));
      for (var i = 0; i < MessageService.maxPerMinute - 1; i++) {
        await sendAll(a);
      }
      await send(a, b);
      // One limit for private and group messages together.
      await expectLater(sendAll(a), _rejects(429));
      await messages.report(match, b.id, ref(a), reason: 'spam');
      await moderate((await only())['id'] as String, 'mute_1d');
      now = now.add(const Duration(minutes: 2));
      await expectLater(sendAll(a), _rejects(403));
    });

    test('keeps the latest 200 messages', () async {
      final chat = ChatRecord();
      for (var i = 0; i < MessageService.keptPerPair + 5; i++) {
        chat.add(a.id, ChatMessage.everyone, '$i', now,
            keep: MessageService.keptPerPair);
      }
      chat.add(a.id, b.id, 'privat', now, keep: MessageService.keptPerPair);
      expect(chat.group, hasLength(MessageService.keptPerPair));
      expect(chat.group.first.text, '5');
      expect(chat.between(a.id, b.id).single.text, 'privat');
    });

    test('a reported group message brings the conversation to the admin',
        () async {
      await sendAll(c, 'Hallo');
      await sendAll(a, 'böse');
      final id = (await readAll(b)).last['id'] as int;
      await messages.report(match, b.id, ref(a),
          reason: 'insult', messageId: id);
      final report = await only();
      expect(report['target'], 'Anna');
      expect(report['message_id'], id);
      final shown = report['messages'] as List;
      expect([for (final m in shown) m['by']], ['Cora', 'Anna']);
      expect([for (final m in shown) m['to_all']], [true, true]);
      expect(shown.last['by_target'], isTrue);
      final json = jsonEncode(report);
      for (final p in [a, b, c]) {
        expect(json, isNot(contains(p.id)));
      }
      await moderate(report['id'] as String, 'delete_message', messageId: id);
      expect([for (final m in await readAll(b)) m['text']], ['Hallo']);
    });

    test('a group sender without a private conversation can be reported '
        'after leaving', () async {
      await matches.startMatch(matchId: match, playerId: a.id);
      await sendAll(c, 'böse');
      final id = (await readAll(b)).single['id'] as int;
      await matches.leaveMatch(matchId: match, playerId: c.id);
      final left = (await readAll(b)).single;
      expect(left['name'], 'Cora');
      expect(left['slot'], isNull);
      await messages.report(match, b.id, ref(c),
          reason: 'hate', messageId: id);
      expect((await only())['target'], 'Cora');
      // Not a contact: no private conversation existed.
      final contacts = (await messages.inbox(match, b.id))['contacts'] as List;
      expect(contacts.map((x) => x['ref']), isNot(contains(ref(c))));
    });

    test('one push per player until they read', () async {
      final push = _Push();
      messages = MessageService(store, push, notifier, clock: () => now);
      await sendAll(a);
      await sendAll(a);
      expect(push.to, unorderedEquals([b.id, c.id]));
      await readAll(b);
      await sendAll(a);
      expect(push.to, unorderedEquals([b.id, c.id, b.id]));
      await messages.setBlocked(match, c.id, ref(b), true);
      await readAll(c);
      await sendAll(b);
      expect(push.to.where((id) => id == c.id), hasLength(1));
    });

    test('blocking the group or reporting it as a player is refused',
        () async {
      await expectLater(
          messages.setBlocked(match, b.id, all, true), _rejects(404));
      await expectLater(
          messages.report(match, b.id, all, reason: 'spam'), _rejects(404));
    });
  });

  group('admin', () {
    late AdminApi admin;
    final password = newAdminSecret();
    final secret = newAdminSecret();

    setUp(() {
      admin = AdminApi(messages, matches,
          passwordHash: hashAdminPassword(password),
          totpSecret: secret,
          clock: () => now);
    });

    String code() => totpCode(
        base32Decode(secret), now.millisecondsSinceEpoch ~/ 30000);

    Future<Response> call(String method, String path,
            {Object? body,
            String? cookie,
            String ip = '1.2.3.4',
            bool header = true}) async =>
        admin.handler(Request(
            method, Uri.parse('http://localhost/admin/api/$path'),
            body: body == null ? null : jsonEncode(body),
            headers: {
              if (header) 'x-pckaiser-admin': '1',
              if (cookie != null) 'cookie': cookie,
              'x-real-ip': ip,
            }));

    Future<Response> login({String? pw, String? otp, String ip = '1.2.3.4'}) =>
        call('POST', 'login',
            body: {'password': pw ?? password, 'code': otp ?? code()}, ip: ip);

    Future<String> session() async =>
        (await login()).headers['set-cookie']!.split(';').first;

    test('RFC 6238 test value', () {
      expect(totpCode(utf8.encode('12345678901234567890'), 1), '287082');
      expect(base32Decode(base32Encode([1, 2, 3, 4, 5])), [1, 2, 3, 4, 5]);
    });

    test('nothing without login, not even with a made-up cookie', () async {
      for (final cookie in [null, '${AdminApi.cookieName}=abc']) {
        expect((await call('GET', 'reports', cookie: cookie)).statusCode, 401);
        expect(
            (await call('POST', 'reports/${'a' * 36}/action',
                    body: {'action': 'close'}, cookie: cookie))
                .statusCode,
            401);
      }
    });

    test('login needs both parts; the cookie is locked down', () async {
      expect((await login(pw: 'x')).statusCode, 401);
      expect((await login(otp: 'abcdef')).statusCode, 401);
      final ok = await login();
      expect(ok.statusCode, 200);
      final cookie = ok.headers['set-cookie']!;
      for (final flag in ['HttpOnly', 'Secure', 'SameSite=Strict']) {
        expect(cookie, contains(flag));
      }
      final reports = await call('GET', 'reports',
          cookie: cookie.split(';').first);
      expect(reports.statusCode, 200);
    });

    test('a code works only once', () async {
      expect((await login()).statusCode, 200);
      expect((await login()).statusCode, 401);
    });

    test('five failures lock the address, others can still log in', () async {
      final results = await Future.wait(
          [for (var i = 0; i < 20; i++) login(pw: 'guess $i')]);
      expect(results.where((r) => r.statusCode == 401), hasLength(5));
      expect((await login()).statusCode, 429);
      expect((await login(ip: '9.9.9.9')).statusCode, 200);
      now = now.add(const Duration(minutes: 16));
      expect((await login()).statusCode, 200);
    });

    test('changing the IPv6 address does not help', () async {
      for (var i = 0; i < 5; i++) {
        await login(pw: 'x', ip: '2001:db8:1:2::$i');
      }
      expect((await login(ip: '2001:db8:1:2::99')).statusCode, 429);
    });

    test('guessing codes with the right password locks after ten', () async {
      for (var i = 0; i < 10; i++) {
        await login(otp: 'abcdef', ip: '8.8.8.$i');
      }
      expect((await login(ip: '8.8.8.99')).statusCode, 429);
    });

    test('sessions end after 30 idle minutes, 8 hours and logout', () async {
      var cookie = await session();
      now = now.add(const Duration(minutes: 31));
      expect((await call('GET', 'reports', cookie: cookie)).statusCode, 401);
      cookie = await session();
      for (var i = 0; i < 31; i++) {
        now = now.add(const Duration(minutes: 15));
        expect((await call('GET', 'reports', cookie: cookie)).statusCode, 200);
      }
      now = now.add(const Duration(minutes: 15));
      expect((await call('GET', 'reports', cookie: cookie)).statusCode, 401);
      cookie = await session();
      await call('POST', 'logout', cookie: cookie);
      expect((await call('GET', 'reports', cookie: cookie)).statusCode, 401);
    });

    test('other websites and oversized bodies are refused', () async {
      final cookie = await session();
      expect((await call('GET', 'reports', cookie: cookie, header: false))
          .statusCode, 403);
      now = now.add(const Duration(minutes: 1));
      expect((await login(pw: 'x' * 5000)).statusCode, 401);
    });

    test('an action through the API', () async {
      await send(a, b, 'böse');
      await messages.report(match, b.id, ref(a), reason: 'insult');
      final id = (await only())['id'];
      final cookie = await session();
      expect((await call('POST', 'reports/$id/action',
              body: {'action': 'mute_7d'}, cookie: cookie)).statusCode, 200);
      await expectLater(send(a, b), _rejects(403));
    });

    test('off without complete settings', () {
      AdminApi? from(Map<String, String> env) =>
          AdminApi.fromEnv(messages, matches, env);
      expect(from({}), isNull);
      expect(from({'ADMIN_PASSWORD_HASH': hashAdminPassword('x')}), isNull);
      expect(from({'ADMIN_TOTP_SECRET': secret}), isNull);
      expect(
          from({
            'ADMIN_PASSWORD_HASH': hashAdminPassword('x'),
            'ADMIN_TOTP_SECRET': secret,
          }),
          isNotNull);
    });
  });
}
