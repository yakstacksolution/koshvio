import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/member_entity.dart';
import '../models/member_model.dart';

abstract class MemberRemoteDataSource {
  Future<List<MemberModel>> getMembers(String businessId);
  Future<MemberModel> addMemberByEmail({
    required String businessId,
    required String email,
    required MemberRole role,
    required Set<MemberPermission> permissions,
  });
  Future<void> updateMember({
    required String businessId,
    required String uid,
    required MemberRole role,
    required Set<MemberPermission> permissions,
    required bool active,
  });
  Future<void> removeMember({required String businessId, required String uid});
}

class MemberRemoteDataSourceImpl implements MemberRemoteDataSource {
  final FirebaseFirestore firestore;

  MemberRemoteDataSourceImpl({required this.firestore});

  CollectionReference<Map<String, dynamic>> _members(String businessId) =>
      firestore.collection('businesses').doc(businessId).collection('members');

  DocumentReference<Map<String, dynamic>> _userMembership(
    String uid,
    String businessId,
  ) => firestore
      .collection('users')
      .doc(uid)
      .collection('business_memberships')
      .doc(businessId);

  @override
  Future<List<MemberModel>> getMembers(String businessId) async {
    final snap = await _members(businessId).get();
    final members = snap.docs
        .map((d) => MemberModel.fromFirestore(d.data(), d.id))
        .toList();
    // Owner first, then admins, then staff; alphabetical within a role.
    members.sort((a, b) {
      final r = a.role.index.compareTo(b.role.index);
      if (r != 0) return r;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return members;
  }

  @override
  Future<MemberModel> addMemberByEmail({
    required String businessId,
    required String email,
    required MemberRole role,
    required Set<MemberPermission> permissions,
  }) async {
    final normalized = email.trim().toLowerCase();

    // Find the registered user with this email. Prefer the normalized field so
    // the match is case-insensitive; fall back to the raw `email` field for
    // accounts created before `email_lower` was stored.
    var userSnap = await firestore
        .collection('users')
        .where('email_lower', isEqualTo: normalized)
        .limit(1)
        .get();

    if (userSnap.docs.isEmpty) {
      userSnap = await firestore
          .collection('users')
          .where('email', isEqualTo: normalized)
          .limit(1)
          .get();
    }

    if (userSnap.docs.isEmpty) {
      throw Exception(
        'No Koshvio account uses this email. Ask them to sign up first.',
      );
    }

    final userDoc = userSnap.docs.first;
    final uid = userDoc.id;

    // Already a member?
    final existing = await _members(businessId).doc(uid).get();
    if (existing.exists) {
      throw Exception('This person is already a member');
    }

    final data = userDoc.data();
    final model = MemberModel(
      uid: uid,
      name: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? data['displayName'] as String
          : normalized,
      email: normalized,
      photoUrl: data['photoUrl'] as String?,
      role: role,
      permissions: role == MemberRole.staff ? permissions : const {},
      active: true,
    );

    final memberData = {
      ...model.toFirestore(),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };
    final mirrorData = {
      'business_id': businessId,
      'uid': uid,
      'role': model.role.value,
      'permissions': model.permissions.map((p) => p.value).toList(),
      'active': model.active,
      'updated_at': FieldValue.serverTimestamp(),
    };

    final batch = firestore.batch();
    batch.set(_members(businessId).doc(uid), memberData);
    batch.set(_userMembership(uid, businessId), mirrorData);
    await batch.commit();

    return model;
  }

  @override
  Future<void> updateMember({
    required String businessId,
    required String uid,
    required MemberRole role,
    required Set<MemberPermission> permissions,
    required bool active,
  }) async {
    final target = await _members(businessId).doc(uid).get();
    if ((target.data()?['role'] as String?) == 'owner') {
      throw Exception('The owner role cannot be changed');
    }
    final effectivePermissions =
        (role == MemberRole.staff ? permissions : <MemberPermission>{})
            .map((p) => p.value)
            .toList();
    final batch = firestore.batch();
    batch.update(_members(businessId).doc(uid), {
      'role': role.value,
      'permissions': effectivePermissions,
      'active': active,
      'updated_at': FieldValue.serverTimestamp(),
    });
    batch.set(_userMembership(uid, businessId), {
      'business_id': businessId,
      'uid': uid,
      'role': role.value,
      'permissions': effectivePermissions,
      'active': active,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  @override
  Future<void> removeMember({
    required String businessId,
    required String uid,
  }) async {
    final target = await _members(businessId).doc(uid).get();
    if ((target.data()?['role'] as String?) == 'owner') {
      throw Exception('The owner cannot be removed');
    }
    final batch = firestore.batch();
    batch.delete(_members(businessId).doc(uid));
    batch.delete(_userMembership(uid, businessId));
    await batch.commit();
  }
}
