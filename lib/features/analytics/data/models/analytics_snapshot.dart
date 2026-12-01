import 'analytics_live_data.dart';
import 'analytics_range.dart';

enum AnalyticsMetric {
  shopRegistrations,
  ownerRegistrations,
  activeSubscriptions,
  verifiedRevenue,
}

class AnalyticsPoint {
  const AnalyticsPoint({
    required this.period,
    required this.value,
    this.previousYear,
  });

  final DateTime period;
  final int value;
  final int? previousYear;
}

class AnalyticsShare {
  const AnalyticsShare({required this.label, required this.value});

  final String label;
  final int value;
}

class ShopStatusBreakdown {
  const ShopStatusBreakdown({
    required this.active,
    required this.inactive,
    this.restricted,
    this.totalShops,
  });

  final int active;
  final int inactive;
  final int? restricted;
  final int? totalShops;

  int get total => active + inactive;

  ShopStatusBreakdown withRestricted(int? restricted, int? totalShops) =>
      ShopStatusBreakdown(
        active: active,
        inactive: inactive,
        restricted: restricted,
        totalShops: totalShops,
      );
}

class SubscriptionFigures {
  const SubscriptionFigures({
    required this.renewals,
    required this.paymentSuccessRate,
    required this.failedPayments,
    required this.multiShopOwners,
    this.expiries,
    this.expiringSoon,
  });

  final int renewals;
  final int? expiries;
  final int? expiringSoon;
  final double paymentSuccessRate;
  final int failedPayments;
  final int multiShopOwners;

  SubscriptionFigures withCounts({int? expiries, int? expiringSoon}) =>
      SubscriptionFigures(
        renewals: renewals,
        expiries: expiries,
        expiringSoon: expiringSoon,
        paymentSuccessRate: paymentSuccessRate,
        failedPayments: failedPayments,
        multiShopOwners: multiShopOwners,
      );
}

class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.monthly,
    required this.yearly,
    required this.shopStatus,
    required this.subscriptionFigures,
    required this.currentMonth,
    this.totalItems,
    this.totalRentals,
    this.totalCustomers,
    this.planShares,
  });

  final int? totalItems;
  final int? totalRentals;
  final int? totalCustomers;
  final Map<AnalyticsMetric, List<AnalyticsPoint>> monthly;
  final Map<AnalyticsMetric, List<AnalyticsPoint>> yearly;
  final List<AnalyticsShare>? planShares;
  final ShopStatusBreakdown shopStatus;
  final SubscriptionFigures subscriptionFigures;
  final DateTime currentMonth;

  int get planTotal =>
      (planShares ?? const []).fold(0, (sum, share) => sum + share.value);

  AnalyticsSnapshot withOverview(AnalyticsOverview overview) =>
      AnalyticsSnapshot(
        totalItems: overview.totalItems,
        totalRentals: overview.totalRentals,
        totalCustomers: overview.totalCustomers,
        monthly: monthly,
        yearly: yearly,
        planShares: overview.planShares,
        shopStatus: shopStatus.withRestricted(
          overview.restrictedShops,
          overview.totalShops,
        ),
        subscriptionFigures: subscriptionFigures.withCounts(
          expiries: subscriptionFigures.expiries,
          expiringSoon: overview.expiringSoon,
        ),
        currentMonth: currentMonth,
      );

  AnalyticsSnapshot withTrends(AnalyticsTrends trends) {
    final Map<AnalyticsMetric, List<AnalyticsPoint>> series = {
      AnalyticsMetric.shopRegistrations: ?trends.shopRegistrations,
      AnalyticsMetric.ownerRegistrations: ?trends.ownerRegistrations,
    };
    final bool isMonthly = trends.range.period == AnalyticsPeriod.monthly;
    return AnalyticsSnapshot(
      totalItems: totalItems,
      totalRentals: totalRentals,
      totalCustomers: totalCustomers,
      monthly: isMonthly ? {...monthly, ...series} : monthly,
      yearly: isMonthly ? yearly : {...yearly, ...series},
      planShares: planShares,
      shopStatus: shopStatus,
      subscriptionFigures: subscriptionFigures.withCounts(
        expiries: trends.expiries,
        expiringSoon: subscriptionFigures.expiringSoon,
      ),
      currentMonth: currentMonth,
    );
  }
}
