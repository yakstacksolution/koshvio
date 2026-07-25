import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/stock_movement_entity.dart';

abstract class InventoryLedgerRepository {
  Future<Either<Failure, List<StockMovementEntity>>> getMovements({
    required String shopId,
    String? productId,
    StockMovementType? type,
    int limit = 100,
  });

  Future<Either<Failure, void>> postAdjustment(StockAdjustmentRequest request);
}
