import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rent_easy_admin/features/reports/data/models/blacklist_report.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_category.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_history_entry.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_list_query.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_review.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_search.dart';
import 'package:rent_easy_admin/features/reports/data/models/report_status.dart';

final DateTime _submittedAt = DateTime(2026, 11, 28, 10, 30);

Map<String, dynamic> _reportFields({
  Map<String, dynamic> overrides = const {},
}) => {
  'reportNumber': 1001,
  'blacklistId': 'shopA_cust1',
  'blacklistCount': 2,
  'shopId': 'shopA',
  'shopName': 'Kumar Rentals',
  'shopOwnerId': 'owner1',
  'customerId': 'cust1',
  'customerName': ' Rajesh Menon ',
  'customerPhone': '+919876543210',
  'category': 'itemNotReturned',
  'details': 'Mixer not returned',
  'rentalId': 'rental1',
  'rentalNumber': 'R-104',
  'itemIds': <String>[],
  'blacklistedBy': {'userId': 'emp1', 'name': 'Biju', 'role': 'employee'},
  'submittedAt': Timestamp.fromDate(_submittedAt),
  'blacklistStatus': 'active',
  'removedAt': null,
  'removedBy': null,
  'removalReason': null,
  'status': 'pending',
  'assignedAdminId': null,
  'assignedAdminName': null,
  'decisionNote': null,
  'decidedAt': null,
  'decidedById': null,
  'decidedByName': null,
  ...overrides,
};

BlacklistReport _report({Map<String, dynamic> overrides = const {}}) =>
    BlacklistReport.fromDocument(
      'shopA_cust1_2',
      _reportFields(overrides: overrides),
    );

const ReportReviewer _arjun = ReportReviewer(id: 'adminDoc1', name: 'Arjun');
const ReportReviewer _meera = ReportReviewer(id: 'adminDoc2', name: 'Meera');

void main() {
  group('BlacklistReport.fromDocument', () {
    test('reads a report written by the trigger', () {
      final BlacklistReport report = _report();
      expect(report.reportId, 'shopA_cust1_2');
      expect(report.reportCode, 'RPT-1001');
      expect(report.blacklistCount, 2);
      expect(report.shopName, 'Kumar Rentals');
      expect(report.customerName, 'Rajesh Menon');
      expect(report.category, ReportCategory.itemNotReturned);
      expect(report.rentalNumber, 'R-104');
      expect(report.blacklistedBy?.name, 'Biju');
      expect(report.blacklistedBy?.role, ShopActorRole.employee);
      expect(report.submittedAt, _submittedAt);
      expect(report.status, ReportStatus.pending);
      expect(report.blacklistStatus, BlacklistStatus.active);
      expect(report.isLiftedByShop, isFalse);
      expect(report.assignedAdminId, isNull);
    });

    test('reads a lifted, decided report', () {
      final BlacklistReport report = _report(
        overrides: {
          'blacklistStatus': 'removed',
          'removedBy': {'userId': 'owner1', 'name': 'Anil', 'role': 'owner'},
          'removalReason': 'Paid in full',
          'status': 'resolved',
          'decisionNote': 'Settled with the shop',
          'decidedByName': 'Arjun',
        },
      );
      expect(report.isLiftedByShop, isTrue);
      expect(report.removedBy?.role, ShopActorRole.owner);
      expect(report.removalReason, 'Paid in full');
      expect(report.status, ReportStatus.resolved);
      expect(report.decisionNote, 'Settled with the shop');
    });

    test('unknown or missing values fall back safely', () {
      final BlacklistReport report = BlacklistReport.fromDocument('x', {
        'category': 'somethingNew',
        'status': 'archived',
        'details': '   ',
      });
      expect(report.reportNumber, 0);
      expect(report.blacklistCount, 1);
      expect(report.category, ReportCategory.other);
      expect(report.status, ReportStatus.pending);
      expect(report.details, isNull);
      expect(report.submittedAt, isNull);
      expect(report.blacklistedBy, isNull);
    });
  });

  group('ReportHistoryEntry', () {
    test('reads trigger and admin entries and skips unknown types', () {
      final ReportHistoryEntry? lifted = ReportHistoryEntry.fromDocument(
        'liftedByShop',
        {
          'type': 'liftedByShop',
          'actorId': 'owner1',
          'actorName': 'Anil',
          'actorRole': 'owner',
          'note': 'Paid in full',
          'at': Timestamp.fromDate(_submittedAt),
        },
      );
      expect(lifted?.type, ReportHistoryType.liftedByShop);
      expect(lifted?.isByAdmin, isFalse);
      expect(lifted?.note, 'Paid in full');

      final ReportHistoryEntry? resolved = ReportHistoryEntry.fromDocument(
        'h1',
        {'type': 'resolved', 'actorName': 'Arjun', 'actorRole': 'admin'},
      );
      expect(resolved?.isByAdmin, isTrue);
      expect(ReportHistoryEntry.fromDocument('h2', {'type': 'other'}), isNull);
    });
  });

  group('AssignReport', () {
    test('assigning a pending report starts the review', () {
      final ReportReviewChange? change = const AssignReport(_meera)
          .changeFor(_report(), _arjun);
      expect(change?.fields, {
        'status': 'underReview',
        'assignedAdminId': 'adminDoc2',
        'assignedAdminName': 'Meera',
      });
      expect(change?.historyType, ReportHistoryType.reviewStarted);
      expect(change?.note, 'Meera');
      expect(change?.closes, isFalse);
    });

    test('reassigning a report under review keeps its status', () {
      final BlacklistReport report = _report(
        overrides: {
          'status': 'underReview',
          'assignedAdminId': 'adminDoc1',
          'assignedAdminName': 'Arjun',
        },
      );
      final ReportReviewChange? change = const AssignReport(_meera)
          .changeFor(report, _arjun);
      expect(change?.fields, {
        'assignedAdminId': 'adminDoc2',
        'assignedAdminName': 'Meera',
      });
      expect(change?.historyType, ReportHistoryType.assigned);
    });

    test('removing the assignment records an unassignment', () {
      final BlacklistReport report = _report(
        overrides: {
          'status': 'underReview',
          'assignedAdminId': 'adminDoc1',
          'assignedAdminName': 'Arjun',
        },
      );
      final ReportReviewChange? change = const AssignReport(null)
          .changeFor(report, _arjun);
      expect(change?.fields, {
        'assignedAdminId': null,
        'assignedAdminName': null,
      });
      expect(change?.historyType, ReportHistoryType.unassigned);
      expect(change?.note, isNull);
    });

    test('assigning the same admin again changes nothing', () {
      final BlacklistReport report = _report(
        overrides: {'assignedAdminId': 'adminDoc2'},
      );
      expect(const AssignReport(_meera).changeFor(report, _arjun), isNull);
      expect(const AssignReport(null).changeFor(_report(), _arjun), isNull);
    });
  });

  group('CloseReport', () {
    test('resolving records the decision and assigns an unassigned report', () {
      final ReportReviewChange? change = const CloseReport.resolve(
        '  Item returned  ',
      ).changeFor(_report(), _arjun);
      expect(change?.fields, {
        'status': 'resolved',
        'decisionNote': 'Item returned',
        'decidedById': 'adminDoc1',
        'decidedByName': 'Arjun',
        'assignedAdminId': 'adminDoc1',
        'assignedAdminName': 'Arjun',
      });
      expect(change?.historyType, ReportHistoryType.resolved);
      expect(change?.note, 'Item returned');
      expect(change?.closes, isTrue);
    });

    test('dismissing keeps an existing assignment', () {
      final BlacklistReport report = _report(
        overrides: {
          'status': 'underReview',
          'assignedAdminId': 'adminDoc2',
          'assignedAdminName': 'Meera',
        },
      );
      final ReportReviewChange? change = const CloseReport.dismiss('Not proven')
          .changeFor(report, _arjun);
      expect(change?.fields['status'], 'dismissed');
      expect(change?.fields.containsKey('assignedAdminId'), isFalse);
      expect(change?.historyType, ReportHistoryType.dismissed);
    });

    test('a decision note is required and limited in length', () {
      expect(const CloseReport.resolve('   ').isValid, isFalse);
      expect(CloseReport.resolve('x' * 1001).isValid, isFalse);
      expect(CloseReport.dismiss('x' * 1000).isValid, isTrue);
      expect(const AssignReport(null).isValid, isTrue);
    });
  });

  group('ReportSearch', () {
    test('reads report numbers with or without the code prefix', () {
      expect(ReportSearch.reportNumberFor('1001'), 1001);
      expect(ReportSearch.reportNumberFor(' RPT-1001 '), 1001);
      expect(ReportSearch.reportNumberFor('rpt 1001'), 1001);
      expect(ReportSearch.reportNumberFor('Kumar'), isNull);
      expect(ReportSearch.reportNumberFor('RPT-'), isNull);
    });

    test('searches shop names from two characters', () {
      expect(ReportSearch.shopNamePrefixesFor('k'), isEmpty);
      expect(ReportSearch.shopNamePrefixesFor('kumar'), contains('Kumar'));
      expect(ReportSearch.isActive('k'), isFalse);
      expect(ReportSearch.isActive('7'), isTrue);
      expect(ReportSearch.isActive('ku'), isTrue);
    });

    test('matches a report by number or shop name prefix', () {
      final BlacklistReport report = _report();
      expect(ReportSearch.matches(report, 'RPT-1001'), isTrue);
      expect(ReportSearch.matches(report, 'kumar ren'), isTrue);
      expect(ReportSearch.matches(report, 'rentals'), isFalse);
      expect(ReportSearch.matches(report, '1002'), isFalse);
    });
  });

  test('a list query filters search results locally', () {
    final BlacklistReport report = _report();
    expect(const ReportListQuery().matches(report), isTrue);
    expect(
      const ReportListQuery(
        status: ReportStatus.pending,
        category: ReportCategory.itemNotReturned,
      ).matches(report),
      isTrue,
    );
    expect(
      const ReportListQuery(status: ReportStatus.resolved).matches(report),
      isFalse,
    );
    expect(
      ReportListQuery(submittedSince: DateTime(2026, 11, 29)).matches(report),
      isFalse,
    );
    expect(
      ReportListQuery(submittedSince: DateTime(2026, 11, 28)).matches(report),
      isTrue,
    );
    expect(
      const ReportListQuery(status: ReportStatus.pending),
      const ReportListQuery(status: ReportStatus.pending),
    );
  });
}
