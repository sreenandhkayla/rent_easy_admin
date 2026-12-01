import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:rent_easy_admin/core/errors/failure.dart';
import 'package:rent_easy_admin/features/analytics/data/analytics_mock_data.dart';
import 'package:rent_easy_admin/features/analytics/data/datasources/analytics_remote_data_source.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_live_data.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_range.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_snapshot.dart';
import 'package:rent_easy_admin/features/analytics/data/repositories/analytics_repository.dart';
import 'package:rent_easy_admin/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:rent_easy_admin/features/dashboard/data/models/dashboard_counts.dart';
import 'package:rent_easy_admin/features/dashboard/data/repositories/dashboard_repository.dart';
import 'package:rent_easy_admin/features/subscriptions/data/datasources/plans_remote_data_source.dart';
import 'package:rent_easy_admin/features/subscriptions/data/models/plan_definition.dart';
import 'package:rent_easy_admin/features/subscriptions/data/repositories/plans_repository.dart';

const Failure _failure = DataFailure('offline');

int _code(DateTime start) => start.year * 100 + start.month;

class _FakeAnalyticsSource implements AnalyticsRemoteDataSource {
  _FakeAnalyticsSource({this.failOwners = false, this.failAll = false});

  final bool failOwners;
  final bool failAll;
  int calls = 0;
  final List<(DateTime, DateTime)> shopRanges = [];

  Future<Either<Failure, int>> _result(int value) async {
    calls++;
    return failAll ? left(_failure) : right(value);
  }

  @override
  Future<Either<Failure, int>> countShopsRegistered(
    DateTime start,
    DateTime end,
  ) {
    shopRanges.add((start, end));
    return _result(_code(start));
  }

  @override
  Future<Either<Failure, int>> countOwnersRegistered(
    DateTime start,
    DateTime end,
  ) async {
    if (failOwners) return left(_failure);
    return _result(_code(start) + 1);
  }

  @override
  Future<Either<Failure, int>> countActiveSubscriptionsOnPlan(String planId) =>
      _result(switch (planId) {
        'basic' => 7,
        'pro' => 3,
        _ => 0,
      });

  @override
  Future<Either<Failure, int>> countRestrictedShops() => _result(4);

  @override
  Future<Either<Failure, int>> countExpiringSoon(DateTime limit) => _result(2);

  final List<(DateTime, DateTime)> expiredRanges = [];

  @override
  Future<Either<Failure, int>> countExpired(DateTime start, DateTime end) {
    expiredRanges.add((start, end));
    return _result(5);
  }
}

class _FakeDashboardSource implements DashboardRemoteDataSource {
  _FakeDashboardSource({this.fail = false});

  final bool fail;

  @override
  Future<Either<Failure, DashboardCounts>> fetchCounts() async => fail
      ? left(_failure)
      : right(
          DashboardCounts(
            totalShops: 40,
            totalShopOwners: 30,
            totalItems: 200,
            totalCustomers: 300,
            totalRentals: 400,
            reportsPending: 1,
            reportsUnderReview: 0,
            fetchedAt: DateTime.now(),
          ),
        );
}

class _FakePlansSource implements PlansRemoteDataSource {
  @override
  Future<Either<Failure, List<PlanDefinition>>> fetchPlans() async =>
      right(const [
        PlanDefinition(
          id: 'basic',
          name: 'Basic',
          price: 499,
          billingPeriod: PlanBillingPeriod.month,
          description: '',
          features: [],
          status: PlanStatus.active,
        ),
        PlanDefinition(
          id: 'pro',
          name: 'Pro',
          price: 999,
          billingPeriod: PlanBillingPeriod.month,
          description: '',
          features: [],
          status: PlanStatus.archived,
        ),
        PlanDefinition(
          id: 'old',
          name: 'Old',
          price: 99,
          billingPeriod: PlanBillingPeriod.month,
          description: '',
          features: [],
          status: PlanStatus.archived,
        ),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AnalyticsRepository _repository(
  _FakeAnalyticsSource source, {
  bool failTotals = false,
}) => AnalyticsRepository(
  source,
  DashboardRepository(_FakeDashboardSource(fail: failTotals)),
  PlansRepository(_FakePlansSource()),
);

T _value<T>(Either<Failure, T> result) =>
    result.getOrElse((_) => throw StateError('failed'));

Future<AnalyticsTrends> _trends(
  AnalyticsRepository repository,
  AnalyticsRange range,
  DateTime now, {
  bool withPreviousYear = false,
}) async => _value(
  await repository.fetchTrends(
    range,
    withPreviousYear: withPreviousYear,
    now: now,
  ),
);

void main() {
  final DateTime now = DateTime(2026, 3, 15, 10);
  final DateTime later = now.add(const Duration(minutes: 1));

  test('the last 6 months load only those months', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource();
    final AnalyticsTrends trends = await _trends(
      _repository(source),
      AnalyticsRange.last6Months,
      now,
    );
    final List<AnalyticsPoint> shops = trends.shopRegistrations!;
    expect(
      [for (final point in shops) point.period],
      [
        DateTime(2025, 10),
        DateTime(2025, 11),
        DateTime(2025, 12),
        DateTime(2026),
        DateTime(2026, 2),
        DateTime(2026, 3),
      ],
    );
    expect(shops.last.value, 202603);
    expect(shops.last.previousYear, isNull);
    expect(source.shopRanges, hasLength(6));
    expect(source.shopRanges, contains((DateTime(2025, 12), DateTime(2026))));
    expect(trends.ownerRegistrations!.last.value, 202604);
    expect(trends.expiries, 5);
    expect(source.expiredRanges.single, (
      DateTime(2025, 10),
      DateTime(2026, 4),
    ));
  });

  test('comparing also loads the same months a year earlier', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource();
    final AnalyticsTrends trends = await _trends(
      _repository(source),
      AnalyticsRange.last12Months,
      now,
      withPreviousYear: true,
    );
    final List<AnalyticsPoint> shops = trends.shopRegistrations!;
    expect(shops, hasLength(12));
    expect(shops.first.period, DateTime(2025, 4));
    expect(shops.first.previousYear, 202404);
    expect(shops.last.previousYear, 202503);
    expect(source.shopRanges, hasLength(24));
    expect(trends.hasPreviousYear, isTrue);
  });

  test('the last 3 years load whole years', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource();
    final AnalyticsTrends trends = await _trends(
      _repository(source),
      AnalyticsRange.last3Years,
      now,
      withPreviousYear: true,
    );
    expect(
      [for (final point in trends.shopRegistrations!) point.period.year],
      [2024, 2025, 2026],
    );
    expect(source.shopRanges.last, (DateTime(2026), DateTime(2027)));
    expect(trends.hasPreviousYear, isFalse);
    expect(source.expiredRanges.single, (DateTime(2024), DateTime(2027)));
  });

  test('each range is cached, and comparing reloads a range without last '
      'year', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource();
    final AnalyticsRepository repository = _repository(source);
    await _trends(repository, AnalyticsRange.last6Months, now);
    final int reads = source.calls;
    await _trends(repository, AnalyticsRange.last6Months, later);
    expect(source.calls, reads);
    await _trends(
      repository,
      AnalyticsRange.last6Months,
      later,
      withPreviousYear: true,
    );
    expect(source.calls, greaterThan(reads));
    final int withLastYear = source.calls;
    await _trends(repository, AnalyticsRange.last6Months, later);
    expect(source.calls, withLastYear);
    await _trends(repository, AnalyticsRange.last12Months, later);
    expect(source.calls, greaterThan(withLastYear));
  });

  test('the overview counts plans, restrictions and expiring soon', () async {
    final AnalyticsOverview overview = _value(
      await _repository(_FakeAnalyticsSource()).fetchOverview(now: now),
    );
    expect(
      [for (final share in overview.planShares!) (share.label, share.value)],
      [('Basic', 7), ('Pro', 3)],
    );
    expect(overview.restrictedShops, 4);
    expect(overview.expiringSoon, 2);
    expect(overview.totalItems, 200);
    expect(overview.totalShops, 40);
    expect(overview.isComplete, isTrue);
  });

  test('the overview is cached until refreshed', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource();
    final AnalyticsRepository repository = _repository(source);
    await repository.fetchOverview(now: now);
    final int reads = source.calls;
    await repository.fetchOverview(now: later);
    expect(source.calls, reads);
    await repository.fetchOverview(now: later, refresh: true);
    expect(source.calls, reads * 2);
  });

  test('a failed series is left out and not cached', () async {
    final _FakeAnalyticsSource source = _FakeAnalyticsSource(failOwners: true);
    final AnalyticsRepository repository = _repository(source);
    final AnalyticsTrends trends = await _trends(
      repository,
      AnalyticsRange.last6Months,
      now,
    );
    expect(trends.ownerRegistrations, isNull);
    expect(trends.shopRegistrations, hasLength(6));
    expect(trends.failure, _failure);
    final int reads = source.calls;
    await _trends(repository, AnalyticsRange.last6Months, now);
    expect(source.calls, greaterThan(reads));
  });

  test('everything failing is a failure', () async {
    final AnalyticsRepository repository = _repository(
      _FakeAnalyticsSource(failAll: true),
      failTotals: true,
    );
    final overview = await repository.fetchOverview(now: now);
    final trends = await repository.fetchTrends(
      AnalyticsRange.last6Months,
      withPreviousYear: false,
      now: now,
    );
    expect(overview.getLeft().toNullable(), _failure);
    expect(trends.getLeft().toNullable(), _failure);
  });

  test('live figures replace the integrated parts of the snapshot', () {
    final AnalyticsSnapshot snapshot = AnalyticsMockData.snapshot(now)
        .withOverview(
          AnalyticsOverview(
            fetchedAt: now,
            totalItems: 9,
            restrictedShops: 3,
            totalShops: 30,
            expiringSoon: 1,
          ),
        )
        .withTrends(
          AnalyticsTrends(
            range: AnalyticsRange.last3Years,
            fetchedAt: now,
            hasPreviousYear: false,
            shopRegistrations: [
              AnalyticsPoint(period: DateTime(2026), value: 11),
            ],
            expiries: 6,
          ),
        );
    expect(snapshot.totalItems, 9);
    expect(snapshot.totalRentals, isNull);
    expect(snapshot.planShares, isNull);
    expect(snapshot.shopStatus.restricted, 3);
    expect(snapshot.shopStatus.totalShops, 30);
    expect(snapshot.subscriptionFigures.expiringSoon, 1);
    expect(snapshot.subscriptionFigures.expiries, 6);
    final yearly = snapshot.yearly;
    expect(yearly[AnalyticsMetric.shopRegistrations]!.single.value, 11);
    expect(yearly.containsKey(AnalyticsMetric.ownerRegistrations), isFalse);
    final monthly = snapshot.monthly;
    expect(monthly.containsKey(AnalyticsMetric.shopRegistrations), isFalse);
    expect(monthly[AnalyticsMetric.verifiedRevenue], hasLength(12));
    expect(
      monthly[AnalyticsMetric.verifiedRevenue]!.last.period,
      DateTime(2026, 3),
    );
  });
}
