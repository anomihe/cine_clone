import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pinenacl/x25519.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import 'base58.dart';

/// Wallet apps that speak the Phantom deep link protocol. The app never sees
/// a seed phrase or private key: the wallet signs and sends the payment and
/// hands back only the transaction signature (the hash).
enum WalletApp {
  phantom('Phantom', 'https://phantom.app/ul/v1', 'phantom_encryption_public_key'),
  solflare('Solflare', 'https://solflare.com/ul/v1', 'solflare_encryption_public_key');

  const WalletApp(this.label, this.baseUrl, this.keyParam);
  final String label;
  final String baseUrl;
  final String keyParam;
}

/// A connected wallet: its address plus what is needed to ask it to sign.
class WalletSession {
  WalletSession({
    required this.app,
    required this.address,
    required this.session,
    required this.walletKey,
    required this.dappSecret,
  });

  final WalletApp app;
  final String address;
  final String session;
  final Uint8List walletKey;
  final Uint8List dappSecret;

  Map<String, String> toJson() => {
    'app': app.name,
    'address': address,
    'session': session,
    'walletKey': base58Encode(walletKey),
    'dappSecret': base58Encode(dappSecret),
  };

  static WalletSession? fromJson(Map<String, dynamic> j) {
    try {
      return WalletSession(
        app: WalletApp.values.byName(j['app'] as String),
        address: j['address'] as String,
        session: j['session'] as String,
        walletKey: base58Decode(j['walletKey'] as String),
        dappSecret: base58Decode(j['dappSecret'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}

class WalletException implements Exception {
  WalletException(this.message, {this.cancelled = false});
  final String message;
  final bool cancelled;
  @override
  String toString() => message;
}

typedef UrlOpener = Future<bool> Function(Uri uri);

/// Talks to the wallet app through deep links and waits for its redirect
/// back to `televoris://wallet/...`.
class WalletLink {
  WalletLink({
    UrlOpener? open,
    Stream<Uri>? redirects,
    FlutterSecureStorage? storage,
    this.timeout = const Duration(minutes: 3),
  }) : _open = open ?? _launch,
       _redirects = redirects,
       _storage = storage ?? const FlutterSecureStorage();

  static const redirectScheme = 'televoris';
  static const redirectHost = 'wallet';
  static const _storageKey = 'televoris.wallet';

  final UrlOpener _open;
  final FlutterSecureStorage _storage;
  final Duration timeout;
  Stream<Uri>? _redirects;

  static Future<bool> _launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  Stream<Uri> get _links => _redirects ??= AppLinks().uriLinkStream;

  Uri _redirect(String path) => Uri(
    scheme: redirectScheme,
    host: redirectHost,
    path: '/$path',
  );

  Future<WalletSession?> savedSession() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null) return null;
      return WalletSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> forget() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }

  /// Opens [uri] in the wallet and returns the redirect's query parameters.
  Future<Map<String, String>> _roundTrip(Uri uri, String path) async {
    final reply = _links
        .firstWhere(
          (u) =>
              u.scheme == redirectScheme &&
              u.host == redirectHost &&
              u.path == '/$path',
        )
        .timeout(
          timeout,
          onTimeout: () =>
              throw WalletException('The wallet did not answer. Try again.'),
        );
    final opened = await _open(uri);
    if (!opened) {
      reply.ignore();
      throw WalletException(
        'Could not open ${uri.host.contains('solflare') ? 'Solflare' : 'Phantom'}. Is it installed?',
      );
    }
    final params = (await reply).queryParameters;
    if (params.containsKey('errorCode')) {
      final code = params['errorCode'];
      throw WalletException(
        code == '4001'
            ? 'You cancelled in the wallet.'
            : params['errorMessage'] ?? 'The wallet returned an error ($code).',
        cancelled: code == '4001',
      );
    }
    return params;
  }

  Map<String, dynamic> _decrypt(
    Uint8List walletKey,
    Uint8List dappSecret,
    Map<String, String> params,
  ) {
    try {
      final box = Box(
        myPrivateKey: PrivateKey(dappSecret),
        theirPublicKey: PublicKey(walletKey),
      );
      final plain = box.decrypt(
        ByteList(base58Decode(params['data']!)),
        nonce: base58Decode(params['nonce']!),
      );
      return jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
    } catch (_) {
      throw WalletException('Could not read the wallet\'s reply. Try again.');
    }
  }

  Future<WalletSession> connect(WalletApp app) async {
    final secret = PrivateKey.generate();
    final uri = Uri.parse('${app.baseUrl}/connect').replace(
      queryParameters: {
        'app_url': AppConfig.websiteUrl,
        'dapp_encryption_public_key': base58Encode(secret.publicKey.asTypedList),
        'redirect_link': _redirect('connected').toString(),
        'cluster': AppConfig.solanaCluster,
      },
    );
    final params = await _roundTrip(uri, 'connected');
    final keyB58 = params[app.keyParam] ?? params.entries
        .firstWhere(
          (e) => e.key.endsWith('_encryption_public_key'),
          orElse: () => throw WalletException('The wallet did not connect.'),
        )
        .value;
    final walletKey = base58Decode(keyB58);
    final dappSecret = secret.asTypedList;
    final data = _decrypt(walletKey, dappSecret, params);
    final session = WalletSession(
      app: app,
      address: data['public_key'] as String,
      session: data['session'] as String,
      walletKey: walletKey,
      dappSecret: dappSecret,
    );
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode(session.toJson()),
      );
    } catch (_) {}
    return session;
  }

  /// Asks the wallet to sign and send [transaction]; returns its signature,
  /// which is the transaction hash the backend verifies.
  Future<String> signAndSend(WalletSession s, Uint8List transaction) async {
    final box = Box(
      myPrivateKey: PrivateKey(s.dappSecret),
      theirPublicKey: PublicKey(s.walletKey),
    );
    final nonce = PineNaClUtils.randombytes(24);
    final payload = box.encrypt(
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'transaction': base58Encode(transaction),
            'session': s.session,
          }),
        ),
      ),
      nonce: nonce,
    );
    final uri = Uri.parse('${s.app.baseUrl}/signAndSendTransaction').replace(
      queryParameters: {
        'dapp_encryption_public_key': base58Encode(
          PrivateKey(s.dappSecret).publicKey.asTypedList,
        ),
        'nonce': base58Encode(nonce),
        'redirect_link': _redirect('signed').toString(),
        'payload': base58Encode(payload.cipherText.asTypedList),
      },
    );
    final params = await _roundTrip(uri, 'signed');
    final data = _decrypt(s.walletKey, s.dappSecret, params);
    final sig = data['signature'] as String?;
    if (sig == null || sig.isEmpty) {
      throw WalletException('The wallet did not send the payment.');
    }
    return sig;
  }
}
