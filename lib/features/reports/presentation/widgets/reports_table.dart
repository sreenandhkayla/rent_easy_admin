import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/resources/strings/app_strings.dart';
import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_pagination.dart';
import '../../../../core/widgets/app_secondary_button.dart';
import '../../../../core/widgets/app_table_header.dart';
import '../../data/models/blacklist_report.dart';
import '../state/reports_state.dart';
import 'report_lifted_pill.dart';
import 'report_status_pill.dart';

class ReportsTable extends StatelessWidget {
  const ReportsTable({
    super.key,
    required this.state,
    required this.onPageChanged,
    required this.onRetry,
    required this.onReview,
  });

  static const double _minTableWidth = 1080;
  static const double _progressHeight = 2;

  final ReportsState state;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onRetry;
  final ValueChanged<BlacklistReport> onReview;

  Widget? _placeholder(List<BlacklistReport> rows) {
    final String? error = state.errorMessage;
    if (error != null) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        title: ReportsStrings.loadErrorTitle,
        message: error,
        actionLabel: AppStrings.retry,
        onAction: onRetry,
      );
    }
    if (rows.isEmpty && !state.isLoading) {
      return const AppEmptyState(
        icon: Icons.search,
        title: ReportsStrings.noMatchesTitle,
        message: ReportsStrings.noMatchesMessage,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final List<BlacklistReport> rows = state.visibleRows;
    final int start = rows.isEmpty ? 0 : state.firstRowNumber;
    final int end = start == 0 ? 0 : start + rows.length - 1;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: math.max(constraints.maxWidth, _minTableWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _HeaderRow(),
                    SizedBox(
                      height: _progressHeight,
                      child: state.isLoading
                          ? const LinearProgressIndicator(
                              minHeight: _progressHeight,
                            )
                          : null,
                    ),
                    if (_placeholder(rows) case final Widget placeholder)
                      placeholder
                    else
                      for (int i = 0; i < rows.length; i++)
                        _ReportRow(
                          report: rows[i],
                          showDivider: i < rows.length - 1,
                          onReview: () => onReview(rows[i]),
                        ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text(
                  ReportsStrings.showingRange(start, end, state.totalCount),
                  style: AppTextStyles.bodyCaption,
                ),
                AppPagination(
                  currentPage: state.page,
                  pageCount: state.pageCount,
                  onPageChanged: onPageChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Columns {
  static const int reportId = 9;
  static const int shop = 20;
  static const int customer = 17;
  static const int category = 13;
  static const int submitted = 10;
  static const int status = 13;
  static const int admin = 12;
  static const double action = 80;
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, int flex) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(label, style: AppTextStyles.tableHeader),
      ),
    );
    return AppTableHeader(
      showTopBorder: false,
      child: Row(
        children: [
          cell(ReportsStrings.reportId, _Columns.reportId),
          cell(ReportsStrings.reportingShop, _Columns.shop),
          cell(ReportsStrings.customer, _Columns.customer),
          cell(ReportsStrings.category, _Columns.category),
          cell(ReportsStrings.submitted, _Columns.submitted),
          cell(ReportsStrings.status, _Columns.status),
          cell(ReportsStrings.assignedAdmin, _Columns.admin),
          const SizedBox(width: _Columns.action),
        ],
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.report,
    required this.showDivider,
    required this.onReview,
  });

  final BlacklistReport report;
  final bool showDivider;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    Widget text(
      String value,
      int flex, {
      TextStyle style = AppTextStyles.tableCell,
    }) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(value, style: style),
      ),
    );
    final DateTime? submittedAt = report.submittedAt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppColors.divider))
            : null,
      ),
      child: Row(
        children: [
          text(
            report.reportCode,
            _Columns.reportId,
            style: AppTextStyles.titleSmall,
          ),
          text(
            report.shopName.isEmpty ? report.shopId : report.shopName,
            _Columns.shop,
          ),
          Expanded(
            flex: _Columns.customer,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.customerName.isEmpty
                        ? ReportsStrings.notAvailable
                        : report.customerName,
                    style: AppTextStyles.tableCell,
                  ),
                  Text(
                    AppFormatters.maskedPhone(report.customerPhone),
                    style: AppTextStyles.meta,
                  ),
                ],
              ),
            ),
          ),
          text(report.category.label, _Columns.category),
          text(
            submittedAt == null
                ? ReportsStrings.notAvailable
                : AppFormatters.date(submittedAt),
            _Columns.submitted,
          ),
          Expanded(
            flex: _Columns.status,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ReportStatusPill(status: report.status),
                  if (report.isLiftedByShop) const ReportLiftedPill(),
                ],
              ),
            ),
          ),
          text(
            report.assignedAdminName ?? ReportsStrings.unassigned,
            _Columns.admin,
          ),
          SizedBox(
            width: _Columns.action,
            child: Align(
              alignment: Alignment.centerRight,
              child: AppSecondaryButton(
                label: ReportsStrings.review,
                onPressed: onReview,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
