import 'package:flutter/material.dart';

import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dropdown.dart';
import '../../../../core/widgets/app_labeled_field.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/app_secondary_button.dart';
import '../../data/models/blacklist_report.dart';
import '../../data/models/report_review.dart';
import '../../data/models/report_status.dart';

class ReportReviewCard extends StatelessWidget {
  const ReportReviewCard({
    super.key,
    required this.report,
    required this.reviewers,
    required this.isSaving,
    required this.onAssign,
    required this.onResolve,
    required this.onDismiss,
  });

  final BlacklistReport report;
  final List<ReportReviewer> reviewers;
  final bool isSaving;
  final ValueChanged<ReportReviewer?> onAssign;
  final VoidCallback onResolve;
  final VoidCallback onDismiss;

  ReportReviewer? get _assignee {
    final String? id = report.assignedAdminId;
    if (id == null) return null;
    for (final ReportReviewer reviewer in reviewers) {
      if (reviewer.id == id) return reviewer;
    }
    return ReportReviewer(id: id, name: report.assignedAdminName ?? id);
  }

  List<ReportReviewer?> get _options {
    final ReportReviewer? assignee = _assignee;
    return [
      null,
      ...reviewers,
      if (assignee != null && !reviewers.contains(assignee)) assignee,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            ReportsStrings.reviewTitle,
            style: AppTextStyles.cardTitle,
          ),
          const SizedBox(height: 14),
          if (report.status.isClosed)
            Text(
              report.status == ReportStatus.dismissed
                  ? ReportsStrings.closedDismissedNote
                  : ReportsStrings.closedResolvedNote,
              style: AppTextStyles.bodySmall,
            )
          else ...[
            AppLabeledField(
              label: ReportsStrings.assignTo,
              child: IgnorePointer(
                ignoring: isSaving,
                child: AppDropdown<ReportReviewer?>(
                  value: _assignee,
                  items: _options,
                  labelOf: (reviewer) =>
                      reviewer?.name ?? ReportsStrings.unassigned,
                  onChanged: onAssign,
                  isExpanded: true,
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppPrimaryButton(
              label: ReportsStrings.resolveWithDecision,
              icon: Icons.check,
              isCompact: true,
              isLoading: isSaving,
              labelStyle: AppTextStyles.actionLabel,
              onPressed: isSaving ? null : onResolve,
            ),
            const SizedBox(height: 10),
            AppSecondaryButton(
              label: ReportsStrings.dismissReport,
              isDestructive: true,
              isExpanded: true,
              labelStyle: AppTextStyles.actionLabel,
              onPressed: isSaving ? null : onDismiss,
            ),
          ],
        ],
      ),
    );
  }
}
