import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/admin_repository.dart';
import '../../domain/services/admin_analytics.dart';

class AdminDashboardState extends Equatable {
  const AdminDashboardState({
    this.loading = true,
    this.stats,
    this.error,
    this.preset = AdminRangePreset.month,
  });

  final bool loading;
  final AdminStats? stats;
  final String? error;
  final AdminRangePreset preset;

  AdminDashboardState copyWith({
    bool? loading,
    AdminStats? stats,
    String? error,
    AdminRangePreset? preset,
  }) {
    return AdminDashboardState(
      loading: loading ?? this.loading,
      stats: stats ?? this.stats,
      error: error,
      preset: preset ?? this.preset,
    );
  }

  @override
  List<Object?> get props => [loading, stats, error, preset];
}

class AdminDashboardCubit extends Cubit<AdminDashboardState> {
  AdminDashboardCubit(this.repository) : super(const AdminDashboardState());

  final AdminRepository repository;
  PlatformSnapshot? _snapshot;

  Future<void> load({AdminRangePreset? preset}) async {
    final activePreset = preset ?? state.preset;
    emit(state.copyWith(loading: true, error: null, preset: activePreset));

    final result = await repository.loadDashboardSnapshot();
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (snapshot) {
        _snapshot = snapshot;
        emit(state.copyWith(loading: false, stats: _compute(activePreset)));
      },
    );
  }

  void changeRange(AdminRangePreset preset) {
    if (_snapshot == null) {
      load(preset: preset);
      return;
    }
    emit(state.copyWith(preset: preset, stats: _compute(preset)));
  }

  AdminStats _compute(AdminRangePreset preset) {
    final snapshot = _snapshot!;
    final now = DateTime.now();
    final range = AdminDateRange.forPreset(preset, now);
    return AdminStats.build(
      shops: snapshot.shops,
      totalUsers: snapshot.userCount,
      sales: snapshot.sales,
      purchases: snapshot.purchases,
      range: range,
      now: now,
    );
  }
}
