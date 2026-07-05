import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/usecases/update_profile.dart';

// ── Events ─────────────────────────────────────────────────────────────

abstract class ProfileEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class ProfileSaveRequested extends ProfileEvent {
  final String fullName;
  final String email;
  final String? phone;
  final String? gender;
  final String? address;
  final String? photoPath;

  ProfileSaveRequested({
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

// ── States ─────────────────────────────────────────────────────────────

abstract class ProfileState extends Equatable {
  @override
  List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {}

class ProfileSaving extends ProfileState {}

class ProfileSaved extends ProfileState {
  final UserEntity user;

  /// True when the email was changed and Firebase sent a verification link —
  /// the account email only updates after the user confirms it.
  final bool emailVerificationSent;

  ProfileSaved(this.user, {required this.emailVerificationSent});

  @override
  List<Object?> get props => [user, emailVerificationSent];
}

class ProfileSaveError extends ProfileState {
  final String message;
  ProfileSaveError(this.message);

  @override
  List<Object> get props => [message];
}

// ── Bloc ───────────────────────────────────────────────────────────────

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final UpdateProfile updateProfile;

  ProfileBloc({required this.updateProfile}) : super(ProfileInitial()) {
    on<ProfileSaveRequested>(_onSave);
  }

  Future<void> _onSave(
    ProfileSaveRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(ProfileSaving());
    final result = await updateProfile(
      UpdateProfileParams(
        fullName: event.fullName,
        email: event.email,
        phone: event.phone,
        gender: event.gender,
        address: event.address,
        photoPath: event.photoPath,
      ),
    );
    result.fold(
      (failure) => emit(ProfileSaveError(failure.message)),
      (user) => emit(
        ProfileSaved(
          user,
          // The Auth email stays unchanged until the verification link is
          // opened, so a mismatch means a link was sent.
          emailVerificationSent: user.email != event.email,
        ),
      ),
    );
  }
}
