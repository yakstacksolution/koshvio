import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/app_constants.dart';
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
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRemoteDataSourceImpl({required this._auth, required this._firestore});

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = UserModel.fromFirebaseUser(credential.user!);
    await _upsertUser(user);
    return user;
  }

  @override
  Future<UserModel> signUpWithEmail(
    String email,
    String password,
    String fullName,
    String userType,
  ) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await credential.user!.updateDisplayName(fullName);
    await credential.user!.reload();
    final user = UserModel.fromFirebaseUser(_auth.currentUser!);
    await _upsertUser(user, extra: {'userType': userType});
    return user;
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
    final model = UserModel.fromFirebaseUser(user);
    await _upsertUser(model);
    return model;
  }

  /// Best-effort profile sync. A failure here (e.g. Firestore rules) must not
  /// fail the auth flow — the account already exists in Firebase Auth, and the
  /// merge-upsert will retry on the next sign-in / auth check.
  Future<void> _upsertUser(
    UserModel user, {
    Map<String, dynamic> extra = const {},
  }) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(user.uid)
          .set({
            ...user.toMap(),
            ...extra,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } on FirebaseException {
      // Swallow: profile document sync is not critical to authentication.
    }
  }
}
