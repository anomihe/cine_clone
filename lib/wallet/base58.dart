import 'dart:typed_data';

const _alphabet = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';

/// Bitcoin-style base58, which Solana uses for keys, hashes and signatures.
String base58Encode(List<int> bytes) {
  var zeros = 0;
  while (zeros < bytes.length && bytes[zeros] == 0) {
    zeros++;
  }
  var value = BigInt.zero;
  for (final b in bytes) {
    value = (value << 8) | BigInt.from(b);
  }
  final out = StringBuffer();
  final base = BigInt.from(58);
  final chars = <String>[];
  while (value > BigInt.zero) {
    chars.add(_alphabet[(value % base).toInt()]);
    value = value ~/ base;
  }
  for (var i = 0; i < zeros; i++) {
    out.write('1');
  }
  out.writeAll(chars.reversed);
  return out.toString();
}

Uint8List base58Decode(String input) {
  final s = input.trim();
  var zeros = 0;
  while (zeros < s.length && s[zeros] == '1') {
    zeros++;
  }
  var value = BigInt.zero;
  final base = BigInt.from(58);
  for (final c in s.split('')) {
    final i = _alphabet.indexOf(c);
    if (i < 0) throw FormatException('Not a base58 string', input);
    value = value * base + BigInt.from(i);
  }
  final bytes = <int>[];
  while (value > BigInt.zero) {
    bytes.add((value & BigInt.from(0xff)).toInt());
    value = value >> 8;
  }
  return Uint8List.fromList([
    ...List.filled(zeros, 0),
    ...bytes.reversed,
  ]);
}
