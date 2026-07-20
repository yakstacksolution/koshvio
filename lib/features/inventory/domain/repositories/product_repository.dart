import 'dart:io';

import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../entities/product_entity.dart';

abstract class ProductRepository {
  Future<Either<Failure, PageResult<ProductEntity>>> getProducts(
    ProductFilter filter, {
    PageQuery page,
  });

  Future<Either<Failure, ProductEntity>> getProduct(String productId);

  Future<Either<Failure, ProductEntity>> addProduct(
    ProductEntity product, {
    File? image,
  });

  Future<Either<Failure, void>> editProduct(
    String productId,
    Map<String, dynamic> data, {
    File? image,
  });

  Future<Either<Failure, void>> restockProduct({
    required String productId,
    required double quantity,
    required double unitCost,
    String? note,
  });

  Future<Either<Failure, void>> sellProduct({
    required String productId,
    required double quantity,
    required double unitSellingPrice,
    String? note,
  });

  /// Soft delete.
  Future<Either<Failure, void>> archiveProduct(String productId);

  Future<Either<Failure, void>> restoreProduct(String productId);

  Future<Either<Failure, bool>> isSkuUnique(
    String shopId,
    String sku, {
    String? excludeId,
  });

  Future<Either<Failure, String>> generateSku(String shopId, String? prefix);
}
