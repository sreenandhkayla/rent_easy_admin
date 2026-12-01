import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';

import '../../../../core/data/export/export_document.dart';
import '../../../../core/data/export/export_file_encoder.dart';
import '../../../../core/data/export/file_download_data_source.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/resources/strings/analytics_strings.dart';
import '../../../../core/utils/app_formatters.dart';
import '../models/analytics_export.dart';
import '../models/analytics_live_data.dart';
import '../models/analytics_range.dart';
import '../models/analytics_snapshot.dart';
import 'analytics_repository.dart';

class AnalyticsExportRepository {
  const AnalyticsExportRepository(
    this._analytics,
    this._encoder,
    this._downloads,
  );

  final AnalyticsRepository _analytics;
  final ExportFileEncoder _encoder;
  final FileDownloadDataSource _downloads;

  Future<Either<Failure, ExportFile>> export(
    AnalyticsExportRequest request, {
    required AnalyticsRange range,
    required bool withPreviousYear,
    DateTime? now,
  }) async {
    final DateTime today = now ?? DateTime.now();
    final (overview, trends) = await (
      _analytics.fetchOverview(now: today),
      _analytics.fetchTrends(
        range,
        withPreviousYear: withPreviousYear,
        now: today,
      ),
    ).wait;
    final Either<Failure, ExportDocument> document = overview.flatMap(
      (overview) => trends.flatMap(
        (trends) => _document(request.report, overview, trends, today),
      ),
    );
    switch (document) {
      case Left(:final value):
        return left(value);
      case Right(:final value):
        final Uint8List bytes;
        try {
          bytes = await _encoder.encode(value, request.format.file);
        } catch (_) {
          return left(const DataFailure(AnalyticsStrings.exportFailed));
        }
        final ExportFile file = ExportFile(
          name: fileName(request, range, today),
          bytes: bytes,
          format: request.format.file,
        );
        return _downloads.save(file).map((_) => file);
    }
  }

  static String fileName(
    AnalyticsExportRequest request,
    AnalyticsRange range,
    DateTime today,
  ) {
    String slug(String text) => text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final String date =
        '${today.year}-${twoDigits(today.month)}-${twoDigits(today.day)}';
    return '${AnalyticsStrings.exportFilePrefix}-${slug(request.report.label)}'
        '-${slug(range.label)}-$date.${request.format.file.extension}';
  }

  Either<Failure, ExportDocument> _document(
    AnalyticsExportReport report,
    AnalyticsOverview overview,
    AnalyticsTrends trends,
    DateTime today,
  ) {
    final List<ExportSection>? sections = switch (report) {
      AnalyticsExportReport.shopAnalytics => _shopSections(overview, trends),
      AnalyticsExportReport.ownerAnalytics => _ownerSections(overview, trends),
      AnalyticsExportReport.subscriptionAnalytics => _subscriptionSections(
        overview,
        trends,
      ),
    };
    if (sections == null) {
      return left(
        overview.failure ??
            trends.failure ??
            const DataFailure(AnalyticsStrings.exportIncomplete),
      );
    }
    return right(
      ExportDocument(
        title: report.label,
        details: [
          (AnalyticsStrings.exportDetailReport, report.label),
          (
            AnalyticsStrings.exportDetailPeriod,
            _rangeLabel(trends.range, today),
          ),
          (
            AnalyticsStrings.exportDetailGenerated,
            AppFormatters.dateTime(today),
          ),
          (AnalyticsStrings.exportDetailScope, AnalyticsStrings.exportScope),
        ],
        sections: sections,
      ),
    );
  }

  List<ExportSection>? _shopSections(
    AnalyticsOverview overview,
    AnalyticsTrends trends,
  ) {
    final List<AnalyticsPoint>? registrations = trends.shopRegistrations;
    if (overview
        case AnalyticsOverview(
          totalShops: final int shops,
          restrictedShops: final int restricted,
          totalItems: final int items,
          totalRentals: final int rentals,
          totalCustomers: final int customers,
        )
        when registrations != null) {
      return [
        ExportSection(
          title: AnalyticsStrings.exportPlatformTotals,
          header: const [
            AnalyticsStrings.exportFigure,
            AnalyticsStrings.exportValue,
          ],
          rows: [
            [AnalyticsStrings.exportTotalShops, shops],
            [AnalyticsStrings.shopRestricted, restricted],
            [AnalyticsStrings.totalItems, items],
            [AnalyticsStrings.totalRentals, rentals],
            [AnalyticsStrings.totalCustomers, customers],
          ],
        ),
        _registrations(
          AnalyticsStrings.shopRegistrations,
          AnalyticsStrings.exportNewShops,
          registrations,
          trends,
        ),
      ];
    }
    return null;
  }

  List<ExportSection>? _ownerSections(
    AnalyticsOverview overview,
    AnalyticsTrends trends,
  ) {
    final int? owners = overview.totalShopOwners;
    final List<AnalyticsPoint>? registrations = trends.ownerRegistrations;
    if (owners == null || registrations == null) return null;
    return [
      ExportSection(
        title: AnalyticsStrings.exportOwnerTotals,
        header: const [
          AnalyticsStrings.exportFigure,
          AnalyticsStrings.exportValue,
        ],
        rows: [
          [AnalyticsStrings.exportTotalOwners, owners],
        ],
      ),
      _registrations(
        AnalyticsStrings.ownerRegistrations,
        AnalyticsStrings.exportNewOwners,
        registrations,
        trends,
      ),
    ];
  }

  List<ExportSection>? _subscriptionSections(
    AnalyticsOverview overview,
    AnalyticsTrends trends,
  ) {
    final List<AnalyticsShare>? shares = overview.planShares;
    final int? expiringSoon = overview.expiringSoon;
    final int? expiries = trends.expiries;
    if (shares == null || expiringSoon == null || expiries == null) {
      return null;
    }
    final int total = shares.fold(0, (sum, share) => sum + share.value);
    String share(int value) =>
        AppFormatters.percent(total == 0 ? 0 : value / total);
    return [
      ExportSection(
        title: AnalyticsStrings.exportPlanDistribution,
        header: const [
          AnalyticsStrings.exportPlan,
          AnalyticsStrings.exportActiveSubscriptions,
          AnalyticsStrings.exportShare,
        ],
        rows: shares.isEmpty
            ? const [
                [AnalyticsStrings.noPlans],
              ]
            : [
                for (final AnalyticsShare plan in shares)
                  [plan.label, plan.value, share(plan.value)],
                [AnalyticsStrings.exportTotal, total, share(total)],
              ],
      ),
      ExportSection(
        title: AnalyticsStrings.exportSubscriptionStatus,
        header: const [
          AnalyticsStrings.exportFigure,
          AnalyticsStrings.exportValue,
        ],
        rows: [
          [AnalyticsStrings.exportExpiringSoon, expiringSoon],
          [AnalyticsStrings.exportExpiries(trends.range.label), expiries],
        ],
      ),
    ];
  }

  ExportSection _registrations(
    String title,
    String valueHeader,
    List<AnalyticsPoint> points,
    AnalyticsTrends trends,
  ) {
    final bool withPreviousYear = trends.hasPreviousYear;
    int sum(int? Function(AnalyticsPoint point) pick) =>
        points.fold(0, (total, point) => total + (pick(point) ?? 0));
    return ExportSection(
      title: title,
      header: [
        AnalyticsStrings.exportPeriod,
        valueHeader,
        if (withPreviousYear) AnalyticsStrings.exportSamePeriodLastYear,
      ],
      rows: [
        for (final AnalyticsPoint point in points)
          [
            _periodLabel(trends.range, point.period),
            point.value,
            if (withPreviousYear) point.previousYear ?? 0,
          ],
        [
          AnalyticsStrings.exportTotal,
          sum((point) => point.value),
          if (withPreviousYear) sum((point) => point.previousYear),
        ],
      ],
    );
  }

  String _periodLabel(AnalyticsRange range, DateTime period) =>
      range.period == AnalyticsPeriod.monthly
      ? '${AppFormatters.monthShort(period)} ${period.year}'
      : '${period.year}';

  String _rangeLabel(AnalyticsRange range, DateTime today) {
    final List<DateTime> starts = range.periodStarts(today);
    return AnalyticsStrings.exportRange(
      range.label,
      _periodLabel(range, starts.first),
      _periodLabel(range, starts.last),
    );
  }
}
