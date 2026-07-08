import 'package:equatable/equatable.dart';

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
  final String registrationNumber;
  final String? logoUrl;

  const CreateShopRequested({
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.registrationNumber,
    this.logoUrl,
  });

  @override
  List<Object?> get props => [
    name,
    category,
    shopType,
    address,
    registrationNumber,
    logoUrl,
  ];
}

class UpdateShopRequested extends ShopEvent {
  final String shopId;
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String registrationNumber;
  final String? logoUrl;

  const UpdateShopRequested({
    required this.shopId,
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.registrationNumber,
    this.logoUrl,
  });

  @override
  List<Object?> get props => [
    shopId,
    name,
    category,
    shopType,
    address,
    registrationNumber,
    logoUrl,
  ];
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
