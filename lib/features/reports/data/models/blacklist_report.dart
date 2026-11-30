import 'package:cloud_firestore/cloud_firestore.dart';

import 'report_category.dart';
import 'report_status.dart';

enum BlacklistStatus {
  active,
  removed;

  static BlacklistStatus fromName(Object? name) =>
      name == removed.name ? removed : active;
}

enum ShopActorRole {
  owner,
  employee;

  static ShopActorRole fromName(Object? name) =>
      name == employee.name ? employee : owner;
}

class ShopActor {
  const ShopActor({
    required this.userId,
    required this.name,
    required this.role,
  });

  static ShopActor? fromField(Object? value) {
    if (value is! Map) return null;
    return ShopActor(
      userId: BlacklistReport.textOf(value[userIdField]) ?? '',
      name: BlacklistReport.textOf(value[nameField]) ?? '',
      role: ShopActorRole.fromName(value[roleField]),
    );
  }

  static const String userIdField = 'userId';
  static const String nameField = 'name';
  static const String roleField = 'role';

  final String userId;
  final String name;
  final ShopActorRole role;
}

class BlacklistReport {
  const BlacklistReport({
    required this.reportId,
    required this.reportNumber,
    required this.blacklistId,
    required this.shopId,
    required this.shopName,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.category,
    required this.status,
    required this.blacklistStatus,
    this.shopOwnerId,
    this.blacklistCount = 1,
    this.details,
    this.rentalId,
    this.rentalNumber,
    this.blacklistedBy,
    this.submittedAt,
    this.removedAt,
    this.removedBy,
    this.removalReason,
    this.assignedAdminId,
    this.assignedAdminName,
    this.decisionNote,
    this.decidedAt,
    this.decidedById,
    this.decidedByName,
    this.updatedAt,
  });

  factory BlacklistReport.fromDocument(String id, Map<String, dynamic> data) {
    final Object? number = data[reportNumberField];
    final Object? count = data[blacklistCountField];
    return BlacklistReport(
      reportId: id,
      reportNumber: number is num ? number.toInt() : 0,
      blacklistId: textOf(data[blacklistIdField]) ?? '',
      blacklistCount: count is num && count >= 1 ? count.toInt() : 1,
      shopId: textOf(data[shopIdField]) ?? '',
      shopName: textOf(data[shopNameField]) ?? '',
      shopOwnerId: textOf(data[shopOwnerIdField]),
      customerId: textOf(data[customerIdField]) ?? '',
      customerName: textOf(data[customerNameField]) ?? '',
      customerPhone: textOf(data[customerPhoneField]) ?? '',
      category: ReportCategory.fromName(data[categoryField]),
      details: textOf(data[detailsField]),
      rentalId: textOf(data[rentalIdField]),
      rentalNumber: textOf(data[rentalNumberField]),
      blacklistedBy: ShopActor.fromField(data[blacklistedByField]),
      submittedAt: dateOf(data[submittedAtField]),
      blacklistStatus: BlacklistStatus.fromName(data[blacklistStatusField]),
      removedAt: dateOf(data[removedAtField]),
      removedBy: ShopActor.fromField(data[removedByField]),
      removalReason: textOf(data[removalReasonField]),
      status: ReportStatus.fromName(data[statusField]),
      assignedAdminId: textOf(data[assignedAdminIdField]),
      assignedAdminName: textOf(data[assignedAdminNameField]),
      decisionNote: textOf(data[decisionNoteField]),
      decidedAt: dateOf(data[decidedAtField]),
      decidedById: textOf(data[decidedByIdField]),
      decidedByName: textOf(data[decidedByNameField]),
      updatedAt: dateOf(data[updatedAtField]),
    );
  }

  static const String collection = 'blacklistReports';
  static const String codePrefix = 'RPT-';
  static const String reportNumberField = 'reportNumber';
  static const String blacklistIdField = 'blacklistId';
  static const String blacklistCountField = 'blacklistCount';
  static const String shopIdField = 'shopId';
  static const String shopNameField = 'shopName';
  static const String shopOwnerIdField = 'shopOwnerId';
  static const String customerIdField = 'customerId';
  static const String customerNameField = 'customerName';
  static const String customerPhoneField = 'customerPhone';
  static const String categoryField = 'category';
  static const String detailsField = 'details';
  static const String rentalIdField = 'rentalId';
  static const String rentalNumberField = 'rentalNumber';
  static const String blacklistedByField = 'blacklistedBy';
  static const String submittedAtField = 'submittedAt';
  static const String blacklistStatusField = 'blacklistStatus';
  static const String removedAtField = 'removedAt';
  static const String removedByField = 'removedBy';
  static const String removalReasonField = 'removalReason';
  static const String statusField = 'status';
  static const String assignedAdminIdField = 'assignedAdminId';
  static const String assignedAdminNameField = 'assignedAdminName';
  static const String decisionNoteField = 'decisionNote';
  static const String decidedAtField = 'decidedAt';
  static const String decidedByIdField = 'decidedById';
  static const String decidedByNameField = 'decidedByName';
  static const String updatedAtField = 'updatedAt';

  final String reportId;
  final int reportNumber;
  final String blacklistId;
  final int blacklistCount;
  final String shopId;
  final String shopName;
  final String? shopOwnerId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final ReportCategory category;
  final String? details;
  final String? rentalId;
  final String? rentalNumber;
  final ShopActor? blacklistedBy;
  final DateTime? submittedAt;
  final BlacklistStatus blacklistStatus;
  final DateTime? removedAt;
  final ShopActor? removedBy;
  final String? removalReason;
  final ReportStatus status;
  final String? assignedAdminId;
  final String? assignedAdminName;
  final String? decisionNote;
  final DateTime? decidedAt;
  final String? decidedById;
  final String? decidedByName;
  final DateTime? updatedAt;

  String get reportCode => '$codePrefix$reportNumber';

  bool get isLiftedByShop => blacklistStatus == BlacklistStatus.removed;

  static String? textOf(Object? value) {
    if (value is! String) return null;
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? dateOf(Object? value) =>
      value is Timestamp ? value.toDate() : null;
}
