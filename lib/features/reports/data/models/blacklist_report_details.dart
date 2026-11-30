import 'blacklist_report.dart';
import 'report_history_entry.dart';

class BlacklistReportDetails {
  const BlacklistReportDetails({required this.report, required this.history});

  final BlacklistReport report;
  final List<ReportHistoryEntry> history;
}
