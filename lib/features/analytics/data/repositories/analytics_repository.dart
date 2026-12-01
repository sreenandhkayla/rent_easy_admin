import 'package:fpdart/fpdart.dart';

import '../../../../core/errors/failure.dart';
import '../../../dashboard/data/models/dashboard_counts.dart';
import '../../../dashboard/data/repositories/dashboard_repository.dart';
import '../../../shops/data/models/shop.dart';
import '../../../subscriptions/data/models/plan_definition.dart';
import '../../../subscriptions/data/repositories/plans_repository.dart';
import '../datasources/analytics_remote_data_source.dart';
import '../models/analytics_live_data.dart';
import '../models/analytics_range.dart';
import '../models/analytics_snapshot.dart';

typedef PeriodCount = Future<Either<Failure, int>> Function(
  DateTime start,
  DateTime end,
);

class AnalyticsRepository {
  AnalyticsRepository(this._dataSource, this._dashboard, this._plans);

  static const Duration cacheDuration = Duration(minutes: 5);

  final AnalyticsRemoteDataSource _dataSource;
  final DashboardRepository _dashboard;
  final PlansRepository _plans;

  AnalyticsOverview? _overview;
  final Map<AnalyticsRange, AnalyticsTrends> _trends = {};

  Future<Either<Failure, AnalyticsOverview>> fetchOverview({
    bool refresh = false,
    DateTime? now,
  }) async {
    final DateTime today = now ?? DateTime.now();
    final AnalyticsOverview? cached = _overview;
    if (!refresh && cached != null && _isFresh(cached.fetchedAt, today)) {
      return right(cached);
    }
    final (counts, planShares, restricted, expiringSoon) = await (
      _dashboard.fetchCounts(refresh: refresh),
      _planShares(),
      _dataSource.countRestrictedShops(),
      _dataSource.countExpiringSoon(today.add(Shop.expiringSoonWindow)),
    ).wait;

    final DashboardCounts? totals = counts.toNullable();
    final bool totalsMissing =
        totals == null ||
        totals.totalItems == null ||
        totals.totalRentals == null ||
        totals.totalCustomers == null ||
        totals.totalShops == null ||
        totals.totalShopOwners == null;
    final List<Either<Failure, Object>> figures = [
      planShares,
      restricted,
      expiringSoon,
    ];
    final List<Failure> failures = [
      if (totalsMissing)
        if (counts.getLeft().toNullable() ?? totals?.failure
            case final Failure failure)
          failure,
      ..._failures(figures),
    ];
    if (totalsMissing && figures.every((result) => result.isLeft())) {
      return left(failures.first);
    }
    final AnalyticsOverview overview = AnalyticsOverview(
      fetchedAt: today,
      totalItems: totals?.totalItems,
      totalRentals: totals?.totalRentals,
      totalCustomers: totals?.totalCustomers,
      totalShops: totals?.totalShops,
      totalShopOwners: totals?.totalShopOwners,
      planShares: planShares.toNullable(),
      restrictedShops: restricted.toNullable(),
      expiringSoon: expiringSoon.toNullable(),
      failure: failures.firstOrNull,
    );
    _overview = overview.isComplete ? overview : null;
    return right(overview);
  }

  Future<Either<Failure, AnalyticsTrends>> fetchTrends(
    AnalyticsRange range, {
    required bool withPreviousYear,
    bool refresh = false,
    DateTime? now,
  }) async {
    final DateTime today = now ?? DateTime.now();
    if (refresh) _trends.clear();
    final bool previousYear =
        withPreviousYear && range.period == AnalyticsPeriod.monthly;
    final AnalyticsTrends? cached = _trends[range];
    if (cached != null &&
        _isFresh(cached.fetchedAt, today) &&
        (cached.hasPreviousYear || !previousYear)) {
      return right(cached);
    }
    final List<DateTime> starts = range.periodStarts(today);
    final (shops, owners, expiries) = await (
      _series(_dataSource.countShopsRegistered, range, starts, previousYear),
      _series(_dataSource.countOwnersRegistered, range, starts, previousYear),
      _dataSource.countExpired(starts.first, range.periodEnd(starts.last)),
    ).wait;

    final List<Either<Failure, Object>> figures = [shops, owners, expiries];
    final List<Failure> failures = _failures(figures);
    if (failures.length == figures.length) return left(failures.first);
    final AnalyticsTrends trends = AnalyticsTrends(
      range: range,
      fetchedAt: today,
      hasPreviousYear: previousYear,
      shopRegistrations: shops.toNullable(),
      ownerRegistrations: owners.toNullable(),
      expiries: expiries.toNullable(),
      failure: failures.firstOrNull,
    );
    if (trends.isComplete) {
      _trends[range] = trends;
    } else {
      _trends.remove(range);
    }
    return right(trends);
  }

  bool _isFresh(DateTime fetchedAt, DateTime now) =>
      now.difference(fetchedAt) < cacheDuration;

  Future<Either<Failure, List<AnalyticsPoint>>> _series(
    PeriodCount count,
    AnalyticsRange range,
    List<DateTime> starts,
    bool previousYear,
  ) async {
    final List<Either<Failure, int>> results = await Future.wait([
      for (final DateTime start in starts) count(start, range.periodEnd(start)),
      if (previousYear)
        for (final DateTime start in starts)
          count(
            DateTime(start.year - 1, start.month),
            DateTime(start.year - 1, start.month + 1),
          ),
    ]);
    return _all(results).map(
      (values) => [
        for (int i = 0; i < starts.length; i++)
          AnalyticsPoint(
            period: starts[i],
            value: values[i],
            previousYear: previousYear ? values[i + starts.length] : null,
          ),
      ],
    );
  }

  Future<Either<Failure, List<AnalyticsShare>>> _planShares() async {
    final Either<Failure, List<PlanDefinition>> plans = await _plans
        .fetchPlans();
    return plans.match((failure) async => left(failure), (plans) async {
      final List<Either<Failure, int>> results = await Future.wait([
        for (final PlanDefinition plan in plans)
          _dataSource.countActiveSubscriptionsOnPlan(plan.id),
      ]);
      return _all(results).map(
        (values) => [
          for (int i = 0; i < plans.length; i++)
            if (!plans[i].isArchived || values[i] > 0)
              AnalyticsShare(label: plans[i].name, value: values[i]),
        ],
      );
    });
  }

  List<Failure> _failures(List<Either<Failure, Object>> results) => [
    for (final Either<Failure, Object> result in results)
      if (result.getLeft().toNullable() case final Failure failure) failure,
  ];

  Either<Failure, List<int>> _all(List<Either<Failure, int>> results) {
    final List<int> values = [];
    for (final Either<Failure, int> result in results) {
      switch (result) {
        case Left(:final value):
          return left(value);
        case Right(:final value):
          values.add(value);
      }
    }
    return right(values);
  }
}
