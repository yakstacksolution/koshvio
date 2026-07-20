import 'dart:io';

import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/repositories/product_repository.dart';
import '../datasources/product_remote_data_source.dart';

class ProductRepositoryImpl implements ProductRepository {
  final ProductRemoteDataSource remoteDataSource;

  ProductRepositoryImpl(this.remoteDataSource);

  String _msg(Object error) {
    return error.toString().replaceFirst(
      RegExp(r'^(Exception|Bad state|Invalid argument\(s\)):\s*'),
      '',
    );
  }

  @override
  Future<Either<Failure, PageResult<ProductEntity>>> getProducts(
    ProductFilter filter, {
    PageQuery page = const PageQuery(),
  }) async {
    try {
      final result = await remoteDataSource.getProducts(filter, page: page);
      return Right(result.map<ProductEntity>((m) => m));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, ProductEntity>> getProduct(String productId) async {
    try {
      return Right(await remoteDataSource.getProduct(productId));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, ProductEntity>> addProduct(
    ProductEntity product, {
    File? image,
  }) async {
    try {
      return Right(await remoteDataSource.addProduct(product, image: image));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> editProduct(
    String productId,
    Map<String, dynamic> data, {
    File? image,
  }) async {
    try {
      await remoteDataSource.editProduct(productId, data, image: image);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> restockProduct({
    required String productId,
    required double quantity,
    required double unitCost,
    String? note,
  }) async {
    try {
      await remoteDataSource.restockProduct(
        productId: productId,
        quantity: quantity,
        unitCost: unitCost,
        note: note,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> sellProduct({
    required String productId,
    required double quantity,
    required double unitSellingPrice,
    String? note,
  }) async {
    try {
      await remoteDataSource.sellProduct(
        productId: productId,
        quantity: quantity,
        unitSellingPrice: unitSellingPrice,
        note: note,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> archiveProduct(String productId) async {
    try {
      await remoteDataSource.archiveProduct(productId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> restoreProduct(String productId) async {
    try {
      await remoteDataSource.restoreProduct(productId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, bool>> isSkuUnique(
    String shopId,
    String sku, {
    String? excludeId,
  }) async {
    try {
      return Right(
        await remoteDataSource.isSkuUnique(shopId, sku, excludeId: excludeId),
      );
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, String>> generateSku(
    String shopId,
    String? prefix,
  ) async {
    try {
      return Right(await remoteDataSource.generateSku(shopId, prefix));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }
}
