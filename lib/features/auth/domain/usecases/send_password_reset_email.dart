import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/auth_repository.dart';

class SendPasswordResetEmail extends UseCase<void, PasswordResetParams> {
  final AuthRepository repository;
  SendPasswordResetEmail(this.repository);

  @override
  Future<Either<Failure, void>> call(PasswordResetParams params) {
    return repository.sendPasswordResetEmail(params.email);
  }
}

class PasswordResetParams extends Equatable {
  final String email;
  const PasswordResetParams({required this.email});

  @override
  List<Object> get props => [email];
}
