import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

class SignUpWithEmail extends UseCase<UserEntity, SignUpParams> {
  final AuthRepository repository;
  SignUpWithEmail(this.repository);

  @override
  Future<Either<Failure, UserEntity>> call(SignUpParams params) {
    return repository.signUpWithEmail(
      params.email,
      params.password,
      params.fullName,
      params.userType,
    );
  }
}

class SignUpParams extends Equatable {
  final String email;
  final String password;
  final String fullName;
  final String userType;
  const SignUpParams({
    required this.email,
    required this.password,
    required this.fullName,
    this.userType = 'candidate',
  });

  @override
  List<Object> get props => [email, password, fullName, userType];
}
