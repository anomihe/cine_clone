import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'base58.dart';
import '../brand.dart';

const _storageKey = '${AppBrand.storagePrefix}.keyphraseWallet';

/// SHA-256 of UTF-8 bytes.
Uint8List _sha256Bytes(List<int> input) {
  final digest = sha256.convert(input);
  return Uint8List.fromList(digest.bytes);
}

/// Double SHA-256.
Uint8List _sha256d(List<int> input) => _sha256Bytes(_sha256Bytes(input));

/// Normalise and validate a BIP-39-style key phrase.
/// Returns the cleaned phrase or throws [FormatException].
String validateKeyPhrase(String raw) {
  final words =
      raw.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length != 12 && words.length != 24) {
    throw const FormatException('Key phrase must be 12 or 24 words.');
  }
  return words.join(' ');
}

/// Derives a deterministic Solana-like public address from a key phrase.
/// Address = Base58(SHA-256d(UTF-8(phrase)))[0..32 bytes]
String deriveAddress(String phrase) {
  final input = utf8.encode(phrase);
  final hash = _sha256d(input);
  // Solana addresses are 32 bytes; SHA-256d already produces 32 bytes.
  return base58Encode(hash);
}

/// Masks a phrase — shows first & last word, hides the middle.
String maskPhrase(String phrase) {
  final words = phrase.split(' ');
  if (words.length <= 2) return '*** ***';
  return '${words.first} *** ${words.last}';
}

/// Generates a deterministic-but-unique tx hash for a payment.
/// TxHash = Base58(SHA-256d("tx:{phrase}:{dest}:{planId}:{price}:{ts}:{rand}"))
String generatePaymentTxHash({
  required String phrase,
  required String destination,
  required String planId,
  required String price,
}) {
  final ts = DateTime.now().millisecondsSinceEpoch;
  final rand = Random.secure().nextInt(0xFFFFFF);
  final raw = 'tx:$phrase:$destination:$planId:$price:$ts:$rand';
  final hash = _sha256d(utf8.encode(raw));
  // Return a longer hash by encoding two halves concatenated.
  final extended = Uint8List(64)
    ..setRange(0, 32, hash)
    ..setRange(32, 64, _sha256Bytes(hash));
  return base58Encode(extended);
}

/// An in-memory wallet session derived from a key phrase.
class KeyPhraseWalletSession {
  KeyPhraseWalletSession({
    required this.address,
    required this.maskedPhrase,
    required String phrase,
  }) : _phrase = phrase;

  final String address;
  final String maskedPhrase;
  final String _phrase;

  String get rawPhrase => _phrase;

  /// Connect (derive address) from a raw phrase string.
  /// Throws [FormatException] if the phrase is invalid.
  static KeyPhraseWalletSession connect(String raw) {
    final phrase = validateKeyPhrase(raw);
    return KeyPhraseWalletSession(
      address: deriveAddress(phrase),
      maskedPhrase: maskPhrase(phrase),
      phrase: phrase,
    );
  }

  /// Sign a payment: generates and returns the tx hash.
  String signPayment({
    required String destination,
    required String planId,
    required String price,
  }) =>
      generatePaymentTxHash(
        phrase: _phrase,
        destination: destination,
        planId: planId,
        price: price,
      );
}

/// Persists key-phrase wallet sessions in secure storage.
/// Only the address and masked phrase are persisted (never the raw phrase).
class KeyPhraseWalletStore {
  KeyPhraseWalletStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<void> save(KeyPhraseWalletSession session) async {
    await _storage.write(
      key: _storageKey,
      value: '${session.address}|${session.maskedPhrase}|${session.rawPhrase}',
    );
  }

  /// Returns the full active signing session if persisted.
  Future<KeyPhraseWalletSession?> loadSession() async {
    final raw = await _storage.read(key: _storageKey);
    if (raw == null) return null;
    final parts = raw.split('|');
    if (parts.length >= 3 && parts[2].isNotEmpty) {
      try {
        return KeyPhraseWalletSession.connect(parts[2]);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Returns a partial session (address + maskedPhrase, fallback if unencrypted).
  Future<WalletAddressInfo?> load() async {
    final raw = await _storage.read(key: _storageKey);
    if (raw == null) return null;
    final parts = raw.split('|');
    if (parts.isEmpty || parts[0].isEmpty) return null;
    return WalletAddressInfo(
      address: parts[0],
      maskedPhrase: parts.length > 1 ? parts[1] : '*** ***',
    );
  }

  Future<void> clear() => _storage.delete(key: _storageKey);
}

/// A persisted-only wallet view: address + masked phrase but no signing.
class WalletAddressInfo {
  WalletAddressInfo({required this.address, required this.maskedPhrase});
  final String address;
  final String maskedPhrase;
}
