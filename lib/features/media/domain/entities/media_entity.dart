import 'package:equatable/equatable.dart';

class MediaEntity extends Equatable {
  /// Firestore document id.
  final String id;
  final String name;
  final String url;

  /// Cloudinary public id — needed to manage the asset later.
  final String publicId;
  final DateTime? createdAt;

  const MediaEntity({
    required this.id,
    required this.name,
    required this.url,
    required this.publicId,
    this.createdAt,
  });

  @override
  List<Object?> get props => [id, name, url, publicId, createdAt];
}
