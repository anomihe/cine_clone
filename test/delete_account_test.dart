import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:televoris/api/api_client.dart';
import 'package:televoris/api/televoris_api.dart';
import 'package:televoris/screens/delete_account_screen.dart';
import 'package:televoris/state/auth_controller.dart';
import 'package:televoris/theme.dart';
import 'package:televoris/wallet/dex_wallet.dart';

void main() {
  late List<http.Request> sent;

  /// Opens the delete screen signed in, with the server answering [status].
  Future<AuthController> pumpScreen(WidgetTester tester, int status) async {
    sent = [];
    final client = MockClient((req) async {
      sent.add(req);
      if (status == 204) return http.Response('', 204);
      return http.Response(
        jsonEncode({'success': false, 'statusCode': status, 'message': 'no'}),
        status,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = TelevorisApi(
      ApiClient(client: client, baseUrl: 'https://api.test'),
    )..client.token = 'tok';
    final auth = AuthController(api)..status = AuthStatus.signedIn;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: DexWallet()),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const DeleteAccountScreen(),
        ),
      ),
    );
    return auth;
  }

  Finder deleteButton() =>
      find.widgetWithText(FilledButton, 'Delete my account');

  Future<void> confirmAndDelete(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField), 'pw');
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.ensureVisible(deleteButton());
    await tester.tap(deleteButton());
    // Not pumpAndSettle: after a successful delete the spinner keeps going
    // until the app closes this screen, which this test doesn't host.
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('delete stays disabled until the person confirms', (
    tester,
  ) async {
    await pumpScreen(tester, 204);
    await tester.ensureVisible(deleteButton());
    expect(tester.widget<FilledButton>(deleteButton()).onPressed, isNull);
  });

  testWidgets('deleting signs out and leaves a notice', (tester) async {
    final auth = await pumpScreen(tester, 204);
    await confirmAndDelete(tester);
    expect(sent.single.method, 'DELETE');
    expect(sent.single.url.path, '/api/v1/auth/me');
    expect(jsonDecode(sent.single.body), {'password': 'pw'});
    expect(auth.status, AuthStatus.signedOut);
    expect(auth.notice, 'Your account has been deleted.');
  });

  testWidgets('a wrong password keeps the account and says why', (
    tester,
  ) async {
    final auth = await pumpScreen(tester, 403);
    await confirmAndDelete(tester);
    expect(find.text('That password is incorrect.'), findsOneWidget);
    expect(auth.status, AuthStatus.signedIn);
  });

  testWidgets('a missing endpoint is explained, not shown as a crash', (
    tester,
  ) async {
    final auth = await pumpScreen(tester, 404);
    await confirmAndDelete(tester);
    expect(find.textContaining('isn\'t available yet'), findsOneWidget);
    expect(auth.status, AuthStatus.signedIn);
  });
}
