import '../../../../core/data/export/export_document.dart';
import '../../../../core/resources/strings/analytics_strings.dart';

enum AnalyticsExportReport {
  shopAnalytics(AnalyticsStrings.reportShopAnalytics),
  ownerAnalytics(AnalyticsStrings.reportOwnerAnalytics),
  subscriptionAnalytics(AnalyticsStrings.reportSubscriptionAnalytics);

  const AnalyticsExportReport(this.label);

  final String label;
}

enum AnalyticsExportFormat {
  csv(AnalyticsStrings.formatCsv, ExportFileFormat.csv),
  xlsx(AnalyticsStrings.formatXlsx, ExportFileFormat.xlsx),
  pdf(AnalyticsStrings.formatPdf, ExportFileFormat.pdf);

  const AnalyticsExportFormat(this.label, this.file);

  final String label;
  final ExportFileFormat file;
}

class AnalyticsExportRequest {
  const AnalyticsExportRequest({required this.report, required this.format});

  final AnalyticsExportReport report;
  final AnalyticsExportFormat format;
}
