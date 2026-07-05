import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/media_entity.dart';

abstract class MediaRepository {
  Future<Either<Failure, List<MediaEntity>>> getMedia();
  Future<Either<Failure, List<MediaEntity>>> uploadMedia(
    List<String> filePaths,
  );
  Future<Either<Failure, void>> deleteMedia(String id);
}
