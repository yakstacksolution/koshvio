import 'package:equatable/equatable.dart';

import '../../../admin/domain/entities/subscription.dart';
import '../../../members/domain/entities/member_entity.dart';

class ShopEntity extends Equatable {
  final String id;
  final String businessId;
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String phone;
  final String registrationNumber;
  final String? panVatNumber;
  final String? logoUrl;
  final String userId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  /// Platform access status set by the super admin: `pending`, `approved`,
  /// `blocked` or `suspended`. Legacy `active` values are treated as approved.
  final String status;
  final String? statusReason;
  final String? registrationProofUrl;
  final BusinessSubscription subscription;
  final MemberRole memberRole;
  final Set<MemberPermission> memberPermissions;
  final bool memberActive;

  const ShopEntity({
    required this.id,
    this.businessId = '',
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    this.phone = '',
    this.registrationNumber = '',
    this.panVatNumber,
    this.logoUrl,
    required this.userId,
    required this.createdAt,
    this.updatedAt,
    this.status = 'pending',
    this.statusReason,
    this.registrationProofUrl,
    this.subscription = const BusinessSubscription(),
    this.memberRole = MemberRole.owner,
    this.memberPermissions = const {},
    this.memberActive = true,
  });

  bool get isActive => status == 'approved' || status == 'active';
  bool get hasUsableSubscription {
    final effective = subscription.effectiveStatus(DateTime.now());
    return effective == SubscriptionStatus.active ||
        effective == SubscriptionStatus.none;
  }

  bool get canUseBusinessFeatures => isActive && hasUsableSubscription;
  bool get isOwnerOrAdmin =>
      memberRole == MemberRole.owner || memberRole == MemberRole.admin;
  Set<MemberPermission> get effectivePermissions =>
      isOwnerOrAdmin ? MemberPermission.values.toSet() : memberPermissions;
  bool can(MemberPermission permission) =>
      memberActive && effectivePermissions.contains(permission);

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    category,
    shopType,
    address,
    phone,
    registrationNumber,
    panVatNumber,
    logoUrl,
    userId,
    createdAt,
    updatedAt,
    status,
    statusReason,
    registrationProofUrl,
    subscription,
    memberRole,
    memberPermissions,
    memberActive,
  ];
}

class ShopRegistrationConfig extends Equatable {
  const ShopRegistrationConfig({this.qrUrl, this.instructions});

  final String? qrUrl;
  final String? instructions;

  bool get isConfigured => qrUrl != null && qrUrl!.trim().isNotEmpty;

  @override
  List<Object?> get props => [qrUrl, instructions];
}
