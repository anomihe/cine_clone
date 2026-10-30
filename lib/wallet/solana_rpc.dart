import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

/// The two Solana JSON-RPC calls the payment flow needs.
class SolanaRpc {
  SolanaRpc({http.Client? client, Uri? endpoint})
    : _client = client ?? http.Client(),
      endpoint = endpoint ?? Uri.parse(AppConfig.solanaRpcUrl);

  final http.Client _client;
  final Uri endpoint;

  Future<dynamic> _call(String method, List<dynamic> params) async {
    final res = await _client
        .post(
          endpoint,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'jsonrpc': '2.0',
            'id': 1,
            'method': method,
            'params': params,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw http.ClientException('Solana network error (${res.statusCode})');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['error'] != null) {
      throw SolanaRpcException(
        (body['error'] as Map?)?['message']?.toString() ?? 'Solana error',
      );
    }
    return body['result'];
  }

  Future<String> latestBlockhash() async {
    final r = await _call('getLatestBlockhash', [
      {'commitment': 'finalized'},
    ]);
    return r['value']['blockhash'] as String;
  }

  /// Returns the SOL balance for [address] in lamports (1 SOL = 1e9 lamports).
  /// Returns 0 on any error so the UI can still display something.
  Future<double> getBalance(String address) async {
    try {
      final r = await _call('getBalance', [
        address,
        {'commitment': 'confirmed'},
      ]);
      final lamports = (r['value'] as num?)?.toInt() ?? 0;
      return lamports / 1e9;
    } catch (_) {
      return 0;
    }
  }

  /// "processed", "confirmed" or "finalized"; null if not seen yet.
  /// Throws if the transaction landed but failed.
  Future<String?> signatureStatus(String signature) async {
    final r = await _call('getSignatureStatuses', [
      [signature],
      {'searchTransactionHistory': true},
    ]);
    final s = (r['value'] as List).first;
    if (s == null) return null;
    if (s['err'] != null) {
      throw SolanaRpcException('The payment failed on Solana.');
    }
    return s['confirmationStatus'] as String?;
  }

  /// Waits until the transaction is finalized, or [timeout] passes.
  Future<bool> waitForFinalized(
    String signature, {
    Duration timeout = const Duration(seconds: 75),
    Duration every = const Duration(seconds: 3),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      try {
        if (await signatureStatus(signature) == 'finalized') return true;
      } on SolanaRpcException {
        rethrow;
      } catch (_) {
        // Network blips: keep waiting.
      }
      await Future.delayed(every);
    }
    return false;
  }
}

class SolanaRpcException implements Exception {
  SolanaRpcException(this.message);
  final String message;
  @override
  String toString() => message;
}
