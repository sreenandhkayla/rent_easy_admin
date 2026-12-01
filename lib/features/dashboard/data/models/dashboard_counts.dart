import '../../../../core/errors/failure.dart';

class DashboardCounts {
  const DashboardCounts({
    required this.totalShops,
    required this.totalShopOwners,
    required this.totalItems,
    required this.totalCustomers,
    required this.totalRentals,
    required this.reportsPending,
    required this.reportsUnderReview,
    required this.fetchedAt,
    this.failure,
  });

  final int? totalShops;
  final int? totalShopOwners;
  final int? totalItems;
  final int? totalCustomers;
  final int? totalRentals;
  final int? reportsPending;
  final int? reportsUnderReview;
  final DateTime fetchedAt;
  final Failure? failure;

  bool get isComplete => failure == null;
}
