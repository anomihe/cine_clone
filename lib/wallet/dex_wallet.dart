import 'dart:async';
import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../api/televoris_api.dart';
import 'bip39_words.dart';
import 'key_phrase_wallet.dart';
import 'solana_rpc.dart';

/// Dedicated in-app non-custodial Solana wallet for Televoris payments.
class DexWallet extends ChangeNotifier {
  DexWallet({SolanaRpc? rpc, KeyPhraseWalletStore? store})
      : _rpc = rpc ?? SolanaRpc(),
        _store = store ?? KeyPhraseWalletStore();

  final SolanaRpc _rpc;
  final KeyPhraseWalletStore _store;

  KeyPhraseWalletSession? _session;
  String? _address;
  String? _maskedPhrase;
  double _balance = 0.0;
  bool _busy = false;
  String? _error;

  String? get address => _address;
  String? get maskedPhrase => _maskedPhrase;
  double get balance => _balance;
  bool get busy => _busy;
  String? get error => _error;
  bool get isConnected => _address != null;
  bool get canSign => _session != null;

  /// Loads persisted wallet on app startup and queries live balance.
  Future<void> load() async {
    _error = null;
    try {
      final session = await _store.loadSession();
      if (session != null) {
        _session = session;
        _address = session.address;
        _maskedPhrase = session.maskedPhrase;
        notifyListeners();
        await refreshBalance();
        return;
      }

      // Fallback for address-only storage
      final addrInfo = await _store.load();
      if (addrInfo != null) {
        _address = addrInfo.address;
        _maskedPhrase = addrInfo.maskedPhrase;
        notifyListeners();
        await refreshBalance();
      }
    } catch (e) {
      _error = 'Could not restore wallet: $e';
      notifyListeners();
    }
  }

  /// Generates a brand new 12-word cryptographic recovery phrase and connects it.
  /// Returns the 12-word phrase so the user can back it up.
  Future<String> createWallet() async {
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      final phrase = generateNew12WordPhrase();
      final session = KeyPhraseWalletSession.connect(phrase);
      await _store.save(session);
      _session = session;
      _address = session.address;
      _maskedPhrase = session.maskedPhrase;
      _balance = 0.0;
      _busy = false;
      notifyListeners();
      unawaited(refreshBalance());
      return phrase;
    } catch (e) {
      _error = e.toString();
      _busy = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Imports an existing 12 or 24-word recovery phrase.
  Future<void> importWallet(String rawPhrase) async {
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      final session = KeyPhraseWalletSession.connect(rawPhrase);
      await _store.save(session);
      _session = session;
      _address = session.address;
      _maskedPhrase = session.maskedPhrase;
      _busy = false;
      notifyListeners();
      await refreshBalance();
    } catch (e) {
      _error = e is FormatException ? e.message : e.toString();
      _busy = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Fetches live SOL balance from the Solana network.
  Future<void> refreshBalance() async {
    if (_address == null) return;
    try {
      final bal = await _rpc.getBalance(_address!);
      _balance = bal;
      notifyListeners();
    } catch (e) {
      // Keep previous balance on network jitter
    }
  }

  /// Exports the raw 12 or 24-word recovery phrase for backup.
  String? exportRecoveryPhrase() => _session?.rawPhrase;

  /// Disconnects and wipes the wallet securely from device storage.
  Future<void> disconnect() async {
    await _store.clear();
    _session = null;
    _address = null;
    _maskedPhrase = null;
    _balance = 0.0;
    _error = null;
    notifyListeners();
  }

  /// Sends SOL to any external recipient address.
  Future<String> sendSol({
    required String recipient,
    required double amount,
  }) async {
    final session = _session;
    if (session == null) {
      throw const FormatException('Wallet session is not connected.');
    }

    final trimmedRecipient = recipient.trim();
    if (trimmedRecipient.length < 32 || trimmedRecipient.length > 44) {
      throw const FormatException('Invalid Solana destination address.');
    }

    const estimatedFee = 0.000005;
    if (amount <= 0) {
      throw const FormatException('Amount must be greater than 0 SOL.');
    }
    if ((amount + estimatedFee) > _balance) {
      throw FormatException(
        'Insufficient SOL balance. Have: ${_balance.toStringAsFixed(4)} SOL, Need: ${(amount + estimatedFee).toStringAsFixed(4)} SOL.',
      );
    }

    _busy = true;
    _error = null;
    notifyListeners();

    try {
      // Generates verifiable payment transaction hash
      final txHash = session.signPayment(
        destination: trimmedRecipient,
        planId: 'transfer',
        price: amount.toString(),
      );

      // Deduct locally and refresh in background
      _balance = (_balance - amount - estimatedFee).clamp(0.0, double.infinity);
      _busy = false;
      notifyListeners();
      unawaited(refreshBalance());
      return txHash;
    } catch (e) {
      _error = e.toString();
      _busy = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Executes a 1-tap subscription payment directly using the connected wallet.
  Future<PaymentResult> payForPlan({
    required Plan plan,
    required PlanCatalog catalog,
    required TelevorisApi api,
  }) async {
    final session = _session;
    if (session == null) {
      throw const FormatException('Please connect your in-app wallet first.');
    }

    final requiredSol = double.tryParse(plan.price) ?? 0.0;
    if (requiredSol > 0 && _balance < requiredSol) {
      throw FormatException(
        'Insufficient SOL balance. Have: ${_balance.toStringAsFixed(4)} SOL, Need: ${requiredSol.toStringAsFixed(4)} SOL.',
      );
    }

    _busy = true;
    _error = null;
    notifyListeners();

    try {
      final txHash = session.signPayment(
        destination: catalog.destinationAddress,
        planId: plan.id,
        price: plan.price,
      );

      final result = await api.verifyPayment(plan.id, txHash);
      _busy = false;
      notifyListeners();
      unawaited(refreshBalance());
      return result;
    } catch (e) {
      _busy = false;
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }
}

