import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

/// Solves the server's SHA-256 Proof-of-Work registration challenge off the UI thread.
class PowSolver {
  /// Finds a counter string such that `SHA-256("$challengeId:$nonce:$counter")`
  /// starts with at least [difficulty] leading zero bits.
  static Future<String> solve({
    required String challengeId,
    required String nonce,
    required int difficulty,
  }) {
    if (difficulty <= 0) return Future.value('0');
    return Isolate.run(
      () => solveSync(
        challengeId: challengeId,
        nonce: nonce,
        difficulty: difficulty,
      ),
    );
  }

  /// Synchronous solver used inside the worker isolate and deterministic unit tests.
  static String solveSync({
    required String challengeId,
    required String nonce,
    required int difficulty,
  }) {
    if (difficulty <= 0) return '0';
    final prefix = '$challengeId:$nonce:';
    var counter = 0;
    while (true) {
      final candidate = counter.toString();
      final digest = sha256.convert(utf8.encode('$prefix$candidate'));
      if (hasLeadingZeroBits(digest.bytes, difficulty)) {
        return candidate;
      }
      counter++;
    }
  }

  /// Checks whether [digestBytes] starts with at least [bits] leading zero bits.
  static bool hasLeadingZeroBits(List<int> digestBytes, int bits) {
    if (bits <= 0) return true;
    final fullBytes = bits ~/ 8;
    final remBits = bits % 8;
    if (fullBytes > digestBytes.length ||
        (fullBytes == digestBytes.length && remBits > 0)) {
      return false;
    }
    for (var i = 0; i < fullBytes; i++) {
      if (digestBytes[i] != 0) return false;
    }
    if (remBits > 0) {
      if ((digestBytes[fullBytes] >> (8 - remBits)) != 0) {
        return false;
      }
    }
    return true;
  }
}
