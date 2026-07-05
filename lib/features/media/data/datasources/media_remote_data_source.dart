import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/cloudinary_service.dart';
import '../models/media_model.dart';

abstract class MediaRemoteDataSource {
  Future<List<MediaModel>> getMedia();
  Future<List<MediaModel>> uploadMedia(List<String> filePaths);
  Future<void> deleteMedia(String id);
}

class MediaRemoteDataSourceImpl implements MediaRemoteDataSource {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final CloudinaryService _cloudinary;

  MediaRemoteDataSourceImpl({
    required this._auth,
    required this._firestore,
    required this._cloudinary,
  });

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'You are signed out. Please sign in again.',
      );
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _mediaCollection => _firestore
      .collection(AppConstants.usersCollection)
      .doc(_uid)
      .collection(AppConstants.mediaCollection);

  @override
  Future<List<MediaModel>> getMedia() async {
    final snapshot = await _mediaCollection
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs.map(MediaModel.fromDoc).toList();
  }

  @override
  Future<List<MediaModel>> uploadMedia(List<String> filePaths) async {
    final created = <MediaModel>[];
    for (final path in filePaths) {
      final fileName = path.split('/').last;
      final upload = await _cloudinary.uploadImage(
        path,
        folder: 'media/$_uid',
        fileName: fileName,
      );
      final model = MediaModel(
        id: '',
        name: fileName,
        url: upload.secureUrl,
        publicId: upload.publicId,
      );
      final doc = await _mediaCollection.add(model.toMap());
      created.add(
        MediaModel(
          id: doc.id,
          name: model.name,
          url: model.url,
          publicId: model.publicId,
          createdAt: DateTime.now(),
        ),
      );
    }
    return created;
  }

  @override
  Future<void> deleteMedia(String id) => _mediaCollection.doc(id).delete();
}
