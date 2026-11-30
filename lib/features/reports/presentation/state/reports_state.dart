import 'dart:math' as math;

import '../../../../core/resources/strings/reports_strings.dart';
import '../../data/models/blacklist_report.dart';
import '../../data/models/report_category.dart';
import '../../data/models/report_list_query.dart';
import '../../data/models/report_status.dart';

enum ReportStatusFilter {
  all(ReportsStrings.statusAll, null),
  pending(ReportsStrings.statusPending, ReportStatus.pending),
  underReview(ReportsStrings.statusUnderReview, ReportStatus.underReview),
  resolved(ReportsStrings.statusResolved, ReportStatus.resolved),
  dismissed(ReportsStrings.statusDismissed, ReportStatus.dismissed);

  const ReportStatusFilter(this.label, this.status);

  final String label;
  final ReportStatus? status;
}

enum ReportDateFilter {
  any(ReportsStrings.dateAny, null),
  last7Days(ReportsStrings.dateLast7Days, 7),
  last30Days(ReportsStrings.dateLast30Days, 30),
  last90Days(ReportsStrings.dateLast90Days, 90);

  const ReportDateFilter(this.label, this.days);

  final String label;
  final int? days;

  DateTime? since(DateTime today) {
    final int? range = days;
    return range == null ? null : today.subtract(Duration(days: range - 1));
  }
}

class ReportsState {
  const ReportsState({
    this.isLoading = true,
    this.hasLoaded = false,
    this.errorMessage,
    this.rows = const [],
    this.searchMatches = const [],
    this.serverTotal = 0,
    this.statusCounts = const {},
    this.updatedAt,
    this.query = '',
    this.activeSearch = '',
    this.statusFilter = ReportStatusFilter.all,
    this.category,
    this.dateFilter = ReportDateFilter.any,
    this.page = 1,
  });

  static const int pageSize = ReportListQuery.pageSize;

  final bool isLoading;
  final bool hasLoaded;
  final String? errorMessage;
  final List<BlacklistReport> rows;
  final List<BlacklistReport> searchMatches;
  final int serverTotal;
  final Map<ReportStatus, int> statusCounts;
  final DateTime? updatedAt;
  final String query;
  final String activeSearch;
  final ReportStatusFilter statusFilter;
  final ReportCategory? category;
  final ReportDateFilter dateFilter;
  final int page;

  bool get isSearching => activeSearch.isNotEmpty;

  bool get hasFilters =>
      isSearching ||
      statusFilter != ReportStatusFilter.all ||
      category != null ||
      dateFilter != ReportDateFilter.any;

  int get totalReports =>
      statusCounts.values.fold(0, (total, count) => total + count);

  int countFor(ReportStatusFilter filter) {
    final ReportStatus? status = filter.status;
    return status == null ? totalReports : statusCounts[status] ?? 0;
  }

  ReportListQuery get listQuery {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    return ReportListQuery(
      status: statusFilter.status,
      category: category,
      submittedSince: dateFilter.since(today),
    );
  }

  List<BlacklistReport> get _filteredMatches {
    final ReportListQuery query = listQuery;
    return searchMatches.where(query.matches).toList();
  }

  int get totalCount => isSearching ? _filteredMatches.length : serverTotal;

  int get pageCount => math.max(1, (totalCount / pageSize).ceil());

  int get firstRowNumber => totalCount == 0 ? 0 : (page - 1) * pageSize + 1;

  List<BlacklistReport> get visibleRows => isSearching
      ? _filteredMatches.skip((page - 1) * pageSize).take(pageSize).toList()
      : rows;

  ReportsState copyWith({
    bool? isLoading,
    bool? hasLoaded,
    String? Function()? errorMessage,
    List<BlacklistReport>? rows,
    List<BlacklistReport>? searchMatches,
    int? serverTotal,
    Map<ReportStatus, int>? statusCounts,
    DateTime? updatedAt,
    String? query,
    String? activeSearch,
    ReportStatusFilter? statusFilter,
    ReportCategory? Function()? category,
    ReportDateFilter? dateFilter,
    int? page,
  }) {
    return ReportsState(
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      errorMessage: errorMessage == null ? this.errorMessage : errorMessage(),
      rows: rows ?? this.rows,
      searchMatches: searchMatches ?? this.searchMatches,
      serverTotal: serverTotal ?? this.serverTotal,
      statusCounts: statusCounts ?? this.statusCounts,
      updatedAt: updatedAt ?? this.updatedAt,
      query: query ?? this.query,
      activeSearch: activeSearch ?? this.activeSearch,
      statusFilter: statusFilter ?? this.statusFilter,
      category: category == null ? this.category : category(),
      dateFilter: dateFilter ?? this.dateFilter,
      page: page ?? this.page,
    );
  }
}
