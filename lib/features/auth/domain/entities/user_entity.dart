import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;
  final String? phone;
  final String? gender;
  final String? address;
  final String? userType;

  /// Platform role. `'super_admin'` unlocks the admin panel; anything else
  /// (including a missing value) is treated as a regular business user.
  final String role;

  const UserEntity({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
    this.phone,
    this.gender,
    this.address,
    this.userType,
    this.role = 'user',
  });

  bool get isSuperAdmin => role == 'super_admin';

  @override
  List<Object?> get props => [
    uid,
    email,
    displayName,
    photoUrl,
    phone,
    gender,
    address,
    userType,
    role,
  ];
}
