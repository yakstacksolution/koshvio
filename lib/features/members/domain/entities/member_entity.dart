import 'package:equatable/equatable.dart';

enum MemberRole { owner, admin, staff }

extension MemberRoleX on MemberRole {
  String get value => name;

  String get label {
    switch (this) {
      case MemberRole.owner:
        return 'Owner';
      case MemberRole.admin:
        return 'Admin';
      case MemberRole.staff:
        return 'Staff';
    }
  }

  static MemberRole fromValue(String? value) {
    return MemberRole.values.firstWhere(
      (r) => r.name == value,
      orElse: () => MemberRole.staff,
    );
  }
}

/// Granular capabilities. Owners and admins implicitly hold all of them;
/// only staff members carry an explicit subset.
enum MemberPermission {
  manageProducts,
  manageCategories,
  stockIn,
  stockOut,
  adjustStock,
  viewReports,
}

extension MemberPermissionX on MemberPermission {
  String get value => name;

  String get label {
    switch (this) {
      case MemberPermission.manageProducts:
        return 'Manage products';
      case MemberPermission.manageCategories:
        return 'Manage categories & units';
      case MemberPermission.stockIn:
        return 'Stock in';
      case MemberPermission.stockOut:
        return 'Stock out';
      case MemberPermission.adjustStock:
        return 'Adjust stock';
      case MemberPermission.viewReports:
        return 'View reports';
    }
  }

  static MemberPermission? fromValue(String value) {
    for (final p in MemberPermission.values) {
      if (p.name == value) return p;
    }
    return null;
  }
}

class MemberEntity extends Equatable {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final MemberRole role;
  final Set<MemberPermission> permissions;
  final bool active;

  const MemberEntity({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    required this.role,
    this.permissions = const {},
    this.active = true,
  });

  bool get isPrivileged => role == MemberRole.owner || role == MemberRole.admin;

  /// Owners/admins can do everything; staff only what they were granted.
  Set<MemberPermission> get effectivePermissions =>
      isPrivileged ? MemberPermission.values.toSet() : permissions;

  bool can(MemberPermission permission) =>
      effectivePermissions.contains(permission);

  @override
  List<Object?> get props => [
    uid,
    name,
    email,
    photoUrl,
    role,
    permissions,
    active,
  ];
}
