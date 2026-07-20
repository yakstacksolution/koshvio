import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../entities/sale_entity.dart';

abstract class SalesRepository {
  Future<Either<Failure, PageResult<SaleEntity>>> getSales(
    String shopId, {
    PageQuery page,
  });

  Future<Either<Failure, SaleEntity>> createSale(CreateSaleRequest request);

  Future<Either<Failure, void>> recordPayment({
    required String saleId,
    required double amount,
    required String method,
  });

  Future<Either<Failure, void>> voidSale(String saleId);
}
