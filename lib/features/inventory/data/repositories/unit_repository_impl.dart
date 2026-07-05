import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/unit_entity.dart';
import '../../domain/repositories/unit_repository.dart';
import '../datasources/unit_remote_data_source.dart';

class UnitRepositoryImpl implements UnitRepository {
  final UnitRemoteDataSource remoteDataSource;

  UnitRepositoryImpl(this.remoteDataSource);

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

  @override
  Future<Either<Failure, List<UnitEntity>>> getUnits(String shopId) async {
    try {
      return Right(await remoteDataSource.getUnits(shopId));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, UnitEntity>> addUnit({
    required String businessId,
    required String shopId,
    required String name,
    required String shortName,
  }) async {
    try {
      final unit = await remoteDataSource.addUnit(
        businessId: businessId,
        shopId: shopId,
        name: name,
        shortName: shortName,
      );
      return Right(unit);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> updateUnit(
    String unitId,
    Map<String, dynamic> data,
  ) async {
    try {
      await remoteDataSource.updateUnit(unitId, data);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> deleteUnit(String unitId) async {
    try {
      await remoteDataSource.deleteUnit(unitId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }
}
