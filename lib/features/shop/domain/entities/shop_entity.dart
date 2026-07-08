import 'package:equatable/equatable.dart';

class ShopEntity extends Equatable {
  final String id;
  final String businessId;
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String registrationNumber;
  final String? logoUrl;
  final String userId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const ShopEntity({
    required this.id,
    this.businessId = '',
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.registrationNumber,
    this.logoUrl,
    required this.userId,
    required this.createdAt,
    this.updatedAt,
  });

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    category,
    shopType,
    address,
    registrationNumber,
    logoUrl,
    userId,
    createdAt,
    updatedAt,
  ];
}
