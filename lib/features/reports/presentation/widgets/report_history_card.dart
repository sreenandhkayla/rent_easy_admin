import 'package:flutter/material.dart';

import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_activity_timeline.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/models/blacklist_report.dart';
import '../../data/models/report_history_entry.dart';
import 'report_labels.dart';

class ReportHistoryCard extends StatelessWidget {
  const ReportHistoryCard({super.key, required this.history});

  final List<ReportHistoryEntry> history;

  String _actor(ReportHistoryEntry entry) {
    final String name = entry.actorName.isEmpty
        ? ReportsStrings.notAvailable
        : entry.actorName;
    if (entry.isByAdmin) return name;
    return ReportsStrings.actorWithRole(
      name,
      ReportLabels.shopRole(ShopActorRole.fromName(entry.actorRole)),
    );
  }

  AppTimelineEntry _entry(ReportHistoryEntry entry) {
    final String? note = entry.note;
    final String title = switch (entry.type) {
      ReportHistoryType.submitted => ReportsStrings.eventSubmitted,
      ReportHistoryType.liftedByShop => ReportsStrings.eventLiftedByShop,
      ReportHistoryType.reviewStarted => ReportsStrings.eventReviewStarted,
      ReportHistoryType.assigned => ReportsStrings.eventAssigned(
        note ?? ReportsStrings.notAvailable,
      ),
      ReportHistoryType.unassigned => ReportsStrings.eventUnassigned,
      ReportHistoryType.resolved => ReportsStrings.eventResolved,
      ReportHistoryType.dismissed => ReportsStrings.eventDismissed,
    };
    final bool showsNote =
        note != null &&
        entry.type != ReportHistoryType.assigned &&
        entry.type != ReportHistoryType.reviewStarted;
    final String actor = _actor(entry);
    return AppTimelineEntry(
      title: entry.type == ReportHistoryType.reviewStarted && note != null
          ? ReportsStrings.actorNote(title, note)
          : title,
      subtitle: showsNote ? ReportsStrings.actorNote(actor, note) : actor,
      detail: ReportLabels.timestamp(entry.at),
      dotColor: AppColors.ink,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            ReportsStrings.reviewHistory,
            style: AppTextStyles.cardTitle,
          ),
          const SizedBox(height: 16),
          if (history.isEmpty)
            const Text(ReportsStrings.noHistory, style: AppTextStyles.bodySmall)
          else
            AppActivityTimeline(
              entries: [for (final entry in history) _entry(entry)],
            ),
        ],
      ),
    );
  }
}
