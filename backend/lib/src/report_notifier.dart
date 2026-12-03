import 'models.dart';

/// Tells the admin about a new report.
abstract class ReportNotifier {
  Future<void> reportReceived(ReportRecord report);
}

/// Placeholder until e-mail is set up: only writes a log line. Replace it in
/// `bin/server.dart` with an implementation that sends the mail.
class LogReportNotifier implements ReportNotifier {
  @override
  Future<void> reportReceived(ReportRecord report) async =>
      // ignore: avoid_print — the server's stdout IS the log.
      print('[report] new report ${report.id} (${report.reason}), '
          'e-mail is not set up yet');
}
