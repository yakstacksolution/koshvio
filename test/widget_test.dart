// Widget test for the splash → login flow.
//
// Uses a fake AuthRepository so no Firebase initialization is required.

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kosh_vio/core/errors/failures.dart';
import 'package:kosh_vio/core/theme/koshvio_theme.dart';
import 'package:kosh_vio/core/utils/app_utils.dart';
import 'package:kosh_vio/features/auth/domain/entities/user_entity.dart';
import 'package:kosh_vio/features/auth/domain/repositories/auth_repository.dart';
import 'package:kosh_vio/features/auth/domain/usecases/get_current_user.dart';
import 'package:kosh_vio/features/auth/domain/usecases/send_password_reset_email.dart';
import 'package:kosh_vio/features/auth/domain/usecases/sign_in_with_email.dart';
import 'package:kosh_vio/features/auth/domain/usecases/sign_out.dart';
import 'package:kosh_vio/features/auth/domain/usecases/sign_up_with_email.dart';
import 'package:kosh_vio/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosh_vio/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosh_vio/main.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<Either<Failure, UserEntity?>> getCurrentUser() async =>
      const Right(null);

  @override
  Future<Either<Failure, UserEntity>> signInWithEmail(
    String email,
    String password,
  ) async => const Left(AuthFailure('not supported in test'));

  @override
  Future<Either<Failure, UserEntity>> signUpWithEmail(
    String email,
    String password,
    String fullName,
    String userType,
  ) async => const Left(AuthFailure('not supported in test'));

  @override
  Future<Either<Failure, void>> signOut() async => const Right(null);

  @override
  Future<Either<Failure, void>> sendPasswordResetEmail(String email) async =>
      const Right(null);

  @override
  Future<Either<Failure, UserEntity>> updateProfile({
    required String fullName,
    required String email,
    String? phone,
    String? gender,
    String? address,
    String? photoPath,
  }) async => const Left(AuthFailure('not supported in test'));
}

AuthBloc _buildAuthBloc() {
  final repository = _FakeAuthRepository();
  return AuthBloc(
    signInWithEmail: SignInWithEmail(repository),
    signUpWithEmail: SignUpWithEmail(repository),
    signOut: SignOut(repository),
    getCurrentUser: GetCurrentUser(repository),
    sendPasswordResetEmail: SendPasswordResetEmail(repository),
  );
}

void main() {
  testWidgets('Splash shows branding, then routes to the login page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => _buildAuthBloc()..add(AuthCheckRequested()),
        child: Builder(
          builder: (context) => MaterialApp(
            theme: KoshvioTheme.setTheme(context),
            home: const SplashScreen(),
          ),
        ),
      ),
    );

    expect(find.text('Koshvio'), findsOneWidget);
    expect(find.text('Track stock. See growth. Stay ahead.'), findsOneWidget);
    expect(find.text('Preparing your workspace'), findsOneWidget);

    // Minimum splash duration elapses, auth check resolved to signed-out.
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign In'), findsWidgets);
  });

  testWidgets('Top snack bar lays out and shows the message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppUtils.showSnackBar(
                  context,
                  MsgType.error,
                  'Something went wrong. Please try again.',
                ),
                child: const Text('show'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });
}
