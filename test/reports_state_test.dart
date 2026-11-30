import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rent_easy_admin/core/utils/app_formatters.dart';
import 'package:rent_easy_admin/features/reports/data/models/blacklist_report.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_category.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_status.dart';
import 'package:rent_easy_admin/features/reports/presentation/state/reports_state.dart';

BlacklistReport _report(int number, {String status = 'pending'}) =>
    BlacklistReport.fromDocument('r$number', {
      'reportNumber': number,
      'shopName': 'Kumar Rentals',
      'category': 'damagedItem',
      'status': status,
      'submittedAt': Timestamp.fromDate(DateTime.now()),
    });

void main() {
  test('phone numbers show only their last four digits', () {
    expect(AppFormatters.maskedPhone('+91 98765 43210'), '•••••3210');
    expect(AppFormatters.maskedPhone('4471'), '•••••');
    expect(AppFormatters.maskedPhone(''), '•••••');
  });

  test('date filters start the given number of days back, today included', () {
    final DateTime today = DateTime(2026, 11, 30);
    expect(ReportDateFilter.any.since(today), isNull);
    expect(ReportDateFilter.last7Days.since(today), DateTime(2026, 11, 24));
  });

  test('tab counts add up the per-status counts', () {
    const ReportsState state = ReportsState(
      statusCounts: {ReportStatus.pending: 3, ReportStatus.resolved: 2},
    );
    expect(state.countFor(ReportStatusFilter.all), 5);
    expect(state.countFor(ReportStatusFilter.pending), 3);
    expect(state.countFor(ReportStatusFilter.dismissed), 0);
  });

  test('search results are filtered and paged locally', () {
    final List<BlacklistReport> matches = [
      for (int number = 1001; number <= 1012; number++) _report(number),
      _report(1013, status: 'resolved'),
    ];
    ReportsState state = ReportsState(
      activeSearch: 'kumar',
      searchMatches: matches,
      statusFilter: ReportStatusFilter.pending,
      category: ReportCategory.damagedItem,
    );
    expect(state.totalCount, 12);
    expect(state.pageCount, 2);
    expect(state.visibleRows.length, 10);
    state = state.copyWith(page: 2);
    expect(state.firstRowNumber, 11);
    expect(state.visibleRows.map((report) => report.reportNumber), [
      1011,
      1012,
    ]);
  });

  test('browsing uses the server rows and total', () {
    final ReportsState state = ReportsState(
      rows: [_report(1001)],
      serverTotal: 21,
    );
    expect(state.isSearching, isFalse);
    expect(state.totalCount, 21);
    expect(state.pageCount, 3);
    expect(state.visibleRows.single.reportNumber, 1001);
  });
}
