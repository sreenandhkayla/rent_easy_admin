import 'blacklist_report.dart';

enum ReportHistoryType {
  submitted,
  liftedByShop,
  reviewStarted,
  assigned,
  unassigned,
  resolved,
  dismissed;

  static ReportHistoryType? fromName(Object? name) {
    for (final ReportHistoryType type in values) {
      if (type.name == name) return type;
    }
    return null;
  }
}

class ReportHistoryEntry {
  const ReportHistoryEntry({
    required this.entryId,
    required this.type,
    required this.actorName,
    required this.actorRole,
    this.actorId,
    this.note,
    this.at,
  });

  static ReportHistoryEntry? fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final ReportHistoryType? type = ReportHistoryType.fromName(data[typeField]);
    if (type == null) return null;
    return ReportHistoryEntry(
      entryId: id,
      type: type,
      actorId: BlacklistReport.textOf(data[actorIdField]),
      actorName: BlacklistReport.textOf(data[actorNameField]) ?? '',
      actorRole: BlacklistReport.textOf(data[actorRoleField]) ?? '',
      note: BlacklistReport.textOf(data[noteField]),
      at: BlacklistReport.dateOf(data[atField]),
    );
  }

  static const String collection = 'history';
  static const String typeField = 'type';
  static const String actorIdField = 'actorId';
  static const String actorNameField = 'actorName';
  static const String actorRoleField = 'actorRole';
  static const String noteField = 'note';
  static const String atField = 'at';
  static const String adminRole = 'admin';

  final String entryId;
  final ReportHistoryType type;
  final String? actorId;
  final String actorName;
  final String actorRole;
  final String? note;
  final DateTime? at;

  bool get isByAdmin => actorRole == adminRole;

  static int newestFirst(ReportHistoryEntry a, ReportHistoryEntry b) {
    final DateTime? first = a.at;
    final DateTime? second = b.at;
    if (first == null && second == null) return 0;
    if (first == null) return -1;
    if (second == null) return 1;
    return second.compareTo(first);
  }
}
