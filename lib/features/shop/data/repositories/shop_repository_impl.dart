import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/shop_repository.dart';
import '../datasources/shop_remote_data_source.dart';
import '../../../admin/domain/entities/subscription_plan.dart';

class ShopRepositoryImpl implements ShopRepository {
  final ShopRemoteDataSource remoteDataSource;

  ShopRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, ShopEntity>> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    String phone = '',
    String registrationNumber = '',
    String panVatNumber = '',
    String? logoUrl,
    required String registrationProofPath,
    required SubscriptionPlan plan,
  }) async {
    try {
      final shop = await remoteDataSource.createShop(
        name: name,
        category: category,
        shopType: shopType,
        address: address,
        phone: phone,
        registrationNumber: registrationNumber,
        panVatNumber: panVatNumber,
        logoUrl: logoUrl,
        registrationProofPath: registrationProofPath,
        plan: plan,
      );
      return Right(shop);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, List<SubscriptionPlan>>> getRegistrationPlans() async {
    try {
      return Right(await remoteDataSource.getRegistrationPlans());
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, ShopRegistrationConfig>>
  getRegistrationConfig() async {
    try {
      return Right(await remoteDataSource.getRegistrationConfig());
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, void>> submitSubscriptionRenewal({
    required ShopEntity shop,
    required String proofPath,
    required SubscriptionPlan plan,
  }) async {
    try {
      await remoteDataSource.submitSubscriptionRenewal(
        shop: shop,
        proofPath: proofPath,
        plan: plan,
      );
      return const Right(null);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, List<ShopEntity>>> getUserShops() async {
    try {
      final shops = await remoteDataSource.getUserShops();
      return Right(shops);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, ShopEntity>> getShopById(String shopId) async {
    try {
      final shop = await remoteDataSource.getShopById(shopId);
      return Right(shop);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, void>> updateShop({
    required String shopId,
    required Map<String, dynamic> data,
  }) async {
    try {
      await remoteDataSource.updateShop(shopId: shopId, data: data);
      return const Right(null);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, void>> deleteShop(String shopId) async {
    try {
      await remoteDataSource.deleteShop(shopId);
      return const Right(null);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, void>> setActiveShop(String shopId) async {
    try {
      await remoteDataSource.setActiveShop(shopId);
      return const Right(null);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }

  @override
  Future<Either<Failure, String?>> getActiveShopId() async {
    try {
      final shopId = await remoteDataSource.getActiveShopId();
      return Right(shopId);
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      return Left(ServerFailure(message));
    }
  }
}
