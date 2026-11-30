import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/blacklist_report_details.dart';
import '../../data/models/report_review.dart';
import '../../data/repositories/reports_repository.dart';
import 'report_details_state.dart';

class ReportDetailsCubit extends Cubit<ReportDetailsState> {
  ReportDetailsCubit(this._repository, this.reportId)
    : super(const ReportDetailsState());

  final ReportsRepository _repository;
  final String? reportId;

  Future<void> load() async {
    final String? id = reportId;
    if (id == null || id.isEmpty) {
      emit(const ReportDetailsState(status: ReportDetailsStatus.notFound));
      return;
    }
    emit(
      state.copyWith(
        status: state.details == null ? ReportDetailsStatus.loading : null,
        errorMessage: () => null,
      ),
    );
    final details = _repository.fetchDetails(id);
    final reviewers = _repository.fetchReviewers();
    final detailsResult = await details;
    final reviewersResult = await reviewers;
    if (isClosed) return;
    detailsResult.match(
      (failure) => emit(
        state.copyWith(
          status: state.details == null ? ReportDetailsStatus.failure : null,
          errorMessage: () => failure.message,
        ),
      ),
      (loaded) => emit(
        ReportDetailsState(
          status: loaded == null
              ? ReportDetailsStatus.notFound
              : ReportDetailsStatus.loaded,
          details: loaded,
          reviewers: reviewersResult.getOrElse((_) => state.reviewers),
          updatedAt: DateTime.now(),
          hasChanges: state.hasChanges,
        ),
      ),
    );
  }

  Future<String?> assign(ReportReviewer? assignee, ReportReviewer actor) =>
      _review(AssignReport(assignee), actor);

  Future<String?> resolve(String decision, ReportReviewer actor) =>
      _review(CloseReport.resolve(decision), actor);

  Future<String?> dismiss(String reason, ReportReviewer actor) =>
      _review(CloseReport.dismiss(reason), actor);

  Future<String?> _review(
    ReportReviewAction action,
    ReportReviewer actor,
  ) async {
    final BlacklistReportDetails? details = state.details;
    if (details == null || state.isSaving) return null;
    emit(state.copyWith(isSaving: true));
    final result = await _repository.review(
      details.report.reportId,
      action,
      actor,
    );
    if (isClosed) return null;
    final String? failure = result.fold(
      (failure) => failure.message,
      (_) => null,
    );
    emit(
      state.copyWith(
        isSaving: false,
        hasChanges: failure == null ? true : null,
      ),
    );
    await load();
    return failure;
  }
}
