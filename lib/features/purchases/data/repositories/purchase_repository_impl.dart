import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/pagination/paginated.dart';
import '../../domain/entities/purchase_entity.dart';
import '../../domain/repositories/purchase_repository.dart';
import '../datasources/purchase_remote_data_source.dart';

class PurchaseRepositoryImpl implements PurchaseRepository {
  const PurchaseRepositoryImpl(this.remoteDataSource);

  final PurchaseRemoteDataSource remoteDataSource;

  @override
  Future<Either<Failure, PageResult<PurchaseEntity>>> getPurchases(
    String shopId, {
    PageQuery page = const PageQuery(),
  }) async {
    try {
      final result = await remoteDataSource.getPurchases(shopId, page: page);
      return Right(result.map<PurchaseEntity>((m) => m));
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, PurchaseEntity>> createPurchase(
    CreatePurchaseRequest request,
  ) async {
    try {
      return Right(await remoteDataSource.createPurchase(request));
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, PurchaseEntity>> saveDraft(
    CreatePurchaseRequest request,
  ) async {
    try {
      return Right(await remoteDataSource.saveDraft(request));
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> voidPurchase({
    required String purchaseId,
    required String reason,
  }) async {
    try {
      await remoteDataSource.voidPurchase(
        purchaseId: purchaseId,
        reason: reason,
      );
      return const Right(null);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> returnPurchase({
    required String purchaseId,
    required List<PurchaseReturnLine> lines,
    required String reason,
  }) async {
    try {
      await remoteDataSource.returnPurchase(
        purchaseId: purchaseId,
        lines: lines,
        reason: reason,
      );
      return const Right(null);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> recordPayment({
    required String purchaseId,
    required double amount,
    required String method,
  }) async {
    try {
      await remoteDataSource.recordPayment(
        purchaseId: purchaseId,
        amount: amount,
        method: method,
      );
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
