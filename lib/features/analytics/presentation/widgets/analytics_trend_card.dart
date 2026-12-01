import 'package:flutter/material.dart';

import '../../../../core/resources/strings/analytics_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bar_chart.dart';
import '../../../../core/widgets/app_card.dart';

class AnalyticsTrendCard extends StatelessWidget {
  const AnalyticsTrendCard({
    super.key,
    required this.title,
    required this.note,
    required this.value,
    required this.entries,
    this.change,
    this.isPositive = true,
    this.isLoading = false,
  });

  final String title;
  final String note;
  final String value;
  final String? change;
  final bool isPositive;
  final bool isLoading;
  final List<AppBarChartEntry> entries;

  static const double _emptyChartHeight = 140;

  @override
  Widget build(BuildContext context) {
    final String? changeText = change;
    return AppCard(
      padding: const EdgeInsets.all(18),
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
                    Text(title, style: AppTextStyles.cardTitle),
                    const SizedBox(height: 2),
                    Text(note, style: AppTextStyles.meta),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(value, style: AppTextStyles.statValueMedium),
                  if (changeText != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      changeText,
                      style: isPositive
                          ? AppTextStyles.metaPositive
                          : AppTextStyles.metaNegative,
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (entries.isEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _emptyChartHeight),
              child: Center(
                child: isLoading
                    ? const CircularProgressIndicator()
                    : const Text(
                        AnalyticsStrings.figuresUnavailable,
                        style: AppTextStyles.meta,
                        textAlign: TextAlign.center,
                      ),
              ),
            )
          else
            AppBarChart(entries: entries),
        ],
      ),
    );
  }
}
