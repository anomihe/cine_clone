import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'api/televoris_api.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/home_shell.dart';
import 'state/auth_controller.dart';
import 'state/theme_controller.dart';
import 'theme.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = TelevorisApi(ApiClient());
  final auth = AuthController(api)..restore();
  final theme = ThemeController()..load();
  runApp(TelevorisApp(api: api, auth: auth, theme: theme));
}

class TelevorisApp extends StatelessWidget {
  const TelevorisApp({
    super.key,
    required this.api,
    required this.auth,
    required this.theme,
  });

  final TelevorisApi api;
  final AuthController auth;
  final ThemeController theme;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: api),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: theme),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Televoris',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: theme.mode,
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

/// Shows the sign-in flow or the app, and swaps between them as the session changes.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthController, AuthStatus>((a) => a.status);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (status) {
        AuthStatus.loading => const _Splash(),
        AuthStatus.signedOut => const _SignedOutNavigator(),
        AuthStatus.signedIn => const HomeShell(key: ValueKey('home')),
      },
    );
  }
}

/// Own navigator so the sign-in screens can push and pop without touching the app's routes.
class _SignedOutNavigator extends StatelessWidget {
  const _SignedOutNavigator();

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: const ValueKey('auth'),
      onGenerateRoute: (_) =>
          MaterialPageRoute(builder: (_) => const LoginScreen()),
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
