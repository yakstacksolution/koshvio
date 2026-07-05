import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/media_entity.dart';
import '../repositories/media_repository.dart';

class UploadMedia extends UseCase<List<MediaEntity>, UploadMediaParams> {
  final MediaRepository repository;
  UploadMedia(this.repository);

  @override
  Future<Either<Failure, List<MediaEntity>>> call(UploadMediaParams params) {
    return repository.uploadMedia(params.filePaths);
  }
}

class UploadMediaParams extends Equatable {
  final List<String> filePaths;
  const UploadMediaParams(this.filePaths);

  @override
  List<Object> get props => [filePaths];
}
