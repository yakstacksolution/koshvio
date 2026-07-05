import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/cloudinary_service.dart';
import '../../../../core/utils/error_messages.dart';
import '../../domain/entities/media_entity.dart';
import '../../domain/repositories/media_repository.dart';
import '../datasources/media_remote_data_source.dart';

class MediaRepositoryImpl implements MediaRepository {
  final MediaRemoteDataSource remoteDataSource;

  MediaRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, List<MediaEntity>>> getMedia() async {
    try {
      final items = await remoteDataSource.getMedia();
      return Right(items);
    } on FirebaseAuthException catch (e) {
      return Left(AuthFailure(friendlyErrorMessage(e)));
    } catch (e) {
      return Left(ServerFailure(friendlyErrorMessage(e)));
    }
  }

  @override
  Future<Either<Failure, List<MediaEntity>>> uploadMedia(
    List<String> filePaths,
  ) async {
    try {
      final items = await remoteDataSource.uploadMedia(filePaths);
      return Right(items);
    } on CloudinaryException {
      return const Left(
        ServerFailure('Could not upload media. Please try again.'),
      );
    } on FirebaseAuthException catch (e) {
      return Left(AuthFailure(friendlyErrorMessage(e)));
    } catch (e) {
      return Left(ServerFailure(friendlyErrorMessage(e)));
    }
  }

  @override
  Future<Either<Failure, void>> deleteMedia(String id) async {
    try {
      await remoteDataSource.deleteMedia(id);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(friendlyErrorMessage(e)));
    }
  }
}
