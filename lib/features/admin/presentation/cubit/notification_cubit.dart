import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/admin_notification.dart';
import '../../domain/repositories/admin_repository.dart';

class NotificationState extends Equatable {
  const NotificationState({
    this.loading = true,
    this.notifications = const [],
    this.error,
  });

  final bool loading;
  final List<AdminNotification> notifications;
  final String? error;

  NotificationState copyWith({
    bool? loading,
    List<AdminNotification>? notifications,
    String? error,
  }) {
    return NotificationState(
      loading: loading ?? this.loading,
      notifications: notifications ?? this.notifications,
      error: error,
    );
  }

  @override
  List<Object?> get props => [loading, notifications, error];
}

class NotificationCubit extends Cubit<NotificationState> {
  NotificationCubit(this.repository) : super(const NotificationState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final result = await repository.getNotifications();
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (items) => emit(state.copyWith(loading: false, notifications: items)),
    );
  }
}
