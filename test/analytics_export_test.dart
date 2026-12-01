import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:rent_easy_admin/core/data/export/export_document.dart';
import 'package:rent_easy_admin/core/data/export/export_file_encoder.dart';
import 'package:rent_easy_admin/core/data/export/file_download_data_source.dart';
import 'package:rent_easy_admin/core/errors/failure.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_export.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_live_data.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_range.dart';
import 'package:rent_easy_admin/features/analytics/data/models/analytics_snapshot.dart';
import 'package:rent_easy_admin/features/analytics/data/repositories/analytics_export_repository.dart';
import 'package:rent_easy_admin/features/analytics/data/repositories/analytics_repository.dart';

Future<ByteData> _loadFromDisk(String path) async =>
    ByteData.sublistView(await File(path).readAsBytes());

final ExportFileEncoder _encoder = ExportFileEncoder(loadAsset: _loadFromDisk);

const ExportDocument _document = ExportDocument(
  title: 'Shop analytics',
  details: [('Period', 'Last 6 months')],
  sections: [
    ExportSection(
      title: 'Plans',
      header: ['Plan', 'Shops'],
      rows: [
        ['Basic, monthly', 1200],
        ['=SUM(A1)', 3],
        ['Say "hi" <now> & later', 0],
      ],
    ),
  ],
);

String _sheet(Uint8List bytes) {
  final Archive archive = ZipDecoder().decodeBytes(bytes);
  final ArchiveFile sheet = archive.findFile('xl/worksheets/sheet1.xml')!;
  return utf8.decode(sheet.content as List<int>);
}

class _FakeDownloads implements FileDownloadDataSource {
  final List<ExportFile> saved = [];

  @override
  Either<Failure, Unit> save(ExportFile file) {
    saved.add(file);
    return right(unit);
  }
}

class _FakeAnalytics implements AnalyticsRepository {
  _FakeAnalytics({this.overview, this.trendsFailure});

  final AnalyticsOverview? overview;
  final Failure? trendsFailure;
  AnalyticsRange? requestedRange;
  bool? requestedPreviousYear;

  @override
  Future<Either<Failure, AnalyticsOverview>> fetchOverview({
    bool refresh = false,
    DateTime? now,
  }) async =>
      right(overview ?? AnalyticsOverview(fetchedAt: now!, totalShopOwners: 9));

  @override
  Future<Either<Failure, AnalyticsTrends>> fetchTrends(
    AnalyticsRange range, {
    required bool withPreviousYear,
    bool refresh = false,
    DateTime? now,
  }) async {
    requestedRange = range;
    requestedPreviousYear = withPreviousYear;
    final Failure? failure = trendsFailure;
    if (failure != null) return left(failure);
    return right(
      AnalyticsTrends(
        range: range,
        fetchedAt: now!,
        hasPreviousYear: withPreviousYear,
        shopRegistrations: [
          for (final DateTime start in range.periodStarts(now))
            AnalyticsPoint(
              period: start,
              value: start.month,
              previousYear: withPreviousYear ? 1 : null,
            ),
        ],
        ownerRegistrations: [
          for (final DateTime start in range.periodStarts(now))
            AnalyticsPoint(period: start, value: 2),
        ],
        expiries: 4,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final DateTime now = DateTime(2026, 3, 15, 10, 5);

  group('ExportFileEncoder', () {
    test('csv quotes cells, guards formulas and starts with a BOM', () async {
      final Uint8List bytes = await _encoder.encode(
        _document,
        ExportFileFormat.csv,
      );
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final String text = utf8.decode(bytes.sublist(3));
      expect(text.startsWith('Shop analytics\r\n'), isTrue);
      expect(text, contains('Period,Last 6 months'));
      expect(text, contains('"Basic, monthly",1200'));
      expect(text, contains("'=SUM(A1),3"));
      expect(text, contains('"Say ""hi"" <now> & later",0'));
    });

    test('xlsx is a workbook with typed, escaped cells', () async {
      final Uint8List bytes = await _encoder.encode(
        _document,
        ExportFileFormat.xlsx,
      );
      final Archive archive = ZipDecoder().decodeBytes(bytes);
      expect(
        [for (final file in archive.files) file.name],
        containsAll([
          '[Content_Types].xml',
          '_rels/.rels',
          'xl/workbook.xml',
          'xl/_rels/workbook.xml.rels',
          'xl/styles.xml',
          'xl/worksheets/sheet1.xml',
        ]),
      );
      final String sheet = _sheet(bytes);
      expect(sheet, contains('<c r="B6"><v>1200</v></c>'));
      expect(sheet, contains('Say &quot;hi&quot; &lt;now&gt; &amp; later'));
      expect(sheet, contains('<c r="A1" s="1" t="inlineStr">'));
      expect(sheet, isNot(contains('<row r="3">')));
    });

    test('pdf is a PDF document', () async {
      final Uint8List bytes = await _encoder.encode(
        _document,
        ExportFileFormat.pdf,
      );
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('AnalyticsExportRepository', () {
    test(
      'a shop export uses the selected range and downloads the file',
      () async {
        final _FakeAnalytics analytics = _FakeAnalytics(
          overview: AnalyticsOverview(
            fetchedAt: now,
            totalShops: 40,
            restrictedShops: 3,
            totalItems: 200,
            totalRentals: 300,
            totalCustomers: 400,
          ),
        );
        final _FakeDownloads downloads = _FakeDownloads();
        final result =
            await AnalyticsExportRepository(
              analytics,
              _encoder,
              downloads,
            ).export(
              const AnalyticsExportRequest(
                report: AnalyticsExportReport.shopAnalytics,
                format: AnalyticsExportFormat.csv,
              ),
              range: AnalyticsRange.last6Months,
              withPreviousYear: true,
              now: now,
            );
        expect(result.isRight(), isTrue);
        expect(analytics.requestedRange, AnalyticsRange.last6Months);
        expect(analytics.requestedPreviousYear, isTrue);
        final ExportFile file = downloads.saved.single;
        expect(
          file.name,
          'renteasy-shop-analytics-last-6-months-2026-03-15.csv',
        );
        final String text = utf8.decode(file.bytes);
        expect(text, contains('Period,Last 6 months (Oct 2025 – Mar 2026)'));
        expect(text, contains('Total shops (incl. branches),40'));
        expect(text, contains('Period,New shops,Same period last year'));
        expect(text, contains('Mar 2026,3,1'));
        expect(text, contains('Total,39,6'));
      },
    );

    test('a subscription export lists plans with their share', () async {
      final _FakeDownloads downloads = _FakeDownloads();
      await AnalyticsExportRepository(
        _FakeAnalytics(
          overview: AnalyticsOverview(
            fetchedAt: now,
            expiringSoon: 2,
            planShares: const [
              AnalyticsShare(label: 'Basic', value: 3),
              AnalyticsShare(label: 'Pro', value: 1),
            ],
          ),
        ),
        _encoder,
        downloads,
      ).export(
        const AnalyticsExportRequest(
          report: AnalyticsExportReport.subscriptionAnalytics,
          format: AnalyticsExportFormat.xlsx,
        ),
        range: AnalyticsRange.last3Years,
        withPreviousYear: false,
        now: now,
      );
      final ExportFile file = downloads.saved.single;
      expect(file.name, endsWith('-last-3-years-2026-03-15.xlsx'));
      final String sheet = _sheet(Uint8List.fromList(file.bytes));
      expect(sheet, contains('Basic'));
      expect(sheet, contains('75.0%'));
      expect(sheet, contains('Expired · Last 3 years'));
    });

    test('missing figures fail the export and nothing is downloaded', () async {
      final _FakeDownloads downloads = _FakeDownloads();
      final result =
          await AnalyticsExportRepository(
            _FakeAnalytics(),
            _encoder,
            downloads,
          ).export(
            const AnalyticsExportRequest(
              report: AnalyticsExportReport.shopAnalytics,
              format: AnalyticsExportFormat.pdf,
            ),
            range: AnalyticsRange.last6Months,
            withPreviousYear: false,
            now: now,
          );
      expect(result.isLeft(), isTrue);
      expect(downloads.saved, isEmpty);
    });

    test('a failed range load fails the export', () async {
      const Failure failure = DataFailure('offline');
      final _FakeDownloads downloads = _FakeDownloads();
      final result =
          await AnalyticsExportRepository(
            _FakeAnalytics(trendsFailure: failure),
            _encoder,
            downloads,
          ).export(
            const AnalyticsExportRequest(
              report: AnalyticsExportReport.ownerAnalytics,
              format: AnalyticsExportFormat.csv,
            ),
            range: AnalyticsRange.last6Months,
            withPreviousYear: false,
            now: now,
          );
      expect(result.getLeft().toNullable(), failure);
      expect(downloads.saved, isEmpty);
    });
  });
}
