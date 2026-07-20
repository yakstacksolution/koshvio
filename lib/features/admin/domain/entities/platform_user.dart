import 'package:equatable/equatable.dart';

/// A user record as listed in the admin User Management module.
class PlatformUser extends Equatable {
  const PlatformUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.phone,
    this.photoUrl,
    this.role = 'user',
    this.shopCount = 0,
    this.createdAt,
  });

  final String uid;
  final String email;
  final String? displayName;
  final String? phone;
  final String? photoUrl;
  final String role;
  final int shopCount;
  final DateTime? createdAt;

  bool get isSuperAdmin => role == 'super_admin';

  @override
  List<Object?> get props => [
    uid,
    email,
    displayName,
    phone,
    photoUrl,
    role,
    shopCount,
    createdAt,
  ];
}
