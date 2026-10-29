import 'dart:typed_data';

import 'base58.dart';

const lamportsPerSol = 1000000000;

/// Turns a SOL amount such as "0.5" into lamports without floating point.
BigInt solToLamports(String sol) {
  final s = sol.trim();
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(s)) {
    throw FormatException('Not a SOL amount', sol);
  }
  final parts = s.split('.');
  var frac = parts.length > 1 ? parts[1] : '';
  if (frac.length > 9) {
    if (frac.substring(9).replaceAll('0', '').isNotEmpty) {
      throw FormatException('More than 9 decimals', sol);
    }
    frac = frac.substring(0, 9);
  }
  return BigInt.parse(parts[0]) * BigInt.from(lamportsPerSol) +
      BigInt.parse(frac.padRight(9, '0'));
}

Uint8List _publicKey(String b58, String what) {
  final key = base58Decode(b58);
  if (key.length != 32) throw FormatException('Bad $what address', b58);
  return key;
}

List<int> _compactU16(int n) {
  final out = <int>[];
  var v = n;
  while (true) {
    var byte = v & 0x7f;
    v >>= 7;
    if (v == 0) {
      out.add(byte);
      return out;
    }
    out.add(byte | 0x80);
  }
}

/// An unsigned legacy transaction that moves [lamports] from [from] to [to]
/// with the System Program. The wallet signs and sends it.
Uint8List buildSolTransfer({
  required String from,
  required String to,
  required BigInt lamports,
  required String recentBlockhash,
}) {
  final payer = _publicKey(from, 'wallet');
  final dest = _publicKey(to, 'destination');
  final blockhash = _publicKey(recentBlockhash, 'blockhash');
  if (lamports <= BigInt.zero) {
    throw ArgumentError.value(lamports, 'lamports', 'must be above zero');
  }

  final data = ByteData(12)
    ..setUint32(0, 2, Endian.little) // SystemInstruction::Transfer
    ..setUint64(4, lamports.toInt(), Endian.little);

  final message = <int>[
    1, 0, 1, // header: 1 signer, 0 read-only signers, 1 read-only account
    ..._compactU16(3),
    ...payer,
    ...dest,
    ...List.filled(32, 0), // System Program
    ...blockhash,
    ..._compactU16(1),
    2, // program index
    ..._compactU16(2), 0, 1,
    ..._compactU16(12), ...data.buffer.asUint8List(),
  ];

  return Uint8List.fromList([
    ..._compactU16(1),
    ...List.filled(64, 0), // signature slot the wallet fills in
    ...message,
  ]);
}
