import 'package:equatable/equatable.dart';

import 'subscription.dart';

enum ShopAccessStatus { pending, active, blocked, suspended }

ShopAccessStatus shopAccessStatusFromString(String? value) => switch (value) {
  'pending' => ShopAccessStatus.pending,
  'approved' => ShopAccessStatus.active,
  'active' => ShopAccessStatus.active,
  'blocked' => ShopAccessStatus.blocked,
  'suspended' => ShopAccessStatus.suspended,
  _ => ShopAccessStatus.pending,
};

extension ShopAccessStatusX on ShopAccessStatus {
  String get wire => switch (this) {
    ShopAccessStatus.pending => 'pending',
    ShopAccessStatus.active => 'approved',
    ShopAccessStatus.blocked => 'blocked',
    ShopAccessStatus.suspended => 'suspended',
  };

  String get label => switch (this) {
    ShopAccessStatus.pending => 'Pending',
    ShopAccessStatus.active => 'Approved',
    ShopAccessStatus.blocked => 'Blocked',
    ShopAccessStatus.suspended => 'Suspended',
  };
}

/// A shop as seen by the super admin — enriched with owner, business and
/// subscription context gathered across collections.
class AdminShop extends Equatable {
  const AdminShop({
    required this.id,
    required this.businessId,
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.ownerId,
    this.ownerName,
    this.ownerEmail,
    this.ownerPhone,
    this.logoUrl,
    this.registrationProofUrl,
    required this.status,
    this.statusReason,
    required this.createdAt,
    this.subscription = const BusinessSubscription(),
  });

  final String id;
  final String businessId;
  final String name;
  final String category;
  final String shopType;
  final String address;
  final String ownerId;
  final String? ownerName;
  final String? ownerEmail;
  final String? ownerPhone;
  final String? logoUrl;
  final String? registrationProofUrl;
  final ShopAccessStatus status;
  final String? statusReason;
  final DateTime createdAt;
  final BusinessSubscription subscription;

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    category,
    shopType,
    address,
    ownerId,
    ownerName,
    ownerEmail,
    ownerPhone,
    logoUrl,
    registrationProofUrl,
    status,
    statusReason,
    createdAt,
    subscription,
  ];
}
