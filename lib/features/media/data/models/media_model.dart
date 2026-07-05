import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/media_entity.dart';

class MediaModel extends MediaEntity {
  const MediaModel({
    required super.id,
    required super.name,
    required super.url,
    required super.publicId,
    super.createdAt,
  });

  factory MediaModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return MediaModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      url: data['url'] as String? ?? '',
      publicId: data['publicId'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'url': url,
    'publicId': publicId,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
