import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/analytics_mock_data.dart';
import '../../data/models/analytics_export.dart';
import '../../data/models/analytics_live_data.dart';
import '../../data/models/analytics_snapshot.dart';
import '../../data/repositories/analytics_export_repository.dart';
import '../../data/repositories/analytics_repository.dart';
import 'analytics_state.dart';

class AnalyticsCubit extends Cubit<AnalyticsState> {
  AnalyticsCubit(this._repository, this._exports)
    : super(const AnalyticsState());

  final AnalyticsRepository _repository;
  final AnalyticsExportRepository _exports;

  int _trendsRequest = 0;

  Future<void> load({bool refresh = false}) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, loadError: () => null));
    await Future.wait([
      _loadOverview(refresh: refresh),
      _loadTrends(refresh: refresh),
    ]);
  }

  Future<String?> export(AnalyticsExportRequest request) async {
    if (state.isExporting) return null;
    emit(state.copyWith(isExporting: true));
    final result = await _exports.export(
      request,
      range: state.range,
      withPreviousYear: state.isComparing,
    );
    if (isClosed) return null;
    emit(state.copyWith(isExporting: false));
    return result.match((failure) => failure.message, (_) => null);
  }

  void selectPeriod(AnalyticsPeriod period) {
    if (period == state.period) return;
    _changeRange(AnalyticsRange.forPeriod(period).first);
  }

  void selectRange(AnalyticsRange range) {
    if (range == state.range) return;
    _changeRange(range);
  }

  void setCompare(bool value) {
    emit(state.copyWith(compareWithPreviousYear: value));
    if (state.isComparing && state.trends?.hasPreviousYear != true) {
      _loadTrends();
    }
  }

  void _changeRange(AnalyticsRange range) {
    emit(state.copyWith(range: range, loadError: () => null));
    _loadTrends();
  }

  Future<void> _loadOverview({required bool refresh}) async {
    final result = await _repository.fetchOverview(refresh: refresh);
    if (isClosed) return;
    result.match(
      (failure) => emit(
        _composed(
          state.copyWith(
            isLoading: false,
            updatedAt: state.updatedAt ?? DateTime.now(),
            loadError: () => failure.message,
          ),
        ),
      ),
      (overview) => emit(
        _composed(
          state.copyWith(
            isLoading: false,
            overview: overview,
            updatedAt: overview.fetchedAt,
            loadError: () => overview.failure?.message ?? state.loadError,
          ),
        ),
      ),
    );
  }

  Future<void> _loadTrends({bool refresh = false}) async {
    final int request = ++_trendsRequest;
    final AnalyticsRange range = state.range;
    AnalyticsTrends? current() =>
        state.trends?.range == range ? state.trends : null;
    emit(_composed(state.copyWith(isLoadingTrends: true, trends: current)));
    final result = await _repository.fetchTrends(
      range,
      withPreviousYear: state.isComparing,
      refresh: refresh,
    );
    if (isClosed || request != _trendsRequest) return;
    result.match(
      (failure) => emit(
        _composed(
          state.copyWith(
            isLoadingTrends: false,
            trends: current,
            loadError: () => failure.message,
          ),
        ),
      ),
      (trends) => emit(
        _composed(
          state.copyWith(
            isLoadingTrends: false,
            trends: () => trends,
            loadError: () => trends.failure?.message ?? state.loadError,
          ),
        ),
      ),
    );
  }

  AnalyticsState _composed(AnalyticsState next) {
    if (next.isLoading && next.snapshot == null) return next;
    AnalyticsSnapshot snapshot = AnalyticsMockData.snapshot(
      next.updatedAt ?? DateTime.now(),
    );
    if (next.overview case final AnalyticsOverview overview) {
      snapshot = snapshot.withOverview(overview);
    }
    if (next.trends case final AnalyticsTrends trends) {
      snapshot = snapshot.withTrends(trends);
    }
    return next.copyWith(snapshot: snapshot);
  }
}
