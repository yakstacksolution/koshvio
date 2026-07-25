import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/member_repository.dart';
import 'member_event.dart';
import 'member_state.dart';

class MemberBloc extends Bloc<MemberEvent, MemberState> {
  final MemberRepository repository;
  String? _businessId;

  MemberBloc({required this.repository}) : super(const MemberState()) {
    on<LoadMembersRequested>(_onLoad);
    on<AddMemberRequested>(_onAdd);
    on<UpdateMemberRequested>(_onUpdate);
    on<RemoveMemberRequested>(_onRemove);
  }

  Future<void> _onLoad(
    LoadMembersRequested e,
    Emitter<MemberState> emit,
  ) async {
    _businessId = e.businessId;
    emit(state.copyWith(status: MemberStatus.loading));
    final result = await repository.getMembers(e.businessId);
    result.fold(
      (f) => emit(
        state.copyWith(status: MemberStatus.failure, errorMessage: f.message),
      ),
      (members) =>
          emit(state.copyWith(status: MemberStatus.loaded, members: members)),
    );
  }

  Future<void> _reload(Emitter<MemberState> emit) async {
    if (_businessId == null) return;
    final result = await repository.getMembers(_businessId!);
    result.fold(
      (f) => emit(
        state.copyWith(status: MemberStatus.failure, errorMessage: f.message),
      ),
      (members) =>
          emit(state.copyWith(status: MemberStatus.success, members: members)),
    );
  }

  Future<void> _onAdd(AddMemberRequested e, Emitter<MemberState> emit) async {
    emit(state.copyWith(status: MemberStatus.saving));
    final result = await repository.addMemberByEmail(
      businessId: e.businessId,
      email: e.email,
      role: e.role,
      permissions: e.permissions,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: MemberStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onUpdate(
    UpdateMemberRequested e,
    Emitter<MemberState> emit,
  ) async {
    emit(state.copyWith(status: MemberStatus.saving));
    final result = await repository.updateMember(
      businessId: e.businessId,
      uid: e.uid,
      role: e.role,
      permissions: e.permissions,
      active: e.active,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: MemberStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onRemove(
    RemoveMemberRequested e,
    Emitter<MemberState> emit,
  ) async {
    final result = await repository.removeMember(
      businessId: e.businessId,
      uid: e.uid,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: MemberStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }
}
