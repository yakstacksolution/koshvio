import 'package:equatable/equatable.dart';

import '../../domain/entities/member_entity.dart';

abstract class MemberEvent extends Equatable {
  const MemberEvent();

  @override
  List<Object?> get props => [];
}

class LoadMembersRequested extends MemberEvent {
  final String businessId;
  const LoadMembersRequested(this.businessId);

  @override
  List<Object?> get props => [businessId];
}

class AddMemberRequested extends MemberEvent {
  final String businessId;
  final String email;
  final MemberRole role;
  final Set<MemberPermission> permissions;

  const AddMemberRequested({
    required this.businessId,
    required this.email,
    required this.role,
    required this.permissions,
  });

  @override
  List<Object?> get props => [businessId, email, role, permissions];
}

class UpdateMemberRequested extends MemberEvent {
  final String businessId;
  final String uid;
  final MemberRole role;
  final Set<MemberPermission> permissions;
  final bool active;

  const UpdateMemberRequested({
    required this.businessId,
    required this.uid,
    required this.role,
    required this.permissions,
    required this.active,
  });

  @override
  List<Object?> get props => [businessId, uid, role, permissions, active];
}

class RemoveMemberRequested extends MemberEvent {
  final String businessId;
  final String uid;
  const RemoveMemberRequested({required this.businessId, required this.uid});

  @override
  List<Object?> get props => [businessId, uid];
}
