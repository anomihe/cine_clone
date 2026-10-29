import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../wallet/solana_rpc.dart';
import '../wallet/solana_tx.dart';
import '../wallet/wallet_link.dart';
import '../widgets/common.dart';

/// Buying a plan. The usual way: connect Phantom or Solflare, approve the
/// transfer there, and the app sends the transaction hash to the backend.
/// Paying from any other wallet and pasting the hash still works.
class PaymentSheet extends StatefulWidget {
  const PaymentSheet({
    super.key,
    required this.plan,
    required this.catalog,
    this.wallet,
    this.rpc,
  });
  final Plan plan;
  final PlanCatalog catalog;
  final WalletLink? wallet;
  final SolanaRpc? rpc;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

enum _Stage { idle, connecting, signing, confirming, activating }

class _PaymentSheetState extends State<PaymentSheet> {
  final _hash = TextEditingController();
  late final WalletLink _wallet = widget.wallet ?? WalletLink();
  late final SolanaRpc _rpc = widget.rpc ?? SolanaRpc();
  WalletSession? _session;
  _Stage _stage = _Stage.idle;
  bool _busy = false;
  bool _manual = false;
  String? _error;

  /// Set once the wallet has sent the payment, so a failed check can be
  /// retried without paying twice.
  String? _sentHash;

  @override
  void initState() {
    super.initState();
    _wallet.savedSession().then((s) {
      if (mounted && s != null) setState(() => _session = s);
    });
  }

  @override
  void dispose() {
    _hash.dispose();
    super.dispose();
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) showMessage(context, '$label copied');
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) setState(() => _hash.text = text);
  }

  void _set(_Stage stage) {
    if (mounted) setState(() => _stage = stage);
  }

  Future<void> _payWith(WalletApp app) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var session = _session?.app == app ? _session : null;
      if (session == null) {
        _set(_Stage.connecting);
        session = await _wallet.connect(app);
        if (mounted) setState(() => _session = session);
      }
      _set(_Stage.signing);
      final tx = buildSolTransfer(
        from: session.address,
        to: widget.catalog.destinationAddress,
        lamports: solToLamports(widget.plan.price),
        recentBlockhash: await _rpc.latestBlockhash(),
      );
      String hash;
      try {
        hash = await _wallet.signAndSend(session, tx);
      } on WalletException catch (e) {
        if (e.cancelled) rethrow;
        // A saved session the wallet no longer knows: connect again once.
        await _wallet.forget();
        _set(_Stage.connecting);
        session = await _wallet.connect(app);
        if (mounted) setState(() => _session = session);
        _set(_Stage.signing);
        hash = await _wallet.signAndSend(session, tx);
      }
      _sentHash = hash;
      await _confirmAndActivate(hash);
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkAgain() async {
    final hash = _sentHash;
    if (hash == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _confirmAndActivate(hash);
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndActivate(String hash) async {
    final api = context.read<TelevorisApi>();
    _set(_Stage.confirming);
    try {
      await _rpc.waitForFinalized(hash);
    } on SolanaRpcException {
      rethrow;
    } catch (_) {
      // Can't reach Solana from here; let the backend decide.
    }
    _set(_Stage.activating);
    PaymentResult? res;
    for (var attempt = 0; ; attempt++) {
      try {
        res = await api.verifyPayment(widget.plan.id, hash);
        break;
      } on ApiException catch (e) {
        // The backend may not see a brand new transaction yet.
        if (e.status == 409 || attempt >= 2) rethrow;
        await Future.delayed(const Duration(seconds: 4));
        if (!mounted) return;
      }
    }
    if (mounted) Navigator.of(context).pop(res);
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _stage = _Stage.idle;
      _error = switch (e) {
        ApiException(status: 409) =>
          'This transaction has already been used for a payment.',
        WalletException() || SolanaRpcException() => e.toString(),
        FormatException() =>
          'This plan\'s price or the payment address looks wrong. Contact support.',
        _ => errorMessage(e),
      };
    });
  }

  Future<void> _verifyPasted() async {
    final hash = _hash.text.trim();
    if (hash.length < 20) {
      setState(
        () => _error = 'Paste the full transaction hash from your wallet.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await context.read<TelevorisApi>().verifyPayment(
        widget.plan.id,
        hash,
      );
      if (mounted) Navigator.of(context).pop(res);
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _stageLabel => switch (_stage) {
    _Stage.connecting => 'Approve the connection in your wallet',
    _Stage.signing => 'Approve the payment in your wallet',
    _Stage.confirming => 'Waiting for Solana to confirm',
    _Stage.activating => 'Activating your plan',
    _Stage.idle => '',
  };

  static String _short(String a) =>
      a.length > 12 ? '${a.substring(0, 4)}…${a.substring(a.length - 4)}' : a;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final plan = widget.plan;
    final session = _session;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Buy ${plan.name}',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${plan.videoQuota} videos · ${plan.price} SOL ${plan.intervalLabel}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              if (_busy && _stage != _Stage.idle) ...[
                _Progress(label: _stageLabel),
                const SizedBox(height: 16),
              ],
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 14),
              ],
              if (_sentHash != null && !_busy) ...[
                LoadingButton(
                  label: 'Check payment again',
                  icon: Icons.refresh_rounded,
                  onPressed: _checkAgain,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your wallet already sent ${plan.price} SOL, so you won\'t pay twice.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ] else if (!_manual) ...[
                if (session != null) ...[
                  LoadingButton(
                    label: 'Pay ${plan.price} SOL with ${session.app.label}',
                    icon: Icons.account_balance_wallet_outlined,
                    loading: _busy,
                    onPressed: _busy ? null : () => _payWith(session.app),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'From ${_short(session.address)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                for (final app in WalletApp.values)
                  if (session?.app != app)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: session == null && app == WalletApp.phantom
                          ? LoadingButton(
                              label: 'Pay with ${app.label}',
                              icon: Icons.account_balance_wallet_outlined,
                              loading: _busy,
                              onPressed: _busy ? null : () => _payWith(app),
                            )
                          : OutlinedButton.icon(
                              icon: const Icon(
                                Icons.account_balance_wallet_outlined,
                              ),
                              label: Text('Pay with ${app.label}'),
                              onPressed: _busy ? null : () => _payWith(app),
                            ),
                    ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _manual = true;
                          _error = null;
                        }),
                  child: const Text('Paid from another wallet? Enter the hash'),
                ),
              ] else ...[
                _Step(
                  number: 1,
                  title: 'Send exactly ${plan.price} SOL to this address',
                  child: _CopyBox(
                    value: widget.catalog.destinationAddress,
                    onCopy: () => _copy(
                      'Address',
                      widget.catalog.destinationAddress,
                    ),
                  ),
                ),
                _Step(
                  number: 2,
                  title: 'Paste the transaction hash from your wallet',
                  child: TextField(
                    controller: _hash,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      hintText: 'Transaction hash',
                      suffixIcon: IconButton(
                        tooltip: 'Paste',
                        icon: const Icon(Icons.content_paste),
                        onPressed: _paste,
                      ),
                    ),
                  ),
                ),
                LoadingButton(
                  label: 'Confirm payment',
                  icon: Icons.verified_outlined,
                  loading: _busy,
                  onPressed: _verifyPasted,
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _manual = false;
                          _error = null;
                        }),
                  child: const Text('Pay with Phantom or Solflare instead'),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Televoris never asks for your seed phrase. Your wallet signs the payment, and it is checked on-chain. Payments cannot be refunded from the app.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.child});
  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                child: Text(
                  '$number',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _CopyBox extends StatelessWidget {
  const _CopyBox({required this.value, required this.onCopy});
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Copy address',
            icon: const Icon(Icons.copy_rounded),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------ */

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  late Future<List<Payment>> _future = context
      .read<TelevorisApi>()
      .paymentHistory();

  Future<void> _refresh() async {
    final f = context.read<TelevorisApi>().paymentHistory();
    setState(() => _future = f);
    await f.catchError((_) => <Payment>[]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment history')),
      body: FutureBuilder<List<Payment>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.wifi_off,
              title: 'Could not load payments',
              message: errorMessage(snap.error!),
              action: FilledButton(
                onPressed: _refresh,
                child: const Text('Try again'),
              ),
            );
          }
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No payments yet',
              message: 'Plans you buy will be listed here.',
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const Divider(indent: 16, endIndent: 16),
              itemBuilder: (context, i) {
                final p = items[i];
                final short = p.txHash.length > 16
                    ? '${p.txHash.substring(0, 8)}…${p.txHash.substring(p.txHash.length - 6)}'
                    : p.txHash;
                return ListTile(
                  title: Text(
                    p.planName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${formatDate(p.createdAt, time: true)} · $short',
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${p.amount} SOL',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      StatusPill(
                        label: p.confirmed ? 'Confirmed' : 'Failed',
                        color: p.confirmed ? scheme.success : scheme.error,
                      ),
                    ],
                  ),
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: p.txHash));
                    showMessage(context, 'Transaction hash copied');
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
