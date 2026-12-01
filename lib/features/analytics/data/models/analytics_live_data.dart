import '../../../../core/errors/failure.dart';
import 'analytics_range.dart';
import 'analytics_snapshot.dart';

class AnalyticsOverview {
  const AnalyticsOverview({
    required this.fetchedAt,
    this.totalItems,
    this.totalRentals,
    this.totalCustomers,
    this.totalShops,
    this.totalShopOwners,
    this.planShares,
    this.restrictedShops,
    this.expiringSoon,
    this.failure,
  });

  final DateTime fetchedAt;
  final int? totalItems;
  final int? totalRentals;
  final int? totalCustomers;
  final int? totalShops;
  final int? totalShopOwners;
  final List<AnalyticsShare>? planShares;
  final int? restrictedShops;
  final int? expiringSoon;
  final Failure? failure;

  bool get isComplete => failure == null;
}

class AnalyticsTrends {
  const AnalyticsTrends({
    required this.range,
    required this.fetchedAt,
    required this.hasPreviousYear,
    this.shopRegistrations,
    this.ownerRegistrations,
    this.expiries,
    this.failure,
  });

  final AnalyticsRange range;
  final DateTime fetchedAt;
  final bool hasPreviousYear;
  final List<AnalyticsPoint>? shopRegistrations;
  final List<AnalyticsPoint>? ownerRegistrations;
  final int? expiries;
  final Failure? failure;

  bool get isComplete => failure == null;
}
