import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/data/cursor_pager.dart';
import '../../../../core/data/firestore_failures.dart';
import '../../../../core/data/prefix_search.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/resources/strings/app_strings.dart';
import '../../../../core/resources/strings/reports_strings.dart';
import '../models/blacklist_report.dart';
import '../models/report_history_entry.dart';
import '../models/report_list_query.dart';
import '../models/report_review.dart';
import '../models/report_status.dart';

class ReportsRemoteDataSource {
  const ReportsRemoteDataSource(this._firestore);

  static const int _searchLimit = 50;
  static const int _numberLookupLimit = 5;
  static const int _historyLimit = 100;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection(BlacklistReport.collection);

  Query<Map<String, dynamic>> _ordered(ReportListQuery query) {
    Query<Map<String, dynamic>> filtered = _reports;
    if (query.status case final status?) {
      filtered = filtered.where(
        BlacklistReport.statusField,
        isEqualTo: status.name,
      );
    }
    if (query.category case final category?) {
      filtered = filtered.where(
        BlacklistReport.categoryField,
        isEqualTo: category.name,
      );
    }
    if (query.submittedSince case final since?) {
      filtered = filtered.where(
        BlacklistReport.submittedAtField,
        isGreaterThanOrEqualTo: Timestamp.fromDate(since),
      );
    }
    return filtered.orderBy(BlacklistReport.submittedAtField, descending: true);
  }

  List<BlacklistReport> _reportsFrom(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) => [
    for (final document in snapshot.docs)
      BlacklistReport.fromDocument(document.id, document.data()),
  ];

  Future<Either<Failure, CursorPage<BlacklistReport>>> fetchPage(
    ReportListQuery query, {
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
  }) => _read(() async {
    Query<Map<String, dynamic>> page = _ordered(query)
        .limit(ReportListQuery.pageSize);
    if (startAfter != null) page = page.startAfterDocument(startAfter);
    final snapshot = await page.get();
    return (
      items: _reportsFrom(snapshot),
      last: snapshot.docs.lastOrNull,
      hasMore: snapshot.docs.length == ReportListQuery.pageSize,
    );
  });

  Future<Either<Failure, int>> count(ReportListQuery query) => _read(() async {
    final snapshot = await _ordered(query).count().get();
    return snapshot.count ?? 0;
  });

  Future<Either<Failure, Map<ReportStatus, int>>> countByStatus() =>
      _read(() async {
        final snapshots = await Future.wait([
          for (final ReportStatus status in ReportStatus.values)
            _reports
                .where(BlacklistReport.statusField, isEqualTo: status.name)
                .count()
                .get(),
        ]);
        return {
          for (int index = 0; index < ReportStatus.values.length; index++)
            ReportStatus.values[index]: snapshots[index].count ?? 0,
        };
      });

  Future<Either<Failure, List<BlacklistReport>>> findByReportNumber(
    int reportNumber,
  ) => _read(() async {
    final snapshot = await _reports
        .where(BlacklistReport.reportNumberField, isEqualTo: reportNumber)
        .limit(_numberLookupLimit)
        .get();
    return _reportsFrom(snapshot);
  });

  Future<Either<Failure, List<BlacklistReport>>> findByShopName(
    List<String> prefixes,
  ) => _read(() async {
    if (prefixes.isEmpty) return const <BlacklistReport>[];
    final snapshot = await _reports
        .where(
          PrefixSearch.startsWithAny(BlacklistReport.shopNameField, prefixes),
        )
        .limit(_searchLimit)
        .get();
    return _reportsFrom(snapshot);
  });

  Future<Either<Failure, BlacklistReport?>> fetchReport(String reportId) =>
      _read(() async {
        final document = await _reports.doc(reportId).get();
        final Map<String, dynamic>? data = document.data();
        if (!document.exists || data == null) return null;
        return BlacklistReport.fromDocument(document.id, data);
      });

  Future<Either<Failure, List<ReportHistoryEntry>>> fetchHistory(
    String reportId,
  ) => _read(() async {
    final snapshot = await _reports
        .doc(reportId)
        .collection(ReportHistoryEntry.collection)
        .orderBy(ReportHistoryEntry.atField, descending: true)
        .limit(_historyLimit)
        .get();
    return [
      for (final document in snapshot.docs)
        ?ReportHistoryEntry.fromDocument(document.id, document.data()),
    ]..sort(ReportHistoryEntry.newestFirst);
  });

  Future<Either<Failure, Unit>> review(
    String reportId,
    ReportReviewAction action,
    ReportReviewer actor,
  ) async {
    if (!action.isValid) {
      return left(const DataFailure(ReportsStrings.decisionRequired));
    }
    final DocumentReference<Map<String, dynamic>> reference = _reports.doc(
      reportId,
    );
    try {
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(reference);
        final Map<String, dynamic>? data = snapshot.data();
        if (!snapshot.exists || data == null) throw const _ReportMissing();
        final BlacklistReport report = BlacklistReport.fromDocument(
          snapshot.id,
          data,
        );
        if (report.status.isClosed) throw const _ReportClosed();
        final ReportReviewChange? change = action.changeFor(report, actor);
        if (change == null) return;
        transaction.update(reference, {
          ...change.fields,
          if (change.closes)
            BlacklistReport.decidedAtField: FieldValue.serverTimestamp(),
          BlacklistReport.updatedAtField: FieldValue.serverTimestamp(),
        });
        transaction.set(
          reference.collection(ReportHistoryEntry.collection).doc(),
          {
            ReportHistoryEntry.typeField: change.historyType.name,
            ReportHistoryEntry.actorIdField: actor.id,
            ReportHistoryEntry.actorNameField: actor.name,
            ReportHistoryEntry.actorRoleField: ReportHistoryEntry.adminRole,
            ReportHistoryEntry.noteField: change.note,
            ReportHistoryEntry.atField: FieldValue.serverTimestamp(),
          },
        );
      });
      return right(unit);
    } on _ReportMissing {
      return left(const DataFailure(ReportsStrings.reportNotFound));
    } on _ReportClosed {
      return left(const DataFailure(ReportsStrings.reportAlreadyClosed));
    } on FirebaseException catch (error) {
      return left(FirestoreFailures.write(error.code));
    } catch (_) {
      return left(const DataFailure(AppStrings.recordsSaveFailed));
    }
  }

  Future<Either<Failure, T>> _read<T>(Future<T> Function() action) async {
    try {
      return right(await action());
    } on FirebaseException catch (error) {
      return left(FirestoreFailures.read(error.code));
    } catch (_) {
      return left(const DataFailure(AppStrings.recordsLoadFailed));
    }
  }
}

class _ReportMissing implements Exception {
  const _ReportMissing();
}

class _ReportClosed implements Exception {
  const _ReportClosed();
}
