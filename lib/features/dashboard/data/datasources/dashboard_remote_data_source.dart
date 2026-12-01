import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/data/firestore_failures.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/resources/strings/app_strings.dart';
import '../../../reports/data/models/blacklist_report.dart';
import '../../../reports/data/models/report_status.dart';
import '../../../shop_owners/data/models/shop_owner.dart';
import '../../../shops/data/models/shop.dart';
import '../models/dashboard_counts.dart';

class DashboardRemoteDataSource {
  const DashboardRemoteDataSource(this._firestore);

  static const String itemsCollection = 'items';
  static const String customersCollection = 'customers';
  static const String rentalsCollection = 'rentals';

  final FirebaseFirestore _firestore;

  Future<Either<Failure, DashboardCounts>> fetchCounts() async {
    final List<Either<Failure, int>> results = await Future.wait([
      _guard(_count(_firestore.collection(Shop.collection))),
      _guard(_count(_firestore.collection(ShopOwner.collection))),
      _guard(_shopRecordCount(itemsCollection)),
      _guard(_shopRecordCount(customersCollection)),
      _guard(_shopRecordCount(rentalsCollection)),
      _guard(_reportCount(ReportStatus.pending)),
      _guard(_reportCount(ReportStatus.underReview)),
    ]);
    final List<Failure> failures = [
      for (final result in results)
        if (result.getLeft().toNullable() case final Failure failure) failure,
    ];
    if (failures.length == results.length) return left(failures.first);
    int? valueAt(int index) => results[index].toNullable();
    return right(
      DashboardCounts(
        totalShops: valueAt(0),
        totalShopOwners: valueAt(1),
        totalItems: valueAt(2),
        totalCustomers: valueAt(3),
        totalRentals: valueAt(4),
        reportsPending: valueAt(5),
        reportsUnderReview: valueAt(6),
        fetchedAt: DateTime.now(),
        failure: failures.isEmpty ? null : failures.first,
      ),
    );
  }

  Future<Either<Failure, int>> _guard(Future<int> count) async {
    try {
      return right(await count);
    } on FirebaseException catch (error) {
      return left(FirestoreFailures.read(error.code));
    } catch (_) {
      return left(const DataFailure(AppStrings.recordsLoadFailed));
    }
  }

  Future<int> _reportCount(ReportStatus status) => _count(
    _firestore
        .collection(BlacklistReport.collection)
        .where(BlacklistReport.statusField, isEqualTo: status.name),
  );

  Future<int> _shopRecordCount(String collection) =>
      _count(_firestore.collectionGroup(collection));

  Future<int> _count(Query<Map<String, dynamic>> query) async {
    final AggregateQuerySnapshot snapshot = await query.count().get();
    return snapshot.count ?? 0;
  }
}
