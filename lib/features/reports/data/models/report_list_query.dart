import 'blacklist_report.dart';
import 'report_category.dart';
import 'report_status.dart';

class ReportListQuery {
  const ReportListQuery({this.status, this.category, this.submittedSince});

  static const int pageSize = 10;

  final ReportStatus? status;
  final ReportCategory? category;
  final DateTime? submittedSince;

  bool matches(BlacklistReport report) {
    final DateTime? since = submittedSince;
    final DateTime? submittedAt = report.submittedAt;
    return (status == null || report.status == status) &&
        (category == null || report.category == category) &&
        (since == null ||
            (submittedAt != null && !submittedAt.isBefore(since)));
  }

  @override
  bool operator ==(Object other) =>
      other is ReportListQuery &&
      other.status == status &&
      other.category == category &&
      other.submittedSince == submittedSince;

  @override
  int get hashCode => Object.hash(status, category, submittedSince);
}
