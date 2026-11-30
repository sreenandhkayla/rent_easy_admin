import '../../../../core/resources/strings/reports_strings.dart';

enum ReportCategory {
  itemNotReturned(ReportsStrings.categoryItemNotReturned),
  damagedItem(ReportsStrings.categoryDamagedItem),
  paymentDefault(ReportsStrings.categoryPaymentDefault),
  identityMismatch(ReportsStrings.categoryIdentityMismatch),
  abusiveBehaviour(ReportsStrings.categoryAbusiveBehaviour),
  other(ReportsStrings.categoryOther);

  const ReportCategory(this.label);

  final String label;

  static ReportCategory fromName(Object? name) => values.firstWhere(
    (category) => category.name == name,
    orElse: () => ReportCategory.other,
  );
}
