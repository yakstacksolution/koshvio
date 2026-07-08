import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/shop_entity.dart';

abstract class ShopRepository {
  Future<Either<Failure, ShopEntity>> createShop({
    required String name,
    required String category,
    required String shopType,
    required String address,
    required String registrationNumber,
    String? logoUrl,
  });

  Future<Either<Failure, List<ShopEntity>>> getUserShops();

  Future<Either<Failure, ShopEntity>> getShopById(String shopId);

  Future<Either<Failure, void>> updateShop({
    required String shopId,
    required Map<String, dynamic> data,
  });

  Future<Either<Failure, void>> deleteShop(String shopId);

  /// Persists which shop drives the app's data for the current user.
  Future<Either<Failure, void>> setActiveShop(String shopId);

  /// Returns the persisted active shop id, or null if none saved yet.
  Future<Either<Failure, String?>> getActiveShopId();
}
