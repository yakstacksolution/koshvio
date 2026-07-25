import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../entities/purchase_entity.dart';

abstract class PurchaseRepository {
  Future<Either<Failure, PageResult<PurchaseEntity>>> getPurchases(
    String shopId, {
    PageQuery page,
  });

  Future<Either<Failure, PurchaseEntity>> createPurchase(
    CreatePurchaseRequest request,
  );

  Future<Either<Failure, PurchaseEntity>> saveDraft(
    CreatePurchaseRequest request,
  );

  Future<Either<Failure, void>> voidPurchase({
    required String purchaseId,
    required String reason,
  });

  Future<Either<Failure, void>> returnPurchase({
    required String purchaseId,
    required List<PurchaseReturnLine> lines,
    required String reason,
  });

  Future<Either<Failure, void>> recordPayment({
    required String purchaseId,
    required double amount,
    required String method,
  });
}
