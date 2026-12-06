import 'package:backend/backend.dart';
import 'package:mailer/mailer.dart';
import 'package:test/test.dart';

ReportRecord _report() => ReportRecord(
      id: 'r1',
      matchId: 'm1',
      reporter: 'p1',
      target: 'p2',
      reporterName: 'Anna',
      targetName: 'Bodo',
      reason: 'insult',
      comment: 'geheim',
      messageId: null,
      messages: const [],
      createdAt: DateTime.utc(2026, 12, 6, 12),
    );

void main() {
  group('SmtpReportNotifier.fromEnv', () {
    test('off without SMTP_HOST', () {
      expect(SmtpReportNotifier.fromEnv({}), isNull);
      expect(SmtpReportNotifier.fromEnv({'SMTP_USER': 'a@b.de'}), isNull);
    });

    test('defaults: port 465 with SSL, from = user, to = from', () {
      final n = SmtpReportNotifier.fromEnv(
          {'SMTP_HOST': 'smtp.x.de', 'SMTP_USER': 'a@x.de'})!;
      expect(n.server.port, 465);
      expect(n.server.ssl, isTrue);
      expect(n.from, 'a@x.de');
      expect(n.to, 'a@x.de');
      expect(n.adminUrl, SmtpReportNotifier.defaultAdminUrl);
    });

    test('port 587 uses STARTTLS; explicit recipient', () {
      final n = SmtpReportNotifier.fromEnv({
        'SMTP_HOST': 'smtp.x.de',
        'SMTP_PORT': '587',
        'SMTP_FROM': 'bot@x.de',
        'REPORT_EMAIL_TO': 'admin@x.de',
      })!;
      expect(n.server.ssl, isFalse);
      expect(n.server.allowInsecure, isFalse);
      expect(n.to, 'admin@x.de');
    });

    test('invalid port or address keeps e-mail off', () {
      expect(
          SmtpReportNotifier.fromEnv(
              {'SMTP_HOST': 'h', 'SMTP_PORT': 'x', 'SMTP_FROM': 'a@b.de'}),
          isNull);
      expect(SmtpReportNotifier.fromEnv({'SMTP_HOST': 'h'}), isNull);
    });
  });

  test('the mail names no players and holds no messages', () {
    final n = SmtpReportNotifier.fromEnv(
        {'SMTP_HOST': 'h', 'SMTP_FROM': 'a@b.de'})!;
    final m = n.messageFor(_report());
    expect(m.subject, contains('insult'));
    expect(m.text, contains('r1'));
    expect(m.text, contains(SmtpReportNotifier.defaultAdminUrl));
    for (final secret in ['Anna', 'Bodo', 'geheim', 'p1', 'p2']) {
      expect(m.text, isNot(contains(secret)));
    }
  });

  test('reportReceived returns before the send and never throws', () async {
    final sent = <Message>[];
    var fail = false;
    final n = SmtpReportNotifier(
      server: SmtpReportNotifier.fromEnv(
              {'SMTP_HOST': 'h', 'SMTP_FROM': 'a@b.de'})!
          .server,
      from: 'a@b.de',
      to: 'a@b.de',
      send: (m) async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (fail) throw StateError('down');
        sent.add(m);
      },
    );
    await n.reportReceived(_report());
    expect(sent, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sent, hasLength(1));
    fail = true;
    expect(await n.deliver(_report()), isFalse);
  });
}
