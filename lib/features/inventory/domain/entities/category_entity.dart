import 'package:equatable/equatable.dart';

class CategoryEntity extends Equatable {
  final String id;
  final String businessId;
  final String shopId;
  final String name;
  final bool active;
  final int productCount;

  const CategoryEntity({
    required this.id,
    required this.businessId,
    required this.shopId,
    required this.name,
    this.active = true,
    this.productCount = 0,
  });

  @override
  List<Object?> get props => [
    id,
    businessId,
    shopId,
    name,
    active,
    productCount,
  ];
}
