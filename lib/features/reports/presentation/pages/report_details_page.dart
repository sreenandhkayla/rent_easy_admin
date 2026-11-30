import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/data/admin_record.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/resources/images/app_images.dart';
import '../../../../core/resources/strings/app_strings.dart';
import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/app_messenger.dart';
import '../../../../core/widgets/admin_shell/admin_navigation.dart';
import '../../../../core/widgets/admin_shell/admin_section.dart';
import '../../../../core/widgets/admin_shell/admin_shell.dart';
import '../../../../core/widgets/app_breadcrumbs.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_notice_banner.dart';
import '../../../../core/widgets/app_reason_dialog.dart';
import '../../../../core/widgets/app_refresh_button.dart';
import '../../../../core/widgets/app_text_link.dart';
import '../../../auth/presentation/state/admin_session_cubit.dart';
import '../../data/models/blacklist_report.dart';
import '../../data/models/blacklist_report_details.dart';
import '../../data/models/report_review.dart';
import '../state/report_details_cubit.dart';
import '../state/report_details_state.dart';
import '../widgets/report_history_card.dart';
import '../widgets/report_review_card.dart';
import '../widgets/report_summary_card.dart';

class ReportDetailsPage extends StatelessWidget {
  const ReportDetailsPage({super.key, required this.reportId});

  final String? reportId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ReportDetailsCubit>(param1: reportId)..load(),
      child: BlocBuilder<ReportDetailsCubit, ReportDetailsState>(
        builder: (context, state) {
          final BlacklistReportDetails? details = state.details;
          final DateTime? updatedAt = state.updatedAt;
          final String title =
              details?.report.reportCode ?? ReportsStrings.reportNotFound;
          void backToList() {
            final NavigatorState navigator = Navigator.of(context);
            if (state.hasChanges && navigator.canPop()) {
              navigator.pop(true);
            } else {
              returnToSection(context, AdminSection.reportsAndComplaints);
            }
          }

          return PopScope<Object?>(
            canPop: !state.hasChanges,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) Navigator.of(context).pop(true);
            },
            child: AdminShell(
              section: AdminSection.reportsAndComplaints,
              isSectionRoot: false,
              title: title,
              subtitle: ReportsStrings.detailsSubtitle,
              breadcrumb: AppBreadcrumbs(
                items: [
                  AppBreadcrumb(ReportsStrings.title, onTap: backToList),
                  AppBreadcrumb(title),
                ],
              ),
              headerActions: [
                if (updatedAt != null)
                  AppRefreshButton(
                    updatedAt: updatedAt,
                    onPressed: context.read<ReportDetailsCubit>().load,
                  ),
              ],
              child: switch (state.status) {
                ReportDetailsStatus.loading => const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                ),
                ReportDetailsStatus.failure => AppCard(
                  child: AppEmptyState(
                    icon: Icons.error_outline_rounded,
                    title: ReportsStrings.loadErrorTitle,
                    message: state.errorMessage ?? AppStrings.recordsLoadFailed,
                    actionLabel: AppStrings.retry,
                    onAction: context.read<ReportDetailsCubit>().load,
                  ),
                ),
                ReportDetailsStatus.notFound => _NotFound(onBack: backToList),
                ReportDetailsStatus.loaded => _DetailsBody(
                  details: details!,
                  reviewers: state.reviewers,
                  isSaving: state.isSaving,
                ),
              },
            ),
          );
        },
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({
    required this.details,
    required this.reviewers,
    required this.isSaving,
  });

  static const double _twoColumnBreakpoint = 1000;

  final BlacklistReportDetails details;
  final List<ReportReviewer> reviewers;
  final bool isSaving;

  BlacklistReport get _report => details.report;

  ReportReviewer? _actor(BuildContext context) {
    final AdminRecord? account = context
        .read<AdminSessionCubit>()
        .state
        .account;
    if (account == null || account.id.isEmpty) {
      context.showAppMessage(ReportsStrings.signedOut);
      return null;
    }
    return ReportReviewer(id: account.id, name: account.name);
  }

  Future<void> _assign(BuildContext context, ReportReviewer? assignee) async {
    final ReportReviewer? actor = _actor(context);
    if (actor == null) return;
    final String? error = await context.read<ReportDetailsCubit>().assign(
      assignee,
      actor,
    );
    if (!context.mounted) return;
    context.showAppMessage(
      error ??
          (assignee == null
              ? ReportsStrings.assignmentRemoved
              : ReportsStrings.reportAssigned(assignee.name)),
    );
  }

  Future<void> _resolve(BuildContext context) async {
    final ReportReviewer? actor = _actor(context);
    if (actor == null) return;
    final ReportDetailsCubit cubit = context.read<ReportDetailsCubit>();
    final String? decision = await AppReasonDialog.show(
      context,
      title: ReportsStrings.resolveTitle(_report.reportCode),
      message: ReportsStrings.resolveMessage,
      notice: ReportsStrings.decisionNotice,
      reasonLabel: ReportsStrings.decisionLabel,
      reasonHint: ReportsStrings.decisionHint,
      reasonRequiredError: ReportsStrings.decisionRequired,
      confirmLabel: ReportsStrings.resolveReport,
      isDestructive: false,
    );
    if (decision == null || !context.mounted) return;
    final String? error = await cubit.resolve(decision, actor);
    if (!context.mounted) return;
    context.showAppMessage(
      error ?? ReportsStrings.reportResolved(_report.reportCode),
    );
  }

  Future<void> _dismiss(BuildContext context) async {
    final ReportReviewer? actor = _actor(context);
    if (actor == null) return;
    final ReportDetailsCubit cubit = context.read<ReportDetailsCubit>();
    final String? reason = await AppReasonDialog.show(
      context,
      title: ReportsStrings.dismissTitle(_report.reportCode),
      message: ReportsStrings.dismissMessage,
      notice: ReportsStrings.decisionNotice,
      reasonLabel: ReportsStrings.decisionLabel,
      reasonHint: ReportsStrings.decisionHint,
      reasonRequiredError: ReportsStrings.decisionRequired,
      confirmLabel: ReportsStrings.dismissReport,
    );
    if (reason == null || !context.mounted) return;
    final String? error = await cubit.dismiss(reason, actor);
    if (!context.mounted) return;
    context.showAppMessage(
      error ?? ReportsStrings.reportDismissed(_report.reportCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget main = ReportSummaryCard(report: _report);
    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportReviewCard(
          report: _report,
          reviewers: reviewers,
          isSaving: isSaving,
          onAssign: (assignee) => _assign(context, assignee),
          onResolve: () => _resolve(context),
          onDismiss: () => _dismiss(context),
        ),
        const SizedBox(height: 16),
        ReportHistoryCard(history: details.history),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppNoticeBanner(
          tone: AppNoticeTone.info,
          svgIcon: AppImages.shieldIcon,
          spans: [
            TextSpan(text: ReportsStrings.claimNoticeLead),
            TextSpan(
              text: ReportsStrings.claimNoticeEmphasis,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: ReportsStrings.claimNoticeTail),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < _twoColumnBreakpoint) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [main, const SizedBox(height: 16), side],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: main),
                const SizedBox(width: 16),
                Expanded(child: side),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            ReportsStrings.reportNotFoundMessage,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 12),
          AppTextLink(label: ReportsStrings.backToReports, onTap: onBack),
        ],
      ),
    );
  }
}
