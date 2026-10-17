import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'api/televoris_api.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/auth_controller.dart';
import 'state/onboarding_controller.dart';
import 'state/theme_controller.dart';
import 'theme.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = TelevorisApi(ApiClient());
  final auth = AuthController(api)..restore();
  final theme = ThemeController()..load();
  final onboarding = OnboardingController()..load();
  runApp(
    TelevorisApp(api: api, auth: auth, theme: theme, onboarding: onboarding),
  );
}

class TelevorisApp extends StatelessWidget {
  const TelevorisApp({
    super.key,
    required this.api,
    required this.auth,
    required this.theme,
    required this.onboarding,
  });

  final TelevorisApi api;
  final AuthController auth;
  final ThemeController theme;
  final OnboardingController onboarding;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: api),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: onboarding),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Televoris',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: theme.mode,
          navigatorKey: rootNavigatorKey,
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

/// One navigator for the whole app, so the phone's back button walks back through
/// screens (Create account → Log in) instead of closing the app.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Shows the sign-in flow or the app, and swaps between them as the session changes.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  AuthStatus? _last;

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
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (status) {
        AuthStatus.loading => const _Splash(),
        AuthStatus.signedOut when !onboarding.loaded => const _Splash(),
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

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: LogoTile(size: 72)));
  }
}
