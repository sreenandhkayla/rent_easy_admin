import 'blacklist_report.dart';
import 'report_history_entry.dart';
import 'report_status.dart';

class ReportReviewer {
  const ReportReviewer({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ReportReviewer && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

class ReportReviewChange {
  const ReportReviewChange({
    required this.fields,
    required this.historyType,
    required this.closes,
    this.note,
  });

  final Map<String, Object?> fields;
  final ReportHistoryType historyType;
  final bool closes;
  final String? note;
}

sealed class ReportReviewAction {
  const ReportReviewAction();

  static const int maxNoteLength = 1000;

  bool get isValid => true;

  ReportReviewChange? changeFor(BlacklistReport report, ReportReviewer actor);
}

final class AssignReport extends ReportReviewAction {
  const AssignReport(this.assignee);

  final ReportReviewer? assignee;

  @override
  ReportReviewChange? changeFor(BlacklistReport report, ReportReviewer actor) {
    final ReportReviewer? assignee = this.assignee;
    if (assignee?.id == report.assignedAdminId) return null;
    final bool starts =
        assignee != null && report.status == ReportStatus.pending;
    return ReportReviewChange(
      fields: {
        if (starts) BlacklistReport.statusField: ReportStatus.underReview.name,
        BlacklistReport.assignedAdminIdField: assignee?.id,
        BlacklistReport.assignedAdminNameField: assignee?.name,
      },
      historyType: starts
          ? ReportHistoryType.reviewStarted
          : assignee == null
          ? ReportHistoryType.unassigned
          : ReportHistoryType.assigned,
      closes: false,
      note: assignee?.name,
    );
  }
}

final class CloseReport extends ReportReviewAction {
  const CloseReport.resolve(this.note) : status = ReportStatus.resolved;

  const CloseReport.dismiss(this.note) : status = ReportStatus.dismissed;

  final ReportStatus status;
  final String note;

  String get _note => note.trim();

  @override
  bool get isValid =>
      _note.isNotEmpty && _note.length <= ReportReviewAction.maxNoteLength;

  @override
  ReportReviewChange? changeFor(BlacklistReport report, ReportReviewer actor) {
    return ReportReviewChange(
      fields: {
        BlacklistReport.statusField: status.name,
        BlacklistReport.decisionNoteField: _note,
        BlacklistReport.decidedByIdField: actor.id,
        BlacklistReport.decidedByNameField: actor.name,
        if (report.assignedAdminId == null) ...{
          BlacklistReport.assignedAdminIdField: actor.id,
          BlacklistReport.assignedAdminNameField: actor.name,
        },
      },
      historyType: status == ReportStatus.resolved
          ? ReportHistoryType.resolved
          : ReportHistoryType.dismissed,
      closes: true,
      note: _note,
    );
  }
}
