import '../../domain/entities/category_entity.dart';

class CategoryModel extends CategoryEntity {
  const CategoryModel({
    required super.id,
    required super.businessId,
    required super.shopId,
    required super.name,
    super.active,
    super.productCount,
  });

  factory CategoryModel.fromFirestore(Map<String, dynamic> j, String id) {
    return CategoryModel(
      id: id,
      businessId: j['business_id'] as String? ?? '',
      shopId: j['shop_id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      active: j['active'] as bool? ?? true,
      productCount: (j['product_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'business_id': businessId,
      'shop_id': shopId,
      'name': name,
      'name_lower': name.toLowerCase(),
      'active': active,
      'product_count': productCount,
    };
  }
}
