import 'package:equatable/equatable.dart';

import '../../../admin/domain/entities/subscription_plan.dart';
import '../../domain/entities/shop_entity.dart';

abstract class ShopEvent extends Equatable {
  const ShopEvent();

  @override
  List<Object?> get props => [];
}

class CreateShopRequested extends ShopEvent {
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

  const CreateShopRequested({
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

  @override
  List<Object?> get props => [
    name,
    category,
    shopType,
    address,
    phone,
    registrationNumber,
    panVatNumber,
    logoUrl,
    registrationProofPath,
    plan,
  ];
}

class UpdateShopRequested extends ShopEvent {
  final String shopId;
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String phone;
  final String registrationNumber;
  final String panVatNumber;
  final String? logoUrl;

  const UpdateShopRequested({
    required this.shopId,
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    this.phone = '',
    this.registrationNumber = '',
    this.panVatNumber = '',
    this.logoUrl,
  });

  @override
  List<Object?> get props => [
    shopId,
    name,
    category,
    shopType,
    address,
    phone,
    registrationNumber,
    panVatNumber,
    logoUrl,
  ];
}

class RenewSubscriptionRequested extends ShopEvent {
  final ShopEntity shop;
  final String proofPath;
  final SubscriptionPlan plan;

  const RenewSubscriptionRequested({
    required this.shop,
    required this.proofPath,
    required this.plan,
  });

  @override
  List<Object?> get props => [shop, proofPath, plan];
}

class LoadUserShopsRequested extends ShopEvent {
  const LoadUserShopsRequested();
}

class SelectShopRequested extends ShopEvent {
  final String shopId;

  const SelectShopRequested(this.shopId);

  @override
  List<Object?> get props => [shopId];
}

class ShopsReset extends ShopEvent {
  const ShopsReset();
}
