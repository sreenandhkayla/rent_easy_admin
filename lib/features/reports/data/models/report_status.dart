import '../../../../core/resources/strings/reports_strings.dart';

enum ReportStatus {
  pending(ReportsStrings.statusPending),
  underReview(ReportsStrings.statusUnderReview),
  resolved(ReportsStrings.statusResolved),
  dismissed(ReportsStrings.statusDismissed);

  const ReportStatus(this.label);

  final String label;

  bool get isClosed =>
      this == ReportStatus.resolved || this == ReportStatus.dismissed;

  static ReportStatus fromName(Object? name) => values.firstWhere(
    (status) => status.name == name,
    orElse: () => ReportStatus.pending,
  );
}
