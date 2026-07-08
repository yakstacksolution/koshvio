import 'package:equatable/equatable.dart';

import '../../domain/entities/member_entity.dart';

enum MemberStatus { initial, loading, loaded, saving, success, failure }

class MemberState extends Equatable {
  final MemberStatus status;
  final List<MemberEntity> members;
  final String? errorMessage;

  const MemberState({
    this.status = MemberStatus.initial,
    this.members = const [],
    this.errorMessage,
  });

  MemberState copyWith({
    MemberStatus? status,
    List<MemberEntity>? members,
    String? errorMessage,
  }) {
    return MemberState(
      status: status ?? this.status,
      members: members ?? this.members,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, members, errorMessage];
}
