import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:televoris/api/api_client.dart';
import 'package:televoris/api/models.dart';
import 'package:televoris/api/televoris_api.dart';
import 'package:televoris/screens/payments_screen.dart';
import 'package:televoris/screens/plans_screen.dart';
import 'package:televoris/screens/wallet_card.dart';
import 'package:televoris/theme.dart';
import 'package:televoris/wallet/solana_rpc.dart';

const payer = '9WzDXwBbmkg8ZTbNMqUxvQRAyrZzDsGYdLVL9zYtAWWM';
const dest = 'HN7cABqLq46Es1jh92dQQisAq662SmxELLLsHHe4YWrH';
const blockhash = 'EETubP5AKHgjPAhzPAFcb8BAY1hMH639CWCFTqi3hq1k';
const signature =
    '5VERv8NMvzbJMEkV8xnrLkEaWRtSz9CosKDYjCJjBRnbJLgp8uirBgmQpjKhoR4tjF3ZpRzrFmBV6UjKdiSZkQUW';
const testPhrase =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';

class FakeRpc extends SolanaRpc {
  FakeRpc({this.blockhash = 'block-123'});
  final String blockhash;
  final waited = <String>[];

  @override
  Future<String> latestBlockhash() async => blockhash;

  @override
  Future<bool> waitForFinalized(
    String signature, {
    Duration timeout = const Duration(seconds: 75),
    Duration every = const Duration(seconds: 3),
  }) async {
    waited.add(signature);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('PaymentSheet', () {
    final plan = Plan(
      id: 'plan-pro',
      name: 'Pro',
      price: '0.5',
      description: '50 videos',
      interval: 'MONTHLY',
      videoQuota: 50,
      priorityQueue: false,
    );
    final catalog = PlanCatalog(
      plans: [plan],
      destinationAddress: dest,
      tokenContractAddress: '',
    );

    Future<List<http.Request>> pumpSheet(
      WidgetTester tester,
      SolanaRpc rpc,
      List<Object?> results,
    ) async {
      final sent = <http.Request>[];
      final api = TelevorisApi(
        ApiClient(
          baseUrl: 'https://api.test',
          client: MockClient((req) async {
            sent.add(req);
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'planName': 'Pro',
                  'amountToken': '0.5',
                  'newVideoQuotaLimit': 60,
                  'txHash': signature,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );
      await tester.pumpWidget(
        Provider.value(
          value: api,
          child: MaterialApp(
            theme: buildTheme(Brightness.dark),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async {
                      results.add(
                        await showModalBottomSheet<PaymentResult>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => PaymentSheet(
                            plan: plan,
                            catalog: catalog,
                            rpc: rpc,
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return sent;
    }

    testWidgets('paying with key phrase sends the hash to verify-hash', (
      tester,
    ) async {
      final rpc = FakeRpc();
      final results = <Object?>[];
      final sent = await pumpSheet(tester, rpc, results);

      expect(find.text('Connected Wallet'), findsOneWidget);
      expect(find.text('Any Wallet App'), findsOneWidget);

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, testPhrase);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Connect & Pay 0.5 SOL'));
      await tester.tap(find.text('Connect & Pay 0.5 SOL'));
      await tester.pumpAndSettle();

      expect(sent, hasLength(1));
      expect(sent.single.url.path, '/api/v1/payments/verify-hash');
      expect(jsonDecode(sent.single.body)['planId'], 'plan-pro');
      expect(results.single, isA<PaymentResult>());
      expect(find.byType(PaymentSheet), findsNothing);
    });

    testWidgets('the transfer from any wallet route is available', (tester) async {
      final results = <Object?>[];
      final sent = await pumpSheet(tester, FakeRpc(), results);

      await tester.tap(find.text('Any Wallet App'));
      await tester.pumpAndSettle();

      expect(find.text(dest), findsOneWidget);
      await tester.enterText(find.byType(TextField), signature);
      await tester.tap(find.text('Confirm payment'));
      await tester.pumpAndSettle();

      expect(jsonDecode(sent.single.body)['txHash'], signature);
      expect(results.single, isA<PaymentResult>());
    });
  });

  testWidgets('Account wallet card connects and disconnects with any phrase', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const Scaffold(
          body: SingleChildScrollView(child: WalletCard()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Connect Wallet'), findsWidgets);

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.first, testPhrase);
    await tester.pumpAndSettle();

    // tap the FilledButton (the last 'Connect Wallet' in the tree)
    await tester.ensureVisible(find.text('Connect Wallet').last);
    await tester.tap(find.text('Connect Wallet').last);
    await tester.pumpAndSettle();

    expect(find.text('Connected Wallet'), findsOneWidget);
    expect(find.text('Disconnect wallet'), findsOneWidget);

    await tester.ensureVisible(find.text('Disconnect wallet'));
    await tester.tap(find.text('Disconnect wallet'));
    await tester.pumpAndSettle();

    expect(find.text('Connect Wallet'), findsWidgets);
  });

  testWidgets('Account wallet card generates a new wallet and connects', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const Scaffold(
          body: SingleChildScrollView(child: WalletCard()),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Create New'));
    await tester.pumpAndSettle();

    expect(find.text('Your Recovery Phrase'), findsOneWidget);
    expect(find.text('Save & Connect Wallet'), findsOneWidget);

    await tester.ensureVisible(find.text('Save & Connect Wallet'));
    await tester.tap(find.text('Save & Connect Wallet'));
    await tester.pumpAndSettle();

    expect(find.text('Connected Wallet'), findsOneWidget);
    expect(find.text('Disconnect wallet'), findsOneWidget);
  });

  testWidgets('Plans screen lists plans and Buy opens the wallet sheet', (tester) async {
    final api = TelevorisApi(
      ApiClient(
        baseUrl: 'https://api.test',
        client: MockClient(
          (req) async => http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'destinationAddress': dest,
                'tokenContractAddress': '',
                'plans': [
                  {'id': 'p1', 'name': 'Starter', 'priceToken': '0.5', 'billingInterval': 'MONTHLY', 'videoQuota': 10},
                  {'id': 'p2', 'name': 'Pro', 'priceToken': '2', 'billingInterval': 'MONTHLY', 'videoQuota': 60},
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      Provider.value(
        value: api,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: const PlansScreen(currentPlanId: 'p1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Starter'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Renew'), findsOneWidget);
    await tester.tap(find.text('Buy'));
    await tester.pumpAndSettle();
    expect(find.text('Buy Pro'), findsOneWidget);
    expect(find.text('Any Wallet App'), findsOneWidget);
  });
}
