import '../../../shop/domain/entities/shop_entity.dart';
import '../../../admin/domain/entities/subscription.dart';
import '../../../members/domain/entities/member_entity.dart';

DateTime? _toDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  try {
    final date = (value as dynamic).toDate();
    return date is DateTime ? date : null;
  } catch (_) {
    return null;
  }
}

Map<String, dynamic>? _toStringMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, value) => MapEntry('$key', value));
  return null;
}

String _normalizeShopStatus(dynamic value) {
  final status = value?.toString().trim().toLowerCase();
  return switch (status) {
    'approved' || 'active' || 'verified' => 'approved',
    'blocked' || 'rejected' => 'blocked',
    'suspended' => 'suspended',
    'pending' || 'waiting' || 'under_review' => 'pending',
    _ => 'pending',
  };
}

class ShopModel extends ShopEntity {
  const ShopModel({
    required super.id,
    super.businessId,
    required super.name,
    required super.category,
    required super.shopType,
    required super.address,
    super.phone,
    super.registrationNumber,
    super.panVatNumber,
    super.logoUrl,
    required super.userId,
    required super.createdAt,
    super.updatedAt,
    super.status,
    super.statusReason,
    super.registrationProofUrl,
    super.subscription,
    super.memberRole,
    super.memberPermissions,
    super.memberActive,
  });

  factory ShopModel.fromJson(Map<String, dynamic> json) {
    return ShopModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shopType: json['shop_type'] as String? ?? '',
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      registrationNumber: json['registration_number'] as String? ?? '',
      panVatNumber: json['pan_vat_number'] as String? ?? '',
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
      'phone': phone,
      'registration_number': registrationNumber,
      'pan_vat_number': panVatNumber,
      'logo_url': logoUrl,
      'user_id': userId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory ShopModel.fromFirestore(
    Map<String, dynamic> json,
    String docId, {
    Map<String, dynamic>? business,
    Map<String, dynamic>? member,
  }) {
    final subscription = _toStringMap(business?['subscription']);
    final permissions = (member?['permissions'] as List<dynamic>? ?? [])
        .whereType<String>()
        .map(MemberPermissionX.fromValue)
        .whereType<MemberPermission>()
        .toSet();
    return ShopModel(
      id: docId,
      businessId: json['business_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      shopType: json['shop_type'] as String? ?? '',
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      registrationNumber: json['registration_number'] as String? ?? '',
      panVatNumber: json['pan_vat_number'] as String? ?? '',
      logoUrl: json['logo_url'] as String?,
      userId: json['user_id'] as String? ?? '',
      createdAt: _toDate(json['created_at']) ?? DateTime.now(),
      updatedAt: _toDate(json['updated_at']),
      status: _normalizeShopStatus(json['status']),
      statusReason: json['status_reason'] as String?,
      registrationProofUrl: json['registration_proof_url'] as String?,
      subscription: BusinessSubscription(
        planId: subscription?['plan_id'] as String?,
        planLabel: subscription?['plan_label'] as String?,
        startsAt: _toDate(subscription?['starts_at']),
        expiresAt: _toDate(subscription?['expires_at']),
        status: BusinessSubscription.statusFromString(
          subscription?['status'] as String?,
        ),
        lastPaymentId: subscription?['last_payment_id'] as String?,
      ),
      memberRole: MemberRoleX.fromValue(member?['role'] as String?),
      memberPermissions: permissions,
      memberActive: member?['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'business_id': businessId,
      'name': name,
      'category': category,
      'shop_type': shopType,
      'address': address,
      'phone': phone,
      'registration_number': registrationNumber,
      'pan_vat_number': panVatNumber,
      'logo_url': logoUrl,
      'user_id': userId,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'status': status,
      'status_reason': statusReason,
      'registration_proof_url': registrationProofUrl,
    };
  }
}
