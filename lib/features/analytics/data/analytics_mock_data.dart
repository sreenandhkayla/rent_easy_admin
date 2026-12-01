import 'models/analytics_snapshot.dart';

class AnalyticsMockData {
  AnalyticsMockData._();

  static AnalyticsSnapshot snapshot(DateTime now) {
    final DateTime month = DateTime(now.year, now.month);
    return AnalyticsSnapshot(
      currentMonth: month,
      monthly: {
        AnalyticsMetric.activeSubscriptions: _months(
          month,
          const [832, 841, 852, 866, 880, 893, 905, 915, 928, 940, 966, 987],
          const [690, 701, 712, 724, 738, 750, 761, 772, 784, 795, 812, 826],
        ),
        AnalyticsMetric.verifiedRevenue: _months(
          month,
          const [
            612000,
            624000,
            638000,
            651000,
            667000,
            681000,
            695000,
            710000,
            722000,
            731000,
            730000,
            749000,
          ],
          const [
            512000,
            521000,
            533000,
            544000,
            556000,
            569000,
            580000,
            592000,
            603000,
            611000,
            614000,
            628000,
          ],
        ),
      },
      yearly: {
        AnalyticsMetric.activeSubscriptions: _years(month, const [
          410,
          560,
          720,
          870,
          987,
        ]),
        AnalyticsMetric.verifiedRevenue: _years(month, const [
          5240000,
          6380000,
          7410000,
          8260000,
          8090000,
        ]),
      },
      shopStatus: const ShopStatusBreakdown(active: 1206, inactive: 326),
      subscriptionFigures: const SubscriptionFigures(
        renewals: 384,
        paymentSuccessRate: 0.962,
        failedPayments: 18,
        multiShopOwners: 196,
      ),
    );
  }

  static List<AnalyticsPoint> _months(
    DateTime month,
    List<int> values,
    List<int> lastYear,
  ) => [
    for (int i = 0; i < values.length; i++)
      AnalyticsPoint(
        period: DateTime(month.year, month.month - values.length + 1 + i),
        value: values[i],
        previousYear: lastYear[i],
      ),
  ];

  static List<AnalyticsPoint> _years(DateTime month, List<int> values) => [
    for (int i = 0; i < values.length; i++)
      AnalyticsPoint(
        period: DateTime(month.year - values.length + 1 + i),
        value: values[i],
      ),
  ];
}
