import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:televoris/api/api_client.dart';
import 'package:televoris/api/televoris_api.dart';
import 'package:televoris/main.dart';
import 'package:televoris/screens/splash_screen.dart';
import 'package:televoris/screens/workspace/workspace_screen.dart';
import 'package:televoris/state/auth_controller.dart';
import 'package:televoris/state/onboarding_controller.dart';
import 'package:televoris/state/theme_controller.dart';
import 'package:televoris/state/workspace_controller.dart';
import 'package:televoris/wallet/dex_wallet.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  bool onboarded = true,
  bool signedIn = false,
}) async {
  // A typical phone screen.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // Every request fails quietly; these tests only cover navigation.
  final client = MockClient((_) async => http.Response('{}', 404));
  final auth = AuthController(TelevorisApi(ApiClient(client: client)))
    ..status = signedIn ? AuthStatus.signedIn : AuthStatus.signedOut;
  final onboarding = OnboardingController()
    ..loaded = true
    ..seen = onboarded;
  await tester.pumpWidget(
    TelevorisApp(
      api: auth.api,
      auth: auth,
      theme: ThemeController(),
      onboarding: onboarding,
      wallet: DexWallet(),
    ),
  );
  await tester.pumpAndSettle();
}

/// The phone's back button.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('splash plays first, then hands over to log in', (tester) async {
    final client = MockClient((_) async => http.Response('{}', 404));
    final auth = AuthController(TelevorisApi(ApiClient(client: client)))
      ..status = AuthStatus.signedOut;
    final onboarding = OnboardingController()
      ..loaded = true
      ..seen = true;
    await tester.pumpWidget(
      TelevorisApp(
        api: auth.api,
        auth: auth,
        theme: ThemeController(),
        onboarding: onboarding,
        wallet: DexWallet(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('splash holds until the session has been restored', (
    tester,
  ) async {
    final client = MockClient((_) async => http.Response('{}', 404));
    final auth = AuthController(TelevorisApi(ApiClient(client: client)));
    final onboarding = OnboardingController()
      ..loaded = true
      ..seen = true;
    await tester.pumpWidget(
      TelevorisApp(
        api: auth.api,
        auth: auth,
        theme: ThemeController(),
        onboarding: onboarding,
        wallet: DexWallet(),
      ),
    );
    // Well past the intro, but still loading: the splash stays.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsWidgets);

    auth.status = AuthStatus.signedOut;
    // Simulates restore() finishing without a saved session.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    auth.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('back from sign-up returns to log in', (tester) async {
    await pumpApp(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('Create one'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('back from forgot password returns to log in', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset your password'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('sign-up stacks names and checks the passwords match', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Create one'));
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(
      find.widgetWithText(TextFormField, 'First name'),
    );
    final last = tester.getTopLeft(
      find.widgetWithText(TextFormField, 'Last name'),
    );
    expect(last.dx, first.dx);
    expect(last.dy, greaterThan(first.dy));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'abc',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'abd',
    );
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter your first name'), findsOneWidget);
    expect(find.text('Enter your last name'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.textContaining('characters'), findsNothing);
  });

  testWidgets('walkthrough: back steps pages, then Get Started opens log in', (
    tester,
  ) async {
    await pumpApp(tester, onboarded: false);
    expect(find.text('Spark Your Cinematic Vision'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Scene-by-Scene Screenplays'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Spark Your Cinematic Vision'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Direct & Render Cinema Quality'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('back goes to Home, and through the Create steps first', (
    tester,
  ) async {
    await pumpApp(tester, signedIn: true);
    int tab() =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    Future<void> openTab(String label) async {
      await tester.tap(find.widgetWithText(NavigationDestination, label));
      await tester.pumpAndSettle();
    }

    await openTab('Profile');
    expect(tab(), 4);
    await pressBack(tester);
    expect(tab(), 0);

    await openTab('Create');
    expect(tab(), 1);
    final workspace = tester
        .element(find.byType(WorkspaceScreen))
        .read<WorkspaceController>();
    workspace.goTo(WorkspaceStep.video);
    await tester.pumpAndSettle();
    await pressBack(tester);
    expect(workspace.step, WorkspaceStep.script);
    await pressBack(tester);
    expect(workspace.step, WorkspaceStep.idea);
    await pressBack(tester);
    expect(tab(), 0);

    // On Home, back is left to the phone (it closes the app).
    expect(await tester.binding.handlePopRoute(), isFalse);
  });
}
