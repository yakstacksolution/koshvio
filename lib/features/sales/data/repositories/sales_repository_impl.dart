import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../../domain/entities/sale_entity.dart';
import '../../domain/repositories/sales_repository.dart';
import '../datasources/sales_remote_data_source.dart';

class SalesRepositoryImpl implements SalesRepository {
  const SalesRepositoryImpl(this.remoteDataSource);

  final SalesRemoteDataSource remoteDataSource;

  @override
  Future<Either<Failure, PageResult<SaleEntity>>> getSales(
    String shopId, {
    PageQuery page = const PageQuery(),
  }) async {
    try {
      final result = await remoteDataSource.getSales(shopId, page: page);
      return Right(result.map<SaleEntity>((m) => m));
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, SaleEntity>> createSale(
    CreateSaleRequest request,
  ) async {
    try {
      return Right(await remoteDataSource.createSale(request));
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> recordPayment({
    required String saleId,
    required double amount,
    required String method,
  }) async {
    try {
      await remoteDataSource.recordPayment(
        saleId: saleId,
        amount: amount,
        method: method,
      );
      return const Right(null);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> voidSale(String saleId) async {
    try {
      await remoteDataSource.voidSale(saleId);
      return const Right(null);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  String _message(Object error) {
    return error.toString().replaceFirst(
      RegExp(r'^(Exception|Bad state|Invalid argument\(s\)):\s*'),
      '',
    );
  }
}
