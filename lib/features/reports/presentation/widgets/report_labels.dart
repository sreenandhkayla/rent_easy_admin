import '../../../../core/resources/strings/reports_strings.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../data/models/blacklist_report.dart';

abstract final class ReportLabels {
  static String date(DateTime? value) =>
      value == null ? ReportsStrings.notAvailable : AppFormatters.date(value);

  static String timestamp(DateTime? value) => value == null
      ? ReportsStrings.notAvailable
      : AppFormatters.timestamp(value);

  static String shopRole(ShopActorRole role) => switch (role) {
    ShopActorRole.owner => ReportsStrings.roleOwner,
    ShopActorRole.employee => ReportsStrings.roleStaff,
  };

  static String shopActor(ShopActor actor) => ReportsStrings.actorWithRole(
    actor.name.isEmpty ? ReportsStrings.notAvailable : actor.name,
    shopRole(actor.role),
  );

  static String? liftedMessage(BlacklistReport report) {
    final String? reason = report.removalReason;
    final ShopActor? removedBy = report.removedBy;
    final String message = [
      if (report.removedAt != null)
        ReportsStrings.liftedOn(date(report.removedAt)),
      if (removedBy != null) shopActor(removedBy),
      if (reason != null) ReportsStrings.liftReason(reason),
    ].join('\n');
    return message.isEmpty ? null : message;
  }

  static String decisionMessage(BlacklistReport report) {
    final String? name = report.decidedByName;
    return [
      ?report.decisionNote,
      if (name != null) ReportsStrings.decidedBy(name, date(report.decidedAt)),
    ].join('\n');
  }
}
