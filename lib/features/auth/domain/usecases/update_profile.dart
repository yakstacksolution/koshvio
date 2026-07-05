import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

class UpdateProfile extends UseCase<UserEntity, UpdateProfileParams> {
  final AuthRepository repository;
  UpdateProfile(this.repository);

  @override
  Future<Either<Failure, UserEntity>> call(UpdateProfileParams params) {
    return repository.updateProfile(
      fullName: params.fullName,
      email: params.email,
      phone: params.phone,
      gender: params.gender,
      address: params.address,
      photoPath: params.photoPath,
    );
  }
}

class UpdateProfileParams extends Equatable {
  final String fullName;
  final String email;
  final String? phone;
  final String? gender;
  final String? address;

  /// Local file path of a newly picked profile picture, if any.
  final String? photoPath;

  const UpdateProfileParams({
    required this.fullName,
    required this.email,
    this.phone,
    this.gender,
    this.address,
    this.photoPath,
  });

  @override
  List<Object?> get props => [
    fullName,
    email,
    phone,
    gender,
    address,
    photoPath,
  ];
}
