import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/platform_user.dart';
import '../../domain/repositories/admin_repository.dart';

class UserMgmtState extends Equatable {
  const UserMgmtState({
    this.loading = true,
    this.users = const [],
    this.error,
    this.query = '',
  });

  final bool loading;
  final List<PlatformUser> users;
  final String? error;
  final String query;

  List<PlatformUser> get visibleUsers {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return users;
    return users
        .where(
          (u) => '${u.displayName ?? ''} ${u.email} ${u.phone ?? ''}'
              .toLowerCase()
              .contains(q),
        )
        .toList();
  }

  UserMgmtState copyWith({
    bool? loading,
    List<PlatformUser>? users,
    String? error,
    String? query,
  }) {
    return UserMgmtState(
      loading: loading ?? this.loading,
      users: users ?? this.users,
      error: error,
      query: query ?? this.query,
    );
  }

  @override
  List<Object?> get props => [loading, users, error, query];
}

class UserMgmtCubit extends Cubit<UserMgmtState> {
  UserMgmtCubit(this.repository) : super(const UserMgmtState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final result = await repository.getUsers();
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (users) => emit(state.copyWith(loading: false, users: users)),
    );
  }

  void setQuery(String query) => emit(state.copyWith(query: query));
}
