import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'api/televoris_api.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'utils/app_logger.dart';
import 'state/auth_controller.dart';
import 'state/onboarding_controller.dart';
import 'state/theme_controller.dart';
import 'theme.dart';
import 'wallet/dex_wallet.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = TelevorisApi(ApiClient());
  final auth = AuthController(api)..restore();
  final theme = ThemeController()..load();
  final onboarding = OnboardingController()..load();
  final wallet = DexWallet()..load();
  runApp(
    TelevorisApp(
      api: api,
      auth: auth,
      theme: theme,
      onboarding: onboarding,
      wallet: wallet,
    ),
  );
}

class TelevorisApp extends StatelessWidget {
  const TelevorisApp({
    super.key,
    required this.api,
    required this.auth,
    required this.theme,
    required this.onboarding,
    required this.wallet,
  });

  final TelevorisApi api;
  final AuthController auth;
  final ThemeController theme;
  final OnboardingController onboarding;
  final DexWallet wallet;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: api),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: onboarding),
        ChangeNotifierProvider.value(value: wallet),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Televoris',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: theme.mode,
          navigatorKey: rootNavigatorKey,
          navigatorObservers: [appNavigatorObserver],
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

/// One navigator for the whole app, so the phone's back button walks back through
/// screens (Create account → Log in) instead of closing the app.
final rootNavigatorKey = GlobalKey<NavigatorState>();
final appNavigatorObserver = AppNavigatorObserver();

/// Shows the sign-in flow or the app, and swaps between them as the session changes.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  bool _splashCompleted = false;
  AuthStatus? _last;
  String? _currentRootScreen;

  void _trackRootScreen(String screenName) {
    if (_currentRootScreen != screenName) {
      if (_currentRootScreen != null) {
        AppLogger.screenLeave(_currentRootScreen!);
      }
      _currentRootScreen = screenName;
      AppLogger.screenEnter(screenName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthController, AuthStatus>((a) => a.status);
    final onboarding = context.watch<OnboardingController>();
    if (_last != null && _last != status) {
      // Signing in or out: close any screens opened on top (sign-up, settings…).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
      });
    }
    _last = status;

    final screenName = !_splashCompleted
        ? 'SplashScreen'
        : switch (status) {
            AuthStatus.loading => 'SplashScreen',
            AuthStatus.signedOut when !onboarding.loaded => 'SplashScreen',
            AuthStatus.signedOut when !onboarding.seen => 'OnboardingScreen',
            AuthStatus.signedOut => 'LoginScreen',
            AuthStatus.signedIn => 'HomeShell',
          };

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _trackRootScreen(screenName);
    });

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeIn,
      switchOutCurve: Curves.easeOut,
      child: !_splashCompleted
          ? SplashScreen(
              key: const ValueKey('initial_splash'),
              onComplete: () {
                if (mounted) setState(() => _splashCompleted = true);
              },
            )
          : switch (status) {
              AuthStatus.loading => const SplashScreen(key: ValueKey('splash')),
              AuthStatus.signedOut when !onboarding.loaded => const SplashScreen(
                key: ValueKey('splash_loading'),
              ),
              AuthStatus.signedOut when !onboarding.seen => OnboardingScreen(
                key: const ValueKey('onboarding'),
                onDone: onboarding.finish,
              ),
              AuthStatus.signedOut => const LoginScreen(key: ValueKey('login')),
              AuthStatus.signedIn => const HomeShell(key: ValueKey('home')),
            },
    );
  }
}
