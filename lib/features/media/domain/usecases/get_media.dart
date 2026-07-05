import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/media_entity.dart';
import '../repositories/media_repository.dart';

class GetMedia extends UseCase<List<MediaEntity>, NoParams> {
  final MediaRepository repository;
  GetMedia(this.repository);

  @override
  Future<Either<Failure, List<MediaEntity>>> call(NoParams params) {
    return repository.getMedia();
  }
}
