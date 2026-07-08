import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/member_entity.dart';

abstract class MemberRepository {
  Future<Either<Failure, List<MemberEntity>>> getMembers(String businessId);

  /// Looks up a registered user by email and adds them to the business.
  Future<Either<Failure, MemberEntity>> addMemberByEmail({
    required String businessId,
    required String email,
    required MemberRole role,
    required Set<MemberPermission> permissions,
  });

  Future<Either<Failure, void>> updateMember({
    required String businessId,
    required String uid,
    required MemberRole role,
    required Set<MemberPermission> permissions,
    required bool active,
  });

  Future<Either<Failure, void>> removeMember({
    required String businessId,
    required String uid,
  });
}
