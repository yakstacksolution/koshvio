import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/network/sync_cubit.dart';
import 'core/services/fcm_service.dart';
import 'core/theme/koshvio_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'firebase_options.dart';
import 'features/admin/presentation/pages/admin_shell.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/dashboard/presentation/pages/dashboard_page.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/shop/presentation/bloc/shop_bloc.dart';
import 'features/shop/presentation/bloc/shop_event.dart';
import 'injection_container.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _BootstrapApp());
}

class _BootstrapApp extends StatefulWidget {
  const _BootstrapApp();

  @override
  State<_BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<_BootstrapApp> {
  Object? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      if (_error != null && mounted) setState(() => _error = null);
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      FirebaseMessaging.onBackgroundMessage(fcmBackgroundHandler);
      setupDependencies();
      if (!mounted) return;
      setState(() => _ready = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(sl<FcmService>().init());
      });
    } catch (error, stackTrace) {
      debugPrint('Application initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const MyApp();
    return MaterialApp(
      title: 'Koshvio',
      debugShowCheckedModeBanner: false,
      home: _BootstrapScreen(error: _error, onRetry: _initialize),
    );
  }
}

class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF15803D),
      body: SafeArea(
        child: Center(
          child: error == null
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 54,
                      color: Colors.white,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Koshvio',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 20),
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 42,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Could not start Koshvio',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: onRetry,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<AuthBloc>()..add(AuthCheckRequested())),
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
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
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
          // Register this device for push notifications under the signed-in user.
          sl<FcmService>().registerTokenForUser(state.user.uid);
          return;
        }
        // Logout / auth error: drop this device's token so pushes stop here.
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

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _brightGreen = Color(0xFF86EFAC);

  late final AnimationController _entryController;
  late final AnimationController _loopController;
  late final Animation<double> _contentOpacity;
  late final Animation<double> _logoEntryScale;
  late final Animation<Offset> _contentSlide;
  late final Animation<Offset> _cardSlide;
  Timer? _navigationTimer;
  bool _minSplashElapsed = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      duration: const Duration(milliseconds: 220),
      vsync: this,
    );
    _loopController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    );

    _contentOpacity = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0, 0.72, curve: Curves.easeOut),
    );
    _logoEntryScale = Tween<double>(begin: 0.72, end: 1).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
      ),
    );
    _contentSlide =
        Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entryController,
            curve: const Interval(0, 0.75, curve: Curves.easeOutCubic),
          ),
        );
    _cardSlide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _entryController,
            curve: const Interval(0.22, 1, curve: Curves.easeOutCubic),
          ),
        );

    _entryController.forward();
    _loopController.value = 0;
    _navigationTimer = Timer(const Duration(milliseconds: 120), () {
      _minSplashElapsed = true;
      if (mounted) _maybeNavigate(context.read<AuthBloc>().state);
    });
  }

  /// Navigates once the splash has been shown long enough AND the auth
  /// check has resolved.
  void _maybeNavigate(AuthState state) {
    if (!mounted || _navigated || !_minSplashElapsed) return;

    final Widget? destination = switch (state) {
      Authenticated(:final user) =>
        user.isSuperAdmin ? const AdminShell() : const DashboardPage(),
      Unauthenticated() || AuthError() => const LoginPage(),
      _ => null, // still checking — wait for the next state
    };
    if (destination == null) return;

    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 100),
        pageBuilder: (_, animation, secondaryAnimation) => destination,
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _entryController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.height < 680;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) => _maybeNavigate(state),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: const Color(0xFF14532D),
        ),
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF16A34A),
                      Color(0xFF15803D),
                      Color(0xFF14532D),
                    ],
                    stops: [0, 0.58, 1],
                  ),
                ),
              ),
              Positioned(
                top: -screenSize.width * 0.16,
                right: -screenSize.width * 0.18,
                child: _GlowOrb(
                  size: screenSize.width * 0.7,
                  color: const Color(0xFF86EFAC).withValues(alpha: 0.17),
                ),
              ),
              Positioned(
                top: screenSize.height * 0.24,
                left: -screenSize.width * 0.22,
                child: AnimatedBuilder(
                  animation: _loopController,
                  builder: (context, child) {
                    final wave = math.sin(_loopController.value * math.pi * 2);
                    return Transform.translate(
                      offset: Offset(0, wave * 9),
                      child: child,
                    );
                  },
                  child: _GlowOrb(
                    size: screenSize.width * 0.58,
                    color: const Color(0xFF5EEAD4).withValues(alpha: 0.22),
                  ),
                ),
              ),
              Positioned(
                right: -screenSize.width * 0.06,
                bottom: -screenSize.width * 0.22,
                child: _GlowOrb(
                  size: screenSize.width * 0.76,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _StockPattern()),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    compact ? 10 : 20,
                    24,
                    compact ? 12 : 20,
                  ),
                  child: Column(
                    children: [
                      const Spacer(),
                      FadeTransition(
                        opacity: _contentOpacity,
                        child: SlideTransition(
                          position: _contentSlide,
                          child: Column(
                            children: [
                              _AnimatedLogo(
                                entryScale: _logoEntryScale,
                                loopAnimation: _loopController,
                                compact: compact,
                              ),
                              SizedBox(height: compact ? 16 : 25),
                              Text(
                                'Koshvio',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 31 : 36,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.1,
                                ),
                              ),
                              SizedBox(height: compact ? 13 : 20),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 12 : 16,
                                  vertical: compact ? 7 : 9,
                                ),
                                decoration: BoxDecoration(
                                  color: _brightGreen.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: _brightGreen.withValues(alpha: 0.34),
                                  ),
                                ),
                                child: const Text(
                                  'Track stock. See growth. Stay ahead.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      FadeTransition(
                        opacity: _contentOpacity,
                        child: SlideTransition(
                          position: _cardSlide,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Container(
                              width: double.infinity,
                              height: compact ? 96 : 112,
                              padding: EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: compact ? 12 : 18,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x26052E16),
                                    blurRadius: 30,
                                    offset: Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _LoadingDots(animation: _loopController),
                                  SizedBox(height: compact ? 9 : 13),
                                  const Text(
                                    'Preparing your workspace',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Syncing inventory and business insights',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.76,
                                      ),
                                      fontSize: 11,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 12 : 19),
                      FadeTransition(
                        opacity: _contentOpacity,
                        child: Text(
                          'VERSION 1.0.0',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.76),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 3 : 6),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedLogo extends StatelessWidget {
  const _AnimatedLogo({
    required this.entryScale,
    required this.loopAnimation,
    required this.compact,
  });

  final Animation<double> entryScale;
  final Animation<double> loopAnimation;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 144.0 : 168.0;

    return AnimatedBuilder(
      animation: Listenable.merge([entryScale, loopAnimation]),
      builder: (context, child) {
        final wave = math.sin(loopAnimation.value * math.pi * 2);
        final logoScale = entryScale.value * (1 + wave * 0.035);

        return Transform.translate(
          offset: Offset(0, wave * 7),
          child: Transform.scale(
            scale: logoScale,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.scale(
                    scale: 1 + wave * 0.08,
                    child: Container(
                      width: size - 6,
                      height: size - 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(
                            0xFF86EFAC,
                          ).withValues(alpha: 0.24),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: size * 0.75,
                    height: size * 0.75,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                        width: 1.3,
                      ),
                    ),
                  ),
                  Container(
                    width: size * 0.63,
                    height: size * 0.63,
                    clipBehavior: Clip.antiAlias,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x38052E16),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Transform.scale(
                      scale: 1.45,
                      child: Image.asset(
                        'assets/logo/koshvioappicon_cropped.png',
                        fit: BoxFit.contain,
                        semanticLabel: 'Koshvio logo',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(4, (index) {
            final wave =
                (math.sin(animation.value * math.pi * 2 - index * 0.78) + 1) /
                2;
            final color = index.isEven ? const Color(0xFF86EFAC) : Colors.white;

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.scale(
                scale: 0.62 + wave * 0.52,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.28 + wave * 0.72),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _StockPattern extends CustomPainter {
  const _StockPattern();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.065)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final graphPaint = Paint()
      ..color = const Color(0xFFBBF7D0).withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dashboard = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.04,
        size.height * 0.08,
        size.width * 0.92,
        size.height * 0.84,
      ),
      const Radius.circular(16),
    );
    canvas.drawRRect(dashboard, linePaint);

    for (final fraction in [0.33, 0.66]) {
      canvas.drawLine(
        Offset(size.width * 0.04, size.height * fraction),
        Offset(size.width * 0.96, size.height * fraction),
        linePaint,
      );
    }
    for (final fraction in [0.28, 0.52, 0.76]) {
      canvas.drawLine(
        Offset(size.width * fraction, size.height * 0.08),
        Offset(size.width * fraction, size.height * 0.92),
        linePaint,
      );
    }

    final points = [
      Offset(size.width * 0.08, size.height * 0.67),
      Offset(size.width * 0.29, size.height * 0.58),
      Offset(size.width * 0.49, size.height * 0.63),
      Offset(size.width * 0.7, size.height * 0.44),
      Offset(size.width * 0.92, size.height * 0.31),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, graphPaint);
    for (final point in points) {
      canvas.drawCircle(point, 3, graphPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
