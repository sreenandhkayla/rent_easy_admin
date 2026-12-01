import 'dashboard_counts.dart';

enum ActivityType {
  verifiedRenewal,
  subscriptionActivated,
  branchRegistered,
  subscriptionExpired,
  shopRestricted,
  ownerRegistered,
}

class ActivityEntry {
  const ActivityEntry({
    required this.type,
    required this.subject,
    required this.detail,
    required this.date,
  });

  final ActivityType type;
  final String subject;
  final String detail;
  final DateTime date;
}

class DashboardSummary {
  const DashboardSummary({
    required this.subscribedShops,
    required this.activeSubscriptions,
    required this.unsubscribedShops,
    required this.expiringSoon,
    required this.expiredSubscriptions,
    required this.restrictedShops,
    required this.failedPaymentsThisMonth,
    required this.failedPaymentsPendingVerification,
    required this.activities,
    required this.updatedAt,
    this.totalShops,
    this.totalShopOwners,
    this.totalItems,
    this.totalRentals,
    this.totalCustomers,
    this.reportsPending,
    this.reportsUnderReview,
  });

  final int? totalShops;
  final int subscribedShops;
  final int? totalShopOwners;
  final int? totalItems;
  final int? totalRentals;
  final int? totalCustomers;
  final int activeSubscriptions;
  final int unsubscribedShops;
  final int expiringSoon;
  final int expiredSubscriptions;
  final int? reportsPending;
  final int? reportsUnderReview;
  final int restrictedShops;
  final int failedPaymentsThisMonth;
  final int failedPaymentsPendingVerification;
  final List<ActivityEntry> activities;
  final DateTime updatedAt;

  DashboardSummary withCounts(DashboardCounts counts) => DashboardSummary(
    totalShops: counts.totalShops ?? totalShops,
    subscribedShops: subscribedShops,
    totalShopOwners: counts.totalShopOwners ?? totalShopOwners,
    totalItems: counts.totalItems ?? totalItems,
    totalRentals: counts.totalRentals ?? totalRentals,
    totalCustomers: counts.totalCustomers ?? totalCustomers,
    activeSubscriptions: activeSubscriptions,
    unsubscribedShops: unsubscribedShops,
    expiringSoon: expiringSoon,
    expiredSubscriptions: expiredSubscriptions,
    reportsPending: counts.reportsPending ?? reportsPending,
    reportsUnderReview: counts.reportsUnderReview ?? reportsUnderReview,
    restrictedShops: restrictedShops,
    failedPaymentsThisMonth: failedPaymentsThisMonth,
    failedPaymentsPendingVerification: failedPaymentsPendingVerification,
    activities: activities,
    updatedAt: counts.fetchedAt,
  );

  int get pendingWorkOpen =>
      (reportsPending ?? 0) +
      (reportsUnderReview ?? 0) +
      restrictedShops +
      failedPaymentsThisMonth +
      expiringSoon;
}
