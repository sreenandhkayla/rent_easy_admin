import 'package:flutter/material.dart';

import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_status_pill.dart';

class ReportLiftedPill extends StatelessWidget {
  const ReportLiftedPill({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppStatusPill(
      label: ReportsStrings.liftedByShop,
      color: AppColors.textSecondary,
      backgroundColor: AppColors.iconCircle,
      showDot: false,
    );
  }
}
