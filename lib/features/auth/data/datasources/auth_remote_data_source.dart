import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/cloudinary_service.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel> signInWithEmail(String email, String password);
  Future<UserModel> signUpWithEmail(
    String email,
    String password,
    String fullName,
    String userType,
  );
  Future<void> signOut();
  Future<UserModel?> getCurrentUser();
  Future<void> sendPasswordResetEmail(String email);
  Future<UserModel> updateProfile({
    required String fullName,
    required String email,
    String? phone,
    String? gender,
    String? address,
    String? photoPath,
  });
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final CloudinaryService _cloudinary;

  AuthRemoteDataSourceImpl({
    required this._auth,
    required this._firestore,
    required this._cloudinary,
  });

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection(AppConstants.usersCollection).doc(uid);

  bool _isRemoteUrl(String value) {
    final String path = value.trim().toLowerCase();
    return path.startsWith('http://') || path.startsWith('https://');
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _composeUser(credential.user!);
  }

  @override
  Future<UserModel> signUpWithEmail(
    String email,
    String password,
    String fullName,
    String userType,
  ) async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _auth.currentUser!.updateDisplayName(fullName);
    await _auth.currentUser!.reload();
    return _composeUser(_auth.currentUser!, extra: {'userType': userType});
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<UserModel?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _composeUser(user);
  }

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    required String email,
    String? phone,
    String? gender,
    String? address,
    String? photoPath,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'You are signed out. Please sign in again.',
      );
    }

    if (fullName.isNotEmpty && fullName != user.displayName) {
      await user.updateDisplayName(fullName);
    }

    // Firebase requires the new address to be verified before it becomes the
    // account email; the Auth email stays unchanged until the user confirms.
    if (email.isNotEmpty && email != user.email) {
      await user.verifyBeforeUpdateEmail(email);
    }

    await user.reload();

    // Unlike the routine sync, a profile edit must fail loudly on rules
    // errors, so this write is not wrapped.
    final Map<String, dynamic> profileData = {
      'displayName': fullName,
      if (phone != null) 'phone': phone,
      if (gender != null) 'gender': gender,
      if (address != null) 'address': address,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _userDoc(user.uid).set(profileData, SetOptions(merge: true));

    // The photo uploads last so an upload failure never discards the field
    // changes that were already saved above.
    if (photoPath != null) {
      if (_isRemoteUrl(photoPath)) {
        await user.updatePhotoURL(photoPath);
        await _userDoc(
          user.uid,
        ).set({'photoUrl': photoPath}, SetOptions(merge: true));
      } else {
        try {
          final upload = await _cloudinary.uploadImage(
            photoPath,
            folder: 'profile_images',
            fileName: '${user.uid}.jpg',
          );
          await user.updatePhotoURL(upload.secureUrl);
          await _userDoc(user.uid).set({
            'photoUrl': upload.secureUrl,
            'photoPublicId': upload.publicId,
          }, SetOptions(merge: true));
        } on CloudinaryException {
          throw FirebaseException(
            plugin: 'cloudinary',
            code: 'photo-upload-failed',
            message:
                'Your details were saved, but the photo could not be uploaded. '
                'Please try again later.',
          );
        }
      }
    }

    return _composeUser(_auth.currentUser!);
  }

  /// Syncs the auth-derived fields into Firestore, then returns the user
  /// enriched with profile-only fields (gender, address, userType).
  Future<UserModel> _composeUser(
    User fbUser, {
    Map<String, dynamic> extra = const {},
  }) async {
    final base = UserModel.fromFirebaseUser(fbUser);
    await _upsertUser(base, extra: extra);
    try {
      final doc = await _userDoc(fbUser.uid).get();
      return UserModel.fromFirebaseUserAndDoc(fbUser, doc.data());
    } on FirebaseException {
      // Rules may block reads; authentication still succeeds with auth-only
      // data.
      return base;
    }
  }

  /// Best-effort profile sync. A failure here (e.g. Firestore rules) must not
  /// fail the auth flow — the account already exists in Firebase Auth, and the
  /// merge-upsert will retry on the next sign-in / auth check.
  Future<void> _upsertUser(
    UserModel user, {
    Map<String, dynamic> extra = const {},
  }) async {
    try {
      await _userDoc(user.uid).set({
        ...user.toMap(),
        ...extra,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException {
      // Swallow: profile document sync is not critical to authentication.
    }
  }
}
