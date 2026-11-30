import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/report_category.dart';
import '../../data/models/report_list_query.dart';
import '../../data/models/report_search.dart';
import '../../data/repositories/reports_repository.dart';
import 'reports_state.dart';

class ReportsCubit extends Cubit<ReportsState> {
  ReportsCubit(
    this._repository, {
    ReportStatusFilter initialFilter = ReportStatusFilter.all,
  }) : super(ReportsState(statusFilter: initialFilter));

  static const Duration _searchDebounce = Duration(milliseconds: 500);

  final ReportsRepository _repository;
  Timer? _searchTimer;
  int _request = 0;

  Future<void> load() async {
    _repository.clear();
    emit(state.copyWith(updatedAt: DateTime.now()));
    final counts = _repository.countByStatus();
    await _fetch(page: 1);
    final countResult = await counts;
    if (isClosed) return;
    emit(
      state.copyWith(
        statusCounts: countResult.getOrElse((_) => state.statusCounts),
      ),
    );
  }

  Future<void> retry() => _fetch(page: state.page);

  void search(String query) {
    emit(state.copyWith(query: query));
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDebounce, () {
      final String term = ReportSearch.normalize(query);
      final String applied = ReportSearch.isActive(term) ? term : '';
      if (applied == state.activeSearch) return;
      emit(state.copyWith(activeSearch: applied, searchMatches: const []));
      _fetch(page: 1);
    });
  }

  void filterByStatus(ReportStatusFilter filter) {
    if (filter == state.statusFilter) return;
    emit(state.copyWith(statusFilter: filter));
    _fetch(page: 1);
  }

  void filterByCategory(ReportCategory? category) {
    if (category == state.category) return;
    emit(state.copyWith(category: () => category));
    _fetch(page: 1);
  }

  void filterByDate(ReportDateFilter filter) {
    if (filter == state.dateFilter) return;
    emit(state.copyWith(dateFilter: filter));
    _fetch(page: 1);
  }

  void goToPage(int page) {
    if (page < 1 || page > state.pageCount || page == state.page) return;
    if (state.isSearching) {
      emit(state.copyWith(page: page));
      return;
    }
    _fetch(page: page, recount: false);
  }

  Future<void> _fetch({required int page, bool recount = true}) async {
    final int request = ++_request;
    emit(state.copyWith(isLoading: true, page: page, errorMessage: () => null));
    if (state.isSearching) {
      final matches = await _repository.findSearchMatches(state.activeSearch);
      if (isClosed || request != _request) return;
      emit(
        matches.match(
          (failure) => state.copyWith(
            isLoading: false,
            errorMessage: () => failure.message,
          ),
          (found) => state.copyWith(
            isLoading: false,
            hasLoaded: true,
            searchMatches: found,
          ),
        ),
      );
      return;
    }

    final ReportListQuery query = state.listQuery;
    final pageResult = _repository.fetchPage(query, page);
    final countResult = recount ? _repository.count(query) : null;
    final rows = await pageResult;
    final total = await countResult;
    if (isClosed || request != _request) return;

    final String? failure =
        rows.fold((failure) => failure.message, (_) => null) ??
        total?.fold((failure) => failure.message, (_) => null);
    if (failure != null) {
      emit(state.copyWith(isLoading: false, errorMessage: () => failure));
      return;
    }
    emit(
      state.copyWith(
        isLoading: false,
        hasLoaded: true,
        rows: rows.getOrElse((_) => const []),
        serverTotal: total?.getOrElse((_) => 0) ?? state.serverTotal,
      ),
    );
  }

  @override
  Future<void> close() {
    _searchTimer?.cancel();
    return super.close();
  }
}
