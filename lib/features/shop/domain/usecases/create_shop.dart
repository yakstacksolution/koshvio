import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/shop_entity.dart';
import '../repositories/shop_repository.dart';

class CreateShop implements UseCase<ShopEntity, CreateShopParams> {
  final ShopRepository repository;

  CreateShop(this.repository);

  @override
  Future<Either<Failure, ShopEntity>> call(CreateShopParams params) async {
    return repository.createShop(
      name: params.name,
      category: params.category,
      shopType: params.shopType,
      address: params.address,
      registrationNumber: params.registrationNumber,
      logoUrl: params.logoUrl,
    );
  }
}

class CreateShopParams {
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String registrationNumber;
  final String? logoUrl;

  CreateShopParams({
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.registrationNumber,
    this.logoUrl,
  });
}
