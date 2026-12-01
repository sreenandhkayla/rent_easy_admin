import '../../../../core/resources/strings/analytics_strings.dart';
import '../../data/models/analytics_live_data.dart';
import '../../data/models/analytics_range.dart';
import '../../data/models/analytics_snapshot.dart';

export '../../data/models/analytics_range.dart'
    show AnalyticsPeriod, AnalyticsRange;

class AnalyticsChange {
  const AnalyticsChange({required this.fraction, required this.comparison});

  final double fraction;
  final String comparison;
}

class AnalyticsState {
  const AnalyticsState({
    this.isLoading = false,
    this.isLoadingTrends = false,
    this.isExporting = false,
    this.snapshot,
    this.overview,
    this.trends,
    this.range = AnalyticsRange.last6Months,
    this.compareWithPreviousYear = false,
    this.updatedAt,
    this.loadError,
  });

  final bool isLoading;
  final bool isLoadingTrends;
  final bool isExporting;
  final AnalyticsSnapshot? snapshot;
  final AnalyticsOverview? overview;
  final AnalyticsTrends? trends;
  final AnalyticsRange range;
  final bool compareWithPreviousYear;
  final DateTime? updatedAt;
  final String? loadError;

  AnalyticsPeriod get period => range.period;

  bool get canCompare => period == AnalyticsPeriod.monthly;

  bool get isComparing => canCompare && compareWithPreviousYear;

  List<AnalyticsPoint> pointsFor(AnalyticsMetric metric) {
    final AnalyticsSnapshot? data = snapshot;
    if (data == null) return const [];
    final List<AnalyticsPoint> all =
        (period == AnalyticsPeriod.monthly
            ? data.monthly
            : data.yearly)[metric] ??
        const [];
    return all.length <= range.count
        ? all
        : all.sublist(all.length - range.count);
  }

  AnalyticsChange? changeFor(AnalyticsMetric metric) {
    final List<AnalyticsPoint> points = pointsFor(metric);
    if (points.isEmpty) return null;
    final AnalyticsPoint latest = points.last;
    if (isComparing) {
      final int? previous = latest.previousYear;
      if (previous == null || previous == 0) return null;
      return AnalyticsChange(
        fraction: latest.value / previous - 1,
        comparison: AnalyticsStrings.sameMonthLastYear(latest.period),
      );
    }
    if (points.length < 2 || points[points.length - 2].value == 0) return null;
    return AnalyticsChange(
      fraction: latest.value / points[points.length - 2].value - 1,
      comparison: period == AnalyticsPeriod.monthly
          ? AnalyticsStrings.previousMonth
          : AnalyticsStrings.previousYear,
    );
  }

  AnalyticsState copyWith({
    bool? isLoading,
    bool? isLoadingTrends,
    bool? isExporting,
    AnalyticsSnapshot? snapshot,
    AnalyticsOverview? overview,
    AnalyticsTrends? Function()? trends,
    AnalyticsRange? range,
    bool? compareWithPreviousYear,
    DateTime? updatedAt,
    String? Function()? loadError,
  }) {
    return AnalyticsState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingTrends: isLoadingTrends ?? this.isLoadingTrends,
      isExporting: isExporting ?? this.isExporting,
      snapshot: snapshot ?? this.snapshot,
      overview: overview ?? this.overview,
      trends: trends == null ? this.trends : trends(),
      range: range ?? this.range,
      compareWithPreviousYear:
          compareWithPreviousYear ?? this.compareWithPreviousYear,
      updatedAt: updatedAt ?? this.updatedAt,
      loadError: loadError == null ? this.loadError : loadError(),
    );
  }
}
