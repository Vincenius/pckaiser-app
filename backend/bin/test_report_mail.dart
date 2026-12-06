/// Sends one test report e-mail with the SMTP_* settings of the environment
/// (README "Admin dashboard"). Exit code 1 when it fails.
///   docker compose -f backend/deploy/docker-compose.yml exec server /test_report_mail
library;

import 'dart:io';

import 'package:backend/backend.dart';

Future<void> main() async {
  final mail = SmtpReportNotifier.fromEnv(Platform.environment);
  if (mail == null) {
    print('SMTP_HOST is not set or the SMTP_* settings are invalid.');
    exit(1);
  }
  print('Sending a test report e-mail to ${mail.to} ...');
  final ok = await mail.deliver(ReportRecord(
    id: 'test',
    matchId: 'test',
    reporter: 'test',
    target: 'test',
    reporterName: 'test',
    targetName: 'test',
    reason: 'test',
    comment: '',
    messageId: null,
    messages: const [],
    createdAt: DateTime.now().toUtc(),
  ));
  exit(ok ? 0 : 1);
}
