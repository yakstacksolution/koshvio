import '../../domain/entities/member_entity.dart';

class MemberModel extends MemberEntity {
  const MemberModel({
    required super.uid,
    required super.name,
    required super.email,
    super.photoUrl,
    required super.role,
    super.permissions,
    super.active,
  });

  factory MemberModel.fromFirestore(Map<String, dynamic> j, String id) {
    final perms = (j['permissions'] as List<dynamic>? ?? [])
        .map((e) => MemberPermissionX.fromValue(e as String))
        .whereType<MemberPermission>()
        .toSet();
    return MemberModel(
      uid: id,
      name: j['name'] as String? ?? '',
      email: j['email'] as String? ?? '',
      photoUrl: j['photo_url'] as String?,
      role: MemberRoleX.fromValue(j['role'] as String?),
      permissions: perms,
      active: j['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'photo_url': photoUrl,
      'role': role.value,
      'permissions': permissions.map((p) => p.value).toList(),
      'active': active,
    };
  }
}
