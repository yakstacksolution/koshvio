import 'package:firebase_auth/firebase_auth.dart' as fb;
import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  const UserModel({
    required super.uid,
    required super.email,
    super.displayName,
    super.photoUrl,
    super.phone,
    super.gender,
    super.address,
    super.userType,
    super.role,
  });

  factory UserModel.fromFirebaseUser(fb.User user) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      photoUrl: user.photoURL,
    );
  }

  /// Builds the user from the Firebase Auth record, enriched with the
  /// profile-only fields (gender, address, userType) stored in Firestore.
  factory UserModel.fromFirebaseUserAndDoc(
    fb.User user,
    Map<String, dynamic>? doc,
  ) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? (doc?['email'] as String? ?? ''),
      displayName: user.displayName ?? doc?['displayName'] as String?,
      photoUrl: user.photoURL ?? doc?['photoUrl'] as String?,
      phone: doc?['phone'] as String? ?? user.phoneNumber,
      gender: doc?['gender'] as String?,
      address: doc?['address'] as String?,
      userType: doc?['userType'] as String?,
      role: doc?['role'] as String? ?? 'user',
    );
  }

  /// Auth-derived fields only. Profile-only fields (gender, address,
  /// userType) are written separately so a routine sync never wipes them.
  Map<String, dynamic> toMap() => {
    'uid': uid,
    'email': email,
    // Normalized copy so adding a member by email is case-insensitive
    // regardless of how the account was originally registered.
    'email_lower': email.trim().toLowerCase(),
    'displayName': displayName,
    'photoUrl': photoUrl,
  };
}
