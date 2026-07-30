import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/shop_entity.dart';
import '../repositories/shop_repository.dart';
import '../../../admin/domain/entities/subscription_plan.dart';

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
      phone: params.phone,
      registrationNumber: params.registrationNumber,
      panVatNumber: params.panVatNumber,
      logoUrl: params.logoUrl,
      registrationProofPath: params.registrationProofPath,
      plan: params.plan,
    );
  }
}

class CreateShopParams {
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String phone;
  final String registrationNumber;
  final String panVatNumber;
  final String? logoUrl;
  final String registrationProofPath;
  final SubscriptionPlan plan;

  CreateShopParams({
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    this.phone = '',
    this.registrationNumber = '',
    this.panVatNumber = '',
    this.logoUrl,
    required this.registrationProofPath,
    required this.plan,
  });
}
