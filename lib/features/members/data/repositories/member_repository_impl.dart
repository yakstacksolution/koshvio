import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/member_entity.dart';
import '../../domain/repositories/member_repository.dart';
import '../datasources/member_remote_data_source.dart';

class MemberRepositoryImpl implements MemberRepository {
  final MemberRemoteDataSource remoteDataSource;

  MemberRepositoryImpl(this.remoteDataSource);

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

  @override
  Future<Either<Failure, List<MemberEntity>>> getMembers(
    String businessId,
  ) async {
    try {
      return Right(await remoteDataSource.getMembers(businessId));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, MemberEntity>> addMemberByEmail({
    required String businessId,
    required String email,
    required MemberRole role,
    required Set<MemberPermission> permissions,
  }) async {
    try {
      final member = await remoteDataSource.addMemberByEmail(
        businessId: businessId,
        email: email,
        role: role,
        permissions: permissions,
      );
      return Right(member);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> updateMember({
    required String businessId,
    required String uid,
    required MemberRole role,
    required Set<MemberPermission> permissions,
    required bool active,
  }) async {
    try {
      await remoteDataSource.updateMember(
        businessId: businessId,
        uid: uid,
        role: role,
        permissions: permissions,
        active: active,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> removeMember({
    required String businessId,
    required String uid,
  }) async {
    try {
      await remoteDataSource.removeMember(businessId: businessId, uid: uid);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }
}
