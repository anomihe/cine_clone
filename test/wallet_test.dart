import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinenacl/x25519.dart';
import 'package:provider/provider.dart';
import 'package:televoris/api/api_client.dart';
import 'package:televoris/api/models.dart';
import 'package:televoris/api/televoris_api.dart';
import 'package:televoris/screens/payments_screen.dart';
import 'package:televoris/screens/plans_screen.dart';
import 'package:televoris/screens/wallet_card.dart';
import 'package:televoris/theme.dart';
import 'package:televoris/wallet/base58.dart';
import 'package:televoris/wallet/solana_rpc.dart';
import 'package:televoris/wallet/solana_tx.dart';
import 'package:televoris/wallet/wallet_link.dart';

const payer = '9WzDXwBbmkg8ZTbNMqUxvQRAyrZzDsGYdLVL9zYtAWWM';
const dest = 'HN7cABqLq46Es1jh92dQQisAq662SmxELLLsHHe4YWrH';
const blockhash = 'EETubP5AKHgjPAhzPAFcb8BAY1hMH639CWCFTqi3hq1k';
const signature =
    '5VERv8NMvzbJMEkV8xnrLkEaWRtSz9CosKDYjCJjBRnbJLgp8uirBgmQpjKhoR4tjF3ZpRzrFmBV6UjKdiSZkQUW';

/// Plays the wallet's side of the Phantom deep link protocol.
class FakePhantom {
  FakePhantom({this.cancelSign = false});
  final bool cancelSign;
  final redirects = StreamController<Uri>.broadcast();
  final key = PrivateKey.generate();
  final opened = <Uri>[];
  Uint8List? signedTx;

  Box _box(Map<String, String> q) => Box(
    myPrivateKey: key,
    theirPublicKey: PublicKey(base58Decode(q['dapp_encryption_public_key']!)),
  );

  Uri _reply(String redirect, Map<String, String> q, Map<String, dynamic> data) {
    final nonce = PineNaClUtils.randombytes(24);
    final enc = _box(q).encrypt(
      Uint8List.fromList(utf8.encode(jsonEncode(data))),
      nonce: nonce,
    );
    return Uri.parse(redirect).replace(
      queryParameters: {
        'phantom_encryption_public_key': base58Encode(key.publicKey.asTypedList),
        'nonce': base58Encode(nonce),
        'data': base58Encode(enc.cipherText.asTypedList),
      },
    );
  }

  Future<bool> open(Uri uri) async {
    opened.add(uri);
    final q = uri.queryParameters;
    final redirect = q['redirect_link']!;
    late Uri back;
    if (uri.path.endsWith('/connect')) {
      back = _reply(redirect, q, {'public_key': payer, 'session': 'sess-1'});
    } else if (cancelSign) {
      back = Uri.parse(redirect).replace(
        queryParameters: {'errorCode': '4001', 'errorMessage': 'User rejected'},
      );
    } else {
      final plain = _box(q).decrypt(
        ByteList(base58Decode(q['payload']!)),
        nonce: base58Decode(q['nonce']!),
      );
      final body = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      expect(body['session'], 'sess-1');
      signedTx = base58Decode(body['transaction'] as String);
      back = _reply(redirect, q, {'signature': signature});
    }
    scheduleMicrotask(() => redirects.add(back));
    return true;
  }

  WalletLink link() => WalletLink(open: open, redirects: redirects.stream);
}

class FakeRpc extends SolanaRpc {
  FakeRpc() : super(client: MockClient((_) async => http.Response('', 500)));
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
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('base58', () {
    test('round trips and keeps leading zeros', () {
      expect(base58Encode(List.filled(32, 0)), '1' * 32);
      for (final s in [payer, dest, blockhash, signature]) {
        expect(base58Encode(base58Decode(s)), s);
      }
      expect(base58Decode(payer), hasLength(32));
      expect(base58Decode(signature), hasLength(64));
    });

    test('rejects characters outside the alphabet', () {
      expect(() => base58Decode('0OIl'), throwsFormatException);
    });
  });

  group('solToLamports', () {
    test('converts without rounding', () {
      expect(solToLamports('0.5'), BigInt.from(500000000));
      expect(solToLamports('2'), BigInt.from(2000000000));
      expect(solToLamports('0.000000001'), BigInt.one);
      expect(solToLamports('1.10'), BigInt.from(1100000000));
    });
    test('rejects junk and too many decimals', () {
      expect(() => solToLamports('abc'), throwsFormatException);
      expect(() => solToLamports('0.0000000001'), throwsFormatException);
    });
  });

  test('transfer matches @solana/web3.js byte for byte', () {
    // From web3.js 1.98: SystemProgram.transfer, unsigned, same keys and blockhash.
    final expected =
        '01${'00' * 64}010001037e8c088760bfde1dddcf32c17f209b8242ee52aaf131facd88d0ea2c6d0b06f2f323a84e2c6e7facb10c05210cc6409686d30343f2fb80d4e577f7e39acefa66${'00' * 32}c49ae77603782054f17a9decea43b444eba0edb12c6f1d31c6e0e4a84bf052eb01020200010c020000000065cd1d00000000';
    final tx = buildSolTransfer(
      from: payer,
      to: dest,
      lamports: solToLamports('0.5'),
      recentBlockhash: blockhash,
    );
    final hex = tx.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(hex, expected);
  });

  test('a bad destination address is refused', () {
    expect(
      () => buildSolTransfer(
        from: payer,
        to: 'abc',
        lamports: BigInt.one,
        recentBlockhash: blockhash,
      ),
      throwsFormatException,
    );
  });

  group('WalletLink', () {
    test('connects, then gets the payment signed and sent', () async {
      final phantom = FakePhantom();
      final link = phantom.link();
      final s = await link.connect(WalletApp.phantom);
      expect(s.address, payer);
      expect(phantom.opened.first.host, 'phantom.app');
      expect(phantom.opened.first.path, '/ul/v1/connect');
      expect(
        phantom.opened.first.queryParameters['redirect_link'],
        'televoris://wallet/connected',
      );

      final tx = buildSolTransfer(
        from: s.address,
        to: dest,
        lamports: BigInt.from(500000000),
        recentBlockhash: blockhash,
      );
      expect(await link.signAndSend(s, tx), signature);
      expect(phantom.opened.last.path, '/ul/v1/signAndSendTransaction');
      expect(phantom.signedTx, tx);
      expect((await link.savedSession())?.address, payer);
    });

    test('a cancel in the wallet is reported as cancelled', () async {
      final phantom = FakePhantom(cancelSign: true);
      final link = phantom.link();
      final s = await link.connect(WalletApp.phantom);
      await expectLater(
        link.signAndSend(s, Uint8List(10)),
        throwsA(isA<WalletException>().having((e) => e.cancelled, 'cancelled', true)),
      );
    });

    test('a wallet that is not installed gives a clear error', () async {
      final link = WalletLink(
        open: (_) async => false,
        redirects: StreamController<Uri>().stream,
      );
      await expectLater(
        link.connect(WalletApp.solflare),
        throwsA(isA<WalletException>()),
      );
    });
  });

  group('PaymentSheet', () {
    final plan = Plan.fromJson({
      'id': 'plan-pro',
      'name': 'Pro',
      'priceToken': '0.5',
      'billingInterval': 'MONTHLY',
      'videoQuota': 60,
    });
    final catalog = PlanCatalog(
      plans: [plan],
      destinationAddress: dest,
      tokenContractAddress: '',
    );

    Future<List<http.Request>> pumpSheet(
      WidgetTester tester,
      FakePhantom phantom,
      FakeRpc rpc,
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
                            wallet: phantom.link(),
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

    testWidgets('paying with Phantom sends the hash to verify-hash', (
      tester,
    ) async {
      final phantom = FakePhantom();
      final rpc = FakeRpc();
      final results = <Object?>[];
      final sent = await pumpSheet(tester, phantom, rpc, results);

      expect(find.text('Pay with Phantom'), findsOneWidget);
      expect(find.text('Pay with Solflare'), findsOneWidget);
      await tester.tap(find.text('Pay with Phantom'));
      for (var i = 0; i < 20 && results.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(phantom.opened, hasLength(2));
      expect(rpc.waited, [signature]);
      expect(sent, hasLength(1));
      expect(sent.single.url.path, '/api/v1/payments/verify-hash');
      expect(jsonDecode(sent.single.body), {
        'planId': 'plan-pro',
        'txHash': signature,
      });
      expect(results.single, isA<PaymentResult>());
      expect(find.byType(PaymentSheet), findsNothing);
    });

    testWidgets('cancelling in the wallet keeps the sheet open', (
      tester,
    ) async {
      final phantom = FakePhantom(cancelSign: true);
      final results = <Object?>[];
      final sent = await pumpSheet(tester, phantom, FakeRpc(), results);

      await tester.tap(find.text('Pay with Phantom'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('You cancelled in the wallet.'), findsOneWidget);
      expect(sent, isEmpty);
      expect(find.byType(PaymentSheet), findsOneWidget);
    });

    testWidgets('the paste-a-hash route is still there', (tester) async {
      final results = <Object?>[];
      final sent = await pumpSheet(tester, FakePhantom(), FakeRpc(), results);
      await tester.tap(find.text('Paid from another wallet? Enter the hash'));
      await tester.pumpAndSettle();
      expect(find.text(dest), findsOneWidget);
      await tester.enterText(find.byType(TextField), signature);
      await tester.tap(find.text('Confirm payment'));
      await tester.pumpAndSettle();
      expect(jsonDecode(sent.single.body)['txHash'], signature);
      expect(results.single, isA<PaymentResult>());
    });
  });

  testWidgets('Account wallet card connects and disconnects', (tester) async {
    final phantom = FakePhantom();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(body: WalletCard(wallet: phantom.link())),
      ),
    );
    await tester.pump();
    expect(find.text('No wallet connected'), findsOneWidget);
    await tester.tap(find.text('Phantom'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Phantom'), findsOneWidget);
    expect(find.textContaining('9WzDXw'), findsOneWidget);
    await tester.tap(find.text('Disconnect'));
    await tester.pump();
    expect(find.text('No wallet connected'), findsOneWidget);
  });

  testWidgets('Profile wallet row shows the saved wallet', (tester) async {
    final phantom = FakePhantom();
    final link = phantom.link();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(body: WalletTile(wallet: link)),
      ),
    );
    await tester.pump();
    expect(find.text('Not connected'), findsOneWidget);
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phantom'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Phantom ·'), findsOneWidget);
  });

  testWidgets('Plans screen lists plans and Buy opens the wallet sheet', (
    tester,
  ) async {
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
    expect(find.text('Pay with Phantom'), findsOneWidget);
  });
}
