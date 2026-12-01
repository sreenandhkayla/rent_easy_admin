import '../../../../core/resources/strings/analytics_strings.dart';

enum AnalyticsPeriod {
  monthly(AnalyticsStrings.monthly),
  yearly(AnalyticsStrings.yearly);

  const AnalyticsPeriod(this.label);

  final String label;
}

enum AnalyticsRange {
  last6Months(AnalyticsStrings.last6Months, AnalyticsPeriod.monthly, 6),
  last12Months(AnalyticsStrings.last12Months, AnalyticsPeriod.monthly, 12),
  last3Years(AnalyticsStrings.last3Years, AnalyticsPeriod.yearly, 3),
  last5Years(AnalyticsStrings.last5Years, AnalyticsPeriod.yearly, 5);

  const AnalyticsRange(this.label, this.period, this.count);

  final String label;
  final AnalyticsPeriod period;
  final int count;

  static List<AnalyticsRange> forPeriod(AnalyticsPeriod period) =>
      values.where((range) => range.period == period).toList();

  List<DateTime> periodStarts(DateTime now) => [
    for (int i = count - 1; i >= 0; i--)
      period == AnalyticsPeriod.monthly
          ? DateTime(now.year, now.month - i)
          : DateTime(now.year - i),
  ];

  DateTime periodEnd(DateTime start) => period == AnalyticsPeriod.monthly
      ? DateTime(start.year, start.month + 1)
      : DateTime(start.year + 1);
}
