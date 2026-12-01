import 'package:flutter_test/flutter_test.dart';
import 'package:rent_easy_admin/core/resources/strings/dashboard_strings.dart';
import 'package:rent_easy_admin/features/dashboard/data/dashboard_mock_data.dart';
import 'package:rent_easy_admin/features/dashboard/data/models/dashboard_counts.dart';
import 'package:rent_easy_admin/features/dashboard/data/models/dashboard_summary.dart';

DashboardCounts _counts({int? pending, int? underReview}) => DashboardCounts(
  totalShops: 1,
  totalShopOwners: 1,
  totalItems: 1,
  totalCustomers: 1,
  totalRentals: 1,
  reportsPending: pending,
  reportsUnderReview: underReview,
  fetchedAt: DateTime(2026, 11, 30),
);

void main() {
  test('report counts are unknown until the real counts load', () {
    final DashboardSummary summary = DashboardMockData.summary(DateTime.now());
    expect(summary.reportsPending, isNull);
    expect(summary.reportsUnderReview, isNull);
    expect(
      DashboardStrings.reportsDetail(null, null),
      '— pending · — under review',
    );
  });

  test('loaded report counts fill the summary and the open total', () {
    final DashboardSummary empty = DashboardMockData.summary(DateTime.now());
    final DashboardSummary summary = empty.withCounts(
      _counts(pending: 4, underReview: 2),
    );
    expect(summary.reportsPending, 4);
    expect(summary.reportsUnderReview, 2);
    expect(summary.pendingWorkOpen, empty.pendingWorkOpen + 6);
    expect(DashboardStrings.reportsDetail(4, 2), '4 pending · 2 under review');
  });

  test('a failed report count keeps the last known value', () {
    final DashboardSummary loaded = DashboardMockData.summary(DateTime.now())
        .withCounts(_counts(pending: 4, underReview: 2));
    final DashboardSummary refreshed = loaded.withCounts(_counts());
    expect(refreshed.reportsPending, 4);
    expect(refreshed.reportsUnderReview, 2);
  });
}
