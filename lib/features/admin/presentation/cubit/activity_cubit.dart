import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/activity_log.dart';
import '../../domain/repositories/admin_repository.dart';

class ActivityState extends Equatable {
  const ActivityState({this.loading = true, this.logs = const [], this.error});

  final bool loading;
  final List<ActivityLog> logs;
  final String? error;

  ActivityState copyWith({
    bool? loading,
    List<ActivityLog>? logs,
    String? error,
  }) {
    return ActivityState(
      loading: loading ?? this.loading,
      logs: logs ?? this.logs,
      error: error,
    );
  }

  @override
  List<Object?> get props => [loading, logs, error];
}

class ActivityCubit extends Cubit<ActivityState> {
  ActivityCubit(this.repository) : super(const ActivityState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final result = await repository.getActivityLogs();
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (logs) => emit(state.copyWith(loading: false, logs: logs)),
    );
  }
}
