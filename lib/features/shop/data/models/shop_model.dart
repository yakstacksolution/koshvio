import '../../../shop/domain/entities/shop_entity.dart';

class ShopModel extends ShopEntity {
  const ShopModel({
    required super.id,
    super.businessId,
    required super.name,
    required super.category,
    required super.shopType,
    required super.address,
    required super.registrationNumber,
    super.logoUrl,
    required super.userId,
    required super.createdAt,
    super.updatedAt,
  });

  factory ShopModel.fromJson(Map<String, dynamic> json) {
    return ShopModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shopType: json['shop_type'] as String? ?? '',
      address: json['address'] as String? ?? '',
      registrationNumber: json['registration_number'] as String? ?? '',
      logoUrl: json['logo_url'] as String?,
      userId: json['user_id'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'shop_type': shopType,
      'address': address,
      'registration_number': registrationNumber,
      'logo_url': logoUrl,
      'user_id': userId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory ShopModel.fromFirestore(Map<String, dynamic> json, String docId) {
    return ShopModel(
      id: docId,
      businessId: json['business_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shopType: json['shop_type'] as String? ?? '',
      address: json['address'] as String? ?? '',
      registrationNumber: json['registration_number'] as String? ?? '',
      logoUrl: json['logo_url'] as String?,
      userId: json['user_id'] as String? ?? '',
      createdAt: (json['created_at'] as dynamic)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updated_at'] as dynamic)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'business_id': businessId,
      'name': name,
      'category': category,
      'shop_type': shopType,
      'address': address,
      'registration_number': registrationNumber,
      'logo_url': logoUrl,
      'user_id': userId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
