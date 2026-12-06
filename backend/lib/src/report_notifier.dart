import 'dart:async';

import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

import 'chat_models.dart';

/// Tells the admin about a new report.
abstract class ReportNotifier {
  Future<void> reportReceived(ReportRecord report);
}

/// Fallback without SMTP settings: only writes a log line.
class LogReportNotifier implements ReportNotifier {
  @override
  Future<void> reportReceived(ReportRecord report) async =>
      // ignore: avoid_print — the server's stdout IS the log.
      print('[report] new report ${report.id} (${report.reason}), '
          'e-mail is not set up');
}

/// Sends the admin an e-mail per new report. The mail holds only the report
/// id, reason and time plus a link to the admin page: no player names, no
/// messages (those stay behind the admin login).
class SmtpReportNotifier implements ReportNotifier {
  SmtpReportNotifier({
    required this.server,
    required this.from,
    required this.to,
    this.adminUrl = defaultAdminUrl,
    Future<void> Function(Message message)? send,
  }) : _send = send;

  static const String defaultAdminUrl = 'https://pckaiser.com/admin/';
  static const Duration timeout = Duration(seconds: 30);

  /// Env: SMTP_HOST, SMTP_PORT (default 465; 465 = SSL, else STARTTLS),
  /// SMTP_USER, SMTP_PASSWORD, SMTP_FROM (default SMTP_USER),
  /// REPORT_EMAIL_TO (default SMTP_FROM), ADMIN_URL (default
  /// [defaultAdminUrl]). Null without SMTP_HOST or with invalid values.
  static SmtpReportNotifier? fromEnv(Map<String, String> env) {
    String v(String key) => (env[key] ?? '').trim();
    final host = v('SMTP_HOST');
    if (host.isEmpty) return null;
    final port = v('SMTP_PORT').isEmpty ? 465 : int.tryParse(v('SMTP_PORT'));
    final user = v('SMTP_USER');
    final from = v('SMTP_FROM').isEmpty ? user : v('SMTP_FROM');
    final to = v('REPORT_EMAIL_TO').isEmpty ? from : v('REPORT_EMAIL_TO');
    if (port == null || port <= 0 || !from.contains('@') || !to.contains('@')) {
      print('[report] invalid SMTP_* settings, e-mail stays off');
      return null;
    }
    return SmtpReportNotifier(
      server: SmtpServer(host,
          port: port,
          ssl: port == 465,
          username: user.isEmpty ? null : user,
          password: env['SMTP_PASSWORD']),
      from: from,
      to: to,
      adminUrl: v('ADMIN_URL').isEmpty ? defaultAdminUrl : v('ADMIN_URL'),
    );
  }

  final SmtpServer server;
  final String from;
  final String to;
  final String adminUrl;
  final Future<void> Function(Message message)? _send;

  Message messageFor(ReportRecord report) => Message()
    ..from = Address(from, 'PCKaiser')
    ..recipients.add(to)
    ..subject = 'PCKaiser: neue Meldung (${report.reason})'
    ..text = 'Ein Spieler hat eine Nachricht gemeldet.\n\n'
        'Meldung: ${report.id}\n'
        'Grund: ${report.reason}\n'
        'Zeit: ${report.createdAt.toUtc().toIso8601String()}\n\n'
        'Bearbeiten: $adminUrl\n';

  /// Returns at once: the mail goes out in the background, so a slow or
  /// unreachable mail server never holds up the player's report.
  @override
  Future<void> reportReceived(ReportRecord report) async {
    unawaited(deliver(report));
  }

  /// Sends the mail and logs the outcome; never throws.
  Future<bool> deliver(ReportRecord report) async {
    try {
      final message = messageFor(report);
      final send = _send;
      if (send != null) {
        await send(message);
      } else {
        await smtpSend(message, server, timeout: timeout);
      }
      print('[report] e-mail sent for report ${report.id}');
      return true;
    } on Object catch (e) {
      print('[report] e-mail for report ${report.id} failed: $e');
      return false;
    }
  }
}

/// `mailer`'s top-level `send`, renamed so it does not clash.
Future<SendReport> smtpSend(Message message, SmtpServer server,
        {Duration? timeout}) =>
    send(message, server, timeout: timeout);
