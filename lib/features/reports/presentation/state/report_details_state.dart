import '../../data/models/blacklist_report_details.dart';
import '../../data/models/report_review.dart';

enum ReportDetailsStatus { loading, loaded, notFound, failure }

class ReportDetailsState {
  const ReportDetailsState({
    this.status = ReportDetailsStatus.loading,
    this.details,
    this.reviewers = const [],
    this.updatedAt,
    this.errorMessage,
    this.isSaving = false,
    this.hasChanges = false,
  });

  final ReportDetailsStatus status;
  final BlacklistReportDetails? details;
  final List<ReportReviewer> reviewers;
  final DateTime? updatedAt;
  final String? errorMessage;
  final bool isSaving;
  final bool hasChanges;

  ReportDetailsState copyWith({
    ReportDetailsStatus? status,
    BlacklistReportDetails? details,
    List<ReportReviewer>? reviewers,
    DateTime? updatedAt,
    String? Function()? errorMessage,
    bool? isSaving,
    bool? hasChanges,
  }) {
    return ReportDetailsState(
      status: status ?? this.status,
      details: details ?? this.details,
      reviewers: reviewers ?? this.reviewers,
      updatedAt: updatedAt ?? this.updatedAt,
      errorMessage: errorMessage == null ? this.errorMessage : errorMessage(),
      isSaving: isSaving ?? this.isSaving,
      hasChanges: hasChanges ?? this.hasChanges,
    );
  }
}
