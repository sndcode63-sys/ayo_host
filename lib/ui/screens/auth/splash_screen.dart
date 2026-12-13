import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../data/services/auth_service.dart';
import '../../../state/controllers.dart';
import '../dashboard/main_shell.dart';
import '../onboarding/host_profile_setup_screen.dart';
import 'sign_in_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const route = '/splash';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Color _ayoRed = Color(0xFFFF1E2E);
  static const Duration _minDisplay = Duration(milliseconds: 600);

  late final AnimationController _animController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _textFade;
  late final Animation<double> _taglineFade;
  late final Animation<double> _subtlePulse;

  bool _navigated = false;
  String? _pendingRoute;
  bool _skipRequested = false;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _logoScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeIn),
      ),
    );

    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.25, 0.7, curve: Curves.easeIn),
      ),
    );

    _taglineFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.5, 0.95, curve: Curves.easeIn),
      ),
    );

    _subtlePulse = Tween<double>(begin: 0.98, end: 1.02).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.7, 1.0, curve: Curves.easeInOut),
      ),
    );

    _animController.forward();
    _startInitAndNavigation();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _startInitAndNavigation() async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: _ayoRed,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    final minDisplay = Future.delayed(_minDisplay);

    String targetRoute = SignInScreen.route;
    try {
      final isAuth = await AuthService.isAuthenticated();
      final role = await SecureStorageService.getUserRole();
      if (!mounted) return;

      if (!isAuth || role?.toUpperCase() == 'CUSTOMER') {
        if (role?.toUpperCase() == 'CUSTOMER') {
          unawaited(AuthService.logout());
        }
        targetRoute = SignInScreen.route;
      } else {
        try {
          final auth = context.read<AuthController>();
          final validSession = await auth.checkSession().timeout(
                const Duration(seconds: 12),
                onTimeout: () => true,
              );
          if (!mounted) return;

          if (!validSession) {
            targetRoute = SignInScreen.route;
          } else if (auth.user == null) {
            // Token exists in storage, but /auth/me timed out or device is offline.
            // Keep session active and let MainShell sync in background.
            targetRoute = MainShell.route;
          } else {
            final status = auth.onboardingStatus;
            final hasProfile = status == null ||
                status.profileCompleted ||
                (status.profile != null && status.profile!.firstName.isNotEmpty) ||
                (auth.user?.name != null && auth.user!.name!.isNotEmpty);

            targetRoute =
                hasProfile ? MainShell.route : HostProfileSetupScreen.route;
          }
        } catch (_) {
          targetRoute = MainShell.route;
        }
      }
    } catch (_) {
      targetRoute = SignInScreen.route;
    }

    _pendingRoute = targetRoute;

    if (_skipRequested) {
      _navigateToPending();
      return;
    }

    await minDisplay;
    if (!mounted) return;

    _navigateToPending();
  }

  void _navigateToPending() {
    if (_navigated || !mounted) return;
    final route = _pendingRoute;
    if (route == null) {
      _skipRequested = true;
      return;
    }
    _navigated = true;

    Widget targetWidget;
    if (route == MainShell.route) {
      final auth = context.read<AuthController>();
      context.read<DashboardController>().seedInitialFromAuth(
            user: auth.user,
            hostProfile: auth.host,
            onboarding: auth.onboardingStatus,
          );
      context.read<DashboardController>().load(silent: true);
      if (auth.host != null) {
        context.read<ProfileController>().seedInitial(auth.host);
        context.read<ProfileController>().load(silent: true);
      }
      targetWidget = const MainShell();
    } else if (route == HostProfileSetupScreen.route) {
      targetWidget = const HostProfileSetupScreen();
    } else {
      targetWidget = const SignInScreen();
    }

    Navigator.pushReplacement(
      context,
      AnimationUtils.fadeThroughRoute(
        targetWidget,
        duration: const Duration(milliseconds: 500),
      ),
    );
  }

  Widget _circle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ayoRed,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _navigateToPending,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            color: Color(0xFFFF1E2E),
            gradient: LinearGradient(
              colors: [Color(0xFFFF1E2E), Color(0xFFE00B1B), Color(0xFFC4000F)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: -80,
                  right: -60,
                  child: _circle(240, Colors.white.withValues(alpha: 0.06)),
                ),
                Positioned(
                  bottom: -100,
                  left: -50,
                  child: _circle(280, Colors.white.withValues(alpha: 0.05)),
                ),
                Positioned(
                  top: 220,
                  left: -30,
                  child: _circle(110, Colors.white.withValues(alpha: 0.04)),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _logoScale.value * _subtlePulse.value,
                            child: Opacity(
                              opacity: _logoFade.value,
                              child: Container(
                                width: 130,
                                height: 130,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(34),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 36,
                                      offset: const Offset(0, 16),
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/images/ayo_host_logo.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          return SlideTransition(
                            position: _textSlide,
                            child: Opacity(
                              opacity: _textFade.value,
                              child: Text(
                                'AYO',
                                style: GoogleFonts.poppins(
                                  fontSize: 58,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 10,
                                  height: 1,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _taglineFade.value,
                            child: Text(
                              'Manage Your Fleet, Maximize Earnings',
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.92),
                                letterSpacing: 0.8,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _taglineFade.value,
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 40,
                  left: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _taglineFade.value,
                        child: Text(
                          'POWERED BY AYO',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.85),
                            letterSpacing: 3.5,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
