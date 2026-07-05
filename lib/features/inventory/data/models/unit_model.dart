import '../../domain/entities/unit_entity.dart';

class UnitModel extends UnitEntity {
  const UnitModel({
    required super.id,
    required super.businessId,
    required super.shopId,
    required super.name,
    required super.shortName,
    super.isSystem,
    super.active,
  });

  factory UnitModel.fromFirestore(Map<String, dynamic> j, String id) {
    return UnitModel(
      id: id,
      businessId: j['business_id'] as String? ?? '',
      shopId: j['shop_id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      shortName: j['short_name'] as String? ?? '',
      isSystem: j['is_system'] as bool? ?? false,
      active: j['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'business_id': businessId,
      'shop_id': shopId,
      'name': name,
      'short_name': shortName,
      'is_system': isSystem,
      'active': active,
    };
  }
}
