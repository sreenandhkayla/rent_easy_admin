import 'package:flutter/material.dart';

import '../../../../core/resources/images/app_images.dart';
import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_field.dart';
import '../../../../core/widgets/app_notice_banner.dart';
import '../../../../core/widgets/app_responsive_grid.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../data/models/blacklist_report.dart';
import 'report_labels.dart';
import 'report_lifted_pill.dart';
import 'report_status_pill.dart';

class ReportSummaryCard extends StatelessWidget {
  const ReportSummaryCard({super.key, required this.report});

  final BlacklistReport report;

  @override
  Widget build(BuildContext context) {
    final String? details = report.details;
    final String? rentalNumber = report.rentalNumber;
    final ShopActor? blacklistedBy = report.blacklistedBy;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.category.label,
                      style: AppTextStyles.profileName,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ReportsStrings.reportLine(
                        report.reportCode,
                        ReportLabels.date(report.submittedAt),
                      ),
                      style: AppTextStyles.bodyCaption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: ReportStatusPill(status: report.status),
              ),
            ],
          ),
          const Divider(height: 36, color: AppColors.divider),
          AppResponsiveGrid(
            minItemWidth: 180,
            maxColumns: 2,
            spacing: 18,
            children: [
              AppDetailField(
                label: ReportsStrings.reportingShop,
                value: report.shopName.isEmpty
                    ? report.shopId
                    : report.shopName,
              ),
              _CustomerField(report: report),
              AppDetailField(
                label: ReportsStrings.rental,
                value: rentalNumber ?? ReportsStrings.notAvailable,
              ),
              AppDetailField(
                label: ReportsStrings.blacklistedBy,
                value: blacklistedBy == null
                    ? ReportsStrings.notAvailable
                    : ReportLabels.shopActor(blacklistedBy),
              ),
              _BlacklistStatusField(report: report),
              AppDetailField(
                label: ReportsStrings.assignedAdmin,
                value: report.assignedAdminName ?? ReportsStrings.unassigned,
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            ReportsStrings.reportDetails,
            style: AppTextStyles.titleSmall,
          ),
          const SizedBox(height: 8),
          Text(
            details ?? ReportsStrings.noDetails,
            style: details == null
                ? AppTextStyles.bodySmall
                : AppTextStyles.tableCell,
          ),
          if (report.blacklistCount > 1) ...[
            const SizedBox(height: 8),
            Text(
              ReportsStrings.repeatIncident(report.blacklistCount),
              style: AppTextStyles.meta,
            ),
          ],
          if (report.isLiftedByShop) ...[
            const SizedBox(height: 20),
            AppNoticeBanner(
              tone: AppNoticeTone.info,
              icon: Icons.lock_open_rounded,
              title: ReportsStrings.liftedTitle,
              message: ReportLabels.liftedMessage(report),
            ),
          ],
          if (report.status.isClosed && report.decisionNote != null) ...[
            const SizedBox(height: 20),
            AppNoticeBanner(
              tone: AppNoticeTone.success,
              svgIcon: AppImages.rightMarkIcon,
              title: ReportsStrings.recordedDecision,
              message: ReportLabels.decisionMessage(report),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerField extends StatelessWidget {
  const _CustomerField({required this.report});

  final BlacklistReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(ReportsStrings.customer, style: AppTextStyles.bodyCaption),
        const SizedBox(height: 6),
        Text(
          report.customerName.isEmpty
              ? ReportsStrings.notAvailable
              : report.customerName,
          style: AppTextStyles.detailValue,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              AppFormatters.maskedPhone(report.customerPhone),
              style: AppTextStyles.bodySmall,
            ),
            const AppStatusPill(
              label: ReportsStrings.masked,
              color: AppColors.textSecondary,
              backgroundColor: AppColors.iconCircle,
              showDot: false,
            ),
          ],
        ),
      ],
    );
  }
}

class _BlacklistStatusField extends StatelessWidget {
  const _BlacklistStatusField({required this.report});

  final BlacklistReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          ReportsStrings.blacklistStatus,
          style: AppTextStyles.bodyCaption,
        ),
        const SizedBox(height: 6),
        if (report.isLiftedByShop)
          const ReportLiftedPill()
        else
          const AppStatusPill(
            label: ReportsStrings.blacklistActive,
            color: AppColors.pillRedText,
            backgroundColor: AppColors.pillRedBackground,
          ),
      ],
    );
  }
}
