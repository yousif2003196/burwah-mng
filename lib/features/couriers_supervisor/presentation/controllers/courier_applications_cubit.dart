import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/repositories/couriers_supervisor_repository.dart';

class CourierApplicationsState {
  final String status;
  final String query;
  final ApplicationStats? stats;
  final List<CourierApplication> items;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final int page;
  final String? error;

  const CourierApplicationsState({
    this.status = 'pending',
    this.query = '',
    this.stats,
    this.items = const [],
    this.loading = true,
    this.loadingMore = false,
    this.hasMore = false,
    this.page = 1,
    this.error,
  });

  CourierApplicationsState copyWith({
    String? status,
    String? query,
    ApplicationStats? stats,
    List<CourierApplication>? items,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    int? page,
    String? error,
    bool clearError = false,
  }) =>
      CourierApplicationsState(
        status: status ?? this.status,
        query: query ?? this.query,
        stats: stats ?? this.stats,
        items: items ?? this.items,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        hasMore: hasMore ?? this.hasMore,
        page: page ?? this.page,
        error: clearError ? null : (error ?? this.error),
      );
}

/// Join requests: the four counters, the status filter, search and paging.
class CourierApplicationsCubit extends Cubit<CourierApplicationsState> {
  CourierApplicationsCubit(this._repo) : super(const CourierApplicationsState());

  final CouriersSupervisorRepository _repo;
  int _generation = 0;

  Future<void> load() async {
    final gen = ++_generation;
    emit(state.copyWith(loading: state.items.isEmpty, clearError: true, page: 1));
    final results = await Future.wait([
      _repo.applicationStats(),
      _repo.applications(status: state.status, query: state.query),
    ]);
    if (isClosed || gen != _generation) return;
    final statsResult = results[0].fold((f) => null, (s) => s as ApplicationStats);
    results[1].fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message, items: const [])),
      (page) {
        final p = page as ApplicationsPage;
        emit(state.copyWith(loading: false, stats: statsResult, items: p.items, hasMore: p.hasMore, page: 1));
      },
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore) return;
    final gen = _generation;
    emit(state.copyWith(loadingMore: true));
    final next = state.page + 1;
    final result = await _repo.applications(status: state.status, query: state.query, page: next);
    if (isClosed || gen != _generation) return;
    result.fold(
      (_) => emit(state.copyWith(loadingMore: false)),
      (p) => emit(state.copyWith(loadingMore: false, items: [...state.items, ...p.items], hasMore: p.hasMore, page: next)),
    );
  }

  void setStatus(String status) {
    if (status == state.status) return;
    emit(state.copyWith(status: status, items: const []));
    load();
  }

  void search(String query) {
    emit(state.copyWith(query: query.trim()));
    load();
  }
}
