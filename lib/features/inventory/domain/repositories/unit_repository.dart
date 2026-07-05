import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/unit_entity.dart';

abstract class UnitRepository {
  Future<Either<Failure, List<UnitEntity>>> getUnits(String shopId);

  Future<Either<Failure, UnitEntity>> addUnit({
    required String businessId,
    required String shopId,
    required String name,
    required String shortName,
  });

  Future<Either<Failure, void>> updateUnit(
    String unitId,
    Map<String, dynamic> data,
  );

  /// System units cannot be deleted; the impl enforces this.
  Future<Either<Failure, void>> deleteUnit(String unitId);
}
