import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/data/firestore_failures.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/resources/strings/app_strings.dart';
import '../../../shop_owners/data/models/shop_owner.dart';
import '../../../shops/data/models/shop.dart';

class AnalyticsRemoteDataSource {
  const AnalyticsRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _shops =>
      _firestore.collection(Shop.collection);

  CollectionReference<Map<String, dynamic>> get _owners =>
      _firestore.collection(ShopOwner.collection);

  Future<Either<Failure, int>> countShopsRegistered(
    DateTime start,
    DateTime end,
  ) => _count(_between(_shops, Shop.createdAtField, start, end));

  Future<Either<Failure, int>> countOwnersRegistered(
    DateTime start,
    DateTime end,
  ) => _count(_between(_owners, ShopOwner.createdAtField, start, end));

  Future<Either<Failure, int>> countActiveSubscriptionsOnPlan(String planId) =>
      _count(
        _shops.where(
          Filter.and(
            Filter(Shop.planIdField, isEqualTo: planId),
            Filter(Shop.subscriptionStatusField, isEqualTo: Shop.statusActive),
          ),
        ),
      );

  Future<Either<Failure, int>> countRestrictedShops() =>
      _count(_shops.where(Shop.isRestrictedField, isEqualTo: true));

  Future<Either<Failure, int>> countExpiringSoon(DateTime limit) => _count(
    _shops.where(
      Filter.and(
        Filter(Shop.subscriptionStatusField, isEqualTo: Shop.statusActive),
        Filter(
          Shop.subscriptionExpiresAtField,
          isLessThanOrEqualTo: Timestamp.fromDate(limit),
        ),
      ),
    ),
  );

  Future<Either<Failure, int>> countExpired(DateTime start, DateTime end) =>
      _count(
        _between(
          _shops,
          Shop.subscriptionExpiresAtField,
          start,
          end,
        ).where(Shop.subscriptionStatusField, isEqualTo: Shop.statusExpired),
      );

  Query<Map<String, dynamic>> _between(
    Query<Map<String, dynamic>> query,
    String field,
    DateTime start,
    DateTime end,
  ) => query.where(
    Filter.and(
      Filter(field, isGreaterThanOrEqualTo: Timestamp.fromDate(start)),
      Filter(field, isLessThan: Timestamp.fromDate(end)),
    ),
  );

  Future<Either<Failure, int>> _count(Query<Map<String, dynamic>> query) async {
    try {
      final AggregateQuerySnapshot snapshot = await query.count().get();
      return right(snapshot.count ?? 0);
    } on FirebaseException catch (error) {
      return left(FirestoreFailures.read(error.code));
    } catch (_) {
      return left(const DataFailure(AppStrings.recordsLoadFailed));
    }
  }
}
