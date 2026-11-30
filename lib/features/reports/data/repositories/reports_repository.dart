import 'package:fpdart/fpdart.dart';

import '../../../../core/data/admin_record.dart';
import '../../../../core/data/admins_remote_data_source.dart';
import '../../../../core/data/cursor_pager.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/widgets/admin_shell/admin_section.dart';
import '../datasources/reports_remote_data_source.dart';
import '../models/blacklist_report.dart';
import '../models/blacklist_report_details.dart';
import '../models/report_list_query.dart';
import '../models/report_review.dart';
import '../models/report_search.dart';
import '../models/report_status.dart';

class ReportsRepository {
  ReportsRepository(this._dataSource, this._adminsDataSource);

  final ReportsRemoteDataSource _dataSource;
  final AdminsRemoteDataSource _adminsDataSource;

  final CursorPager<BlacklistReport> _pager = CursorPager<BlacklistReport>();
  final Map<ReportListQuery, int> _counts = {};
  final Map<String, List<BlacklistReport>> _searchMatches = {};
  Map<ReportStatus, int>? _statusCounts;
  List<ReportReviewer>? _reviewers;

  void clear() {
    _pager.clear();
    _counts.clear();
    _searchMatches.clear();
    _statusCounts = null;
  }

  Future<Either<Failure, List<BlacklistReport>>> fetchPage(
    ReportListQuery query,
    int page,
  ) => _pager.page(
    query,
    page,
    (startAfter) => _dataSource.fetchPage(query, startAfter: startAfter),
  );

  Future<Either<Failure, int>> count(ReportListQuery query) async {
    final int? cached = _counts[query];
    if (cached != null) return right(cached);
    final result = await _dataSource.count(query);
    return result.map((total) => _counts[query] = total);
  }

  Future<Either<Failure, Map<ReportStatus, int>>> countByStatus() async {
    final Map<ReportStatus, int>? cached = _statusCounts;
    if (cached != null) return right(cached);
    final result = await _dataSource.countByStatus();
    return result.map((counts) => _statusCounts = counts);
  }

  Future<Either<Failure, List<BlacklistReport>>> findSearchMatches(
    String term,
  ) async {
    final String key = ReportSearch.normalize(term);
    final List<BlacklistReport>? cached = _searchMatches[key];
    if (cached != null) return right(cached);
    final int? reportNumber = ReportSearch.reportNumberFor(key);
    final results = await Future.wait([
      if (reportNumber != null) _dataSource.findByReportNumber(reportNumber),
      _dataSource.findByShopName(ReportSearch.shopNamePrefixesFor(key)),
    ]);
    for (final result in results) {
      if (result case Left(:final value)) return left(value);
    }
    final Map<String, BlacklistReport> matches = {
      for (final result in results)
        for (final BlacklistReport report in result.getOrElse((_) => const []))
          if (ReportSearch.matches(report, key)) report.reportId: report,
    };
    final List<BlacklistReport> sorted = matches.values.toList()
      ..sort(_newestFirst);
    return right(_searchMatches[key] = sorted);
  }

  Future<Either<Failure, BlacklistReportDetails?>> fetchDetails(
    String reportId,
  ) async {
    final reportResult = await _dataSource.fetchReport(reportId);
    if (reportResult case Left(:final value)) return left(value);
    final BlacklistReport? report = reportResult.getOrElse((_) => null);
    if (report == null) return right(null);
    final history = await _dataSource.fetchHistory(reportId);
    return history.map(
      (entries) => BlacklistReportDetails(report: report, history: entries),
    );
  }

  Future<Either<Failure, List<ReportReviewer>>> fetchReviewers() async {
    final List<ReportReviewer>? cached = _reviewers;
    if (cached != null) return right(cached);
    final result = await _adminsDataSource.fetchAll();
    return result.map(
      (admins) => _reviewers = [
        for (final AdminRecord admin in admins)
          if (admin.isActive &&
              admin.id.isNotEmpty &&
              admin.canAccess(AdminSection.reportsAndComplaints))
            ReportReviewer(id: admin.id, name: admin.name),
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    );
  }

  Future<Either<Failure, Unit>> review(
    String reportId,
    ReportReviewAction action,
    ReportReviewer actor,
  ) async {
    final result = await _dataSource.review(reportId, action, actor);
    if (result.isRight()) clear();
    return result;
  }

  static int _newestFirst(BlacklistReport a, BlacklistReport b) {
    final DateTime? first = a.submittedAt;
    final DateTime? second = b.submittedAt;
    if (first == null && second == null) return 0;
    if (first == null) return 1;
    if (second == null) return -1;
    return second.compareTo(first);
  }
}
