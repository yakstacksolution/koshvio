import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/media_repository.dart';

class DeleteMedia extends UseCase<void, DeleteMediaParams> {
  final MediaRepository repository;
  DeleteMedia(this.repository);

  @override
  Future<Either<Failure, void>> call(DeleteMediaParams params) {
    return repository.deleteMedia(params.id);
  }
}

class DeleteMediaParams extends Equatable {
  final String id;
  const DeleteMediaParams(this.id);

  @override
  List<Object> get props => [id];
}
