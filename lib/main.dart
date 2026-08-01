import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/network/sync_cubit.dart';
import 'core/services/app_update_service.dart';
import 'core/services/fcm_service.dart';
import 'core/theme/koshvio_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'features/admin/presentation/pages/admin_shell.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/dashboard/presentation/pages/dashboard_page.dart';
import 'features/shop/presentation/bloc/shop_bloc.dart';
import 'features/shop/presentation/bloc/shop_event.dart';
import 'firebase_options.dart';
import 'injection_container.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    FirebaseMessaging.onBackgroundMessage(fcmBackgroundHandler);
    setupDependencies();

    final authBloc = sl<AuthBloc>();
    final initialAuthState = authBloc.stream.firstWhere(_isAuthResolved);
    authBloc.add(AuthCheckRequested());
    await initialAuthState;

    runApp(MyApp(authBloc: authBloc));
    binding.allowFirstFrame();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(sl<FcmService>().init());
      unawaited(const AppUpdateService().checkForUpdate());
    });
  } catch (error, stackTrace) {
    debugPrint('Application initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    runApp(const _StartupErrorApp());
    binding.allowFirstFrame();
  }
}

bool _isAuthResolved(AuthState state) =>
    state is Authenticated || state is Unauthenticated || state is AuthError;

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Koshvio',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 44),
              const SizedBox(height: 12),
              const Text('Koshvio could not start'),
              const SizedBox(height: 8),
              const Text('Please close the app and try again.'),
            ],
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({required this.authBloc, super.key});

  final AuthBloc authBloc;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: authBloc),
        BlocProvider.value(value: sl<ShopBloc>()),
        BlocProvider.value(value: sl<ThemeCubit>()),
        BlocProvider.value(value: sl<SyncCubit>()),
      ],
      child: _AuthShopSync(
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return MaterialApp(
              title: 'Koshvio',
              debugShowCheckedModeBanner: false,
              theme: KoshvioTheme.setTheme(context),
              darkTheme: KoshvioTheme.setDarkTheme(context),
              themeMode: themeMode,
              home: _initialDestination(authBloc.state),
            );
          },
        ),
      ),
    );
  }

  Widget _initialDestination(AuthState state) {
    return switch (state) {
      Authenticated(:final user) =>
        user.isSuperAdmin ? const AdminShell() : const DashboardPage(),
      _ => const LoginPage(),
    };
  }
}

class _AuthShopSync extends StatefulWidget {
  const _AuthShopSync({required this.child});

  final Widget child;

  @override
  State<_AuthShopSync> createState() => _AuthShopSyncState();
}

class _AuthShopSyncState extends State<_AuthShopSync> {
  String? _loadedUserId;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) {
        final previousUserId = previous is Authenticated
            ? previous.user.uid
            : null;
        final currentUserId = current is Authenticated
            ? current.user.uid
            : null;
        return previousUserId != currentUserId ||
            current is Unauthenticated ||
            current is AuthError;
      },
      listener: (context, state) {
        final shopBloc = context.read<ShopBloc>();
        if (state is Authenticated) {
          if (_loadedUserId == state.user.uid) return;
          _loadedUserId = state.user.uid;
          shopBloc.add(const ShopsReset());
          if (!state.user.isSuperAdmin) {
            shopBloc.add(const LoadUserShopsRequested());
          }
          sl<FcmService>().registerTokenForUser(state.user.uid);
          return;
        }

        final previousUserId = _loadedUserId;
        _loadedUserId = null;
        if (previousUserId != null) {
          sl<FcmService>().removeTokenForCurrentDevice(previousUserId);
        }
        shopBloc.add(const ShopsReset());
      },
      child: widget.child,
    );
  }
}
