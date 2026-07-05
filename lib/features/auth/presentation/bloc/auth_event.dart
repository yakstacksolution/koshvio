import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {}

class SignInWithEmailRequested extends AuthEvent {
  final String email;
  final String password;
  SignInWithEmailRequested({required this.email, required this.password});

  @override
  List<Object> get props => [email, password];
}

class SignUpWithEmailRequested extends AuthEvent {
  final String email;
  final String password;
  final String fullName;
  final String userType;
  SignUpWithEmailRequested({
    required this.email,
    required this.password,
    required this.fullName,
    this.userType = 'candidate',
  });

  @override
  List<Object> get props => [email, password, fullName, userType];
}

class SignOutRequested extends AuthEvent {}

class PasswordResetRequested extends AuthEvent {
  final String email;
  PasswordResetRequested({required this.email});

  @override
  List<Object> get props => [email];
}
