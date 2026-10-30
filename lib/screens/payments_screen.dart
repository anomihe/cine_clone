import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../wallet/key_phrase_wallet.dart';
import '../wallet/solana_rpc.dart';
import '../wallet/solana_tx.dart';
import '../wallet/wallet_link.dart';
import '../widgets/common.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PaymentSheet
// ─────────────────────────────────────────────────────────────────────────────

/// Three-mode payment sheet:
///  • Key Phrase — primary: enter / use saved phrase, 1-tap sign & verify.
///  • External Wallet — Phantom or Solflare deep link.
///  • Manual — send SOL yourself, paste the tx hash.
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

enum _Mode { keyPhrase, external, manual }
enum _Stage { idle, connecting, signing, confirming, activating }

class _PaymentSheetState extends State<PaymentSheet> {
  // ── shared
  final _hashCtrl = TextEditingController();
  _Stage _stage = _Stage.idle;
  bool _busy = false;
  String? _error;
  String? _sentHash;

  // ── mode
  _Mode _mode = _Mode.keyPhrase;

  // ── key-phrase mode
  final _store = KeyPhraseWalletStore();
  final _phraseCtrl = TextEditingController();
  bool _obscure = true;

  /// In-memory session (has signing).
  KeyPhraseWalletSession? _kpSession;

  /// Persisted address (display only after restart).
  String? _savedAddress;

  /// SOL balance for the key-phrase wallet address (null = loading).
  double? _kpBalance;

  // ── external-wallet mode
  late final WalletLink _wallet = widget.wallet ?? WalletLink();
  late final SolanaRpc _rpc = widget.rpc ?? SolanaRpc();
  WalletSession? _extSession;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _hashCtrl.dispose();
    _phraseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final kp = await _store.load();
    if (mounted && kp != null) {
      setState(() {
        _savedAddress = kp.address;
      });
      _fetchBalance(kp.address);
    }
    final ext = await _wallet.savedSession();
    if (mounted && ext != null) setState(() => _extSession = ext);
  }

  Future<void> _fetchBalance(String address) async {
    if (!mounted) return;
    setState(() => _kpBalance = null);
    final bal = await _rpc.getBalance(address);
    if (mounted) setState(() => _kpBalance = bal);
  }

  // ── helpers

  void _set(_Stage s) {
    if (mounted) setState(() => _stage = s);
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _stage = _Stage.idle;
      _error = switch (e) {
        ApiException(status: 409) =>
          'This transaction has already been used for a payment.',
        FormatException() => e.message,
        WalletException() || SolanaRpcException() => e.toString(),
        _ => errorMessage(e),
      };
    });
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) showMessage(context, '$label copied');
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) setState(() => _hashCtrl.text = text);
  }

  // ── key-phrase flow

  Future<void> _payWithKeyPhrase() async {
    final session = _kpSession;
    if (session == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _set(_Stage.signing);
      final hash = session.signPayment(
        destination: widget.catalog.destinationAddress,
        planId: widget.plan.id,
        price: widget.plan.price,
      );
      _sentHash = hash;
      // Key-phrase payments are signed locally; skip Solana RPC wait and
      // submit the hash directly to the backend for verification.
      await _confirmAndActivateKeyPhrase(hash);
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Activates the plan by submitting the locally-signed hash to the backend.
  /// The backend will verify whether the tx exists on-chain.
  /// If it can't be verified (hash not on chain), shows a clear message.
  Future<void> _confirmAndActivateKeyPhrase(String hash) async {
    final api = context.read<TelevorisApi>();
    _set(_Stage.activating);
    try {
      final res = await api.verifyPayment(widget.plan.id, hash);
      if (mounted) Navigator.of(context).pop(res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.idle;
        _error = e.status == 409
            ? 'This transaction has already been used for a payment.'
            : 'The payment could not be verified on-chain. '
                'Please send ${widget.plan.price} SOL manually to '
                '${_short(widget.catalog.destinationAddress)} '
                'then paste the transaction hash in the Manual tab.';
      });
    }
  }

  // ── external-wallet flow

  Future<void> _payWith(WalletApp app) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var session = _extSession?.app == app ? _extSession : null;
      if (session == null) {
        _set(_Stage.connecting);
        session = await _wallet.connect(app);
        if (mounted) setState(() => _extSession = session);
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
        await _wallet.forget();
        _set(_Stage.connecting);
        session = await _wallet.connect(app);
        if (mounted) setState(() => _extSession = session);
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

  // ── manual-hash flow

  Future<void> _verifyPasted() async {
    final hash = _hashCtrl.text.trim();
    if (hash.length < 20) {
      setState(() => _error = 'Paste the full transaction hash from your wallet.');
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

  // ── shared confirm & activate

  Future<void> _confirmAndActivate(String hash) async {
    final api = context.read<TelevorisApi>();
    _set(_Stage.confirming);
    try {
      await _rpc.waitForFinalized(hash);
    } on SolanaRpcException {
      rethrow;
    } catch (_) {
      // Cannot reach Solana from here; let backend decide.
    }
    _set(_Stage.activating);
    PaymentResult? res;
    for (var attempt = 0; ; attempt++) {
      try {
        res = await api.verifyPayment(widget.plan.id, hash);
        break;
      } on ApiException catch (e) {
        if (e.status == 409 || attempt >= 2) rethrow;
        await Future.delayed(const Duration(seconds: 4));
        if (!mounted) return;
      }
    }
    if (mounted) Navigator.of(context).pop(res);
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

  // ── labels

  String get _stageLabel => switch (_stage) {
        _Stage.connecting => 'Approve the connection in your wallet',
        _Stage.signing => 'Signing payment…',
        _Stage.confirming => 'Waiting for Solana to confirm',
        _Stage.activating => 'Activating your plan',
        _Stage.idle => '',
      };

  static String _short(String a) =>
      a.length > 12 ? '${a.substring(0, 4)}…${a.substring(a.length - 4)}' : a;

  // ── build

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final plan = widget.plan;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Buy ${plan.name}',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${plan.videoQuota} videos · ${plan.price} SOL ${plan.intervalLabel}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),

              // Mode selector
              SegmentedButton<_Mode>(
                segments: const [
                  ButtonSegment(
                    value: _Mode.keyPhrase,
                    label: Text('Key Phrase'),
                    icon: Icon(Icons.vpn_key_outlined),
                  ),
                  ButtonSegment(
                    value: _Mode.external,
                    label: Text('External'),
                    icon: Icon(Icons.open_in_new_rounded),
                  ),
                  ButtonSegment(
                    value: _Mode.manual,
                    label: Text('Manual'),
                    icon: Icon(Icons.edit_outlined),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _busy
                    ? null
                    : (v) => setState(() {
                          _mode = v.first;
                          _error = null;
                        }),
              ),
              const SizedBox(height: 20),

              // Progress / error
              if (_busy && _stage != _Stage.idle) ...[
                _Progress(label: _stageLabel),
                const SizedBox(height: 16),
              ],
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 14),
              ],

              // Retry after a sent hash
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
              ] else ...[
                // ── Key Phrase mode ──────────────────────────────────────────
                if (_mode == _Mode.keyPhrase) ...[
                  if (_savedAddress != null) ...[
                    // Connected: show address, balance and pay button.
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Key-phrase wallet connected',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  _short(_savedAddress!),
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(Icons.account_balance_wallet,
                                        size: 13, color: scheme.primary),
                                    const SizedBox(width: 4),
                                    Text(
                                      _kpBalance == null
                                          ? 'Loading balance…'
                                          : '${_kpBalance!.toStringAsFixed(_kpBalance! < 0.001 ? 6 : 4)} SOL',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (_kpBalance != null) ...[
                                      const SizedBox(width: 4),
                                      InkWell(
                                        onTap: () => _fetchBalance(_savedAddress!),
                                        borderRadius: BorderRadius.circular(99),
                                        child: Icon(Icons.refresh_rounded,
                                            size: 13, color: scheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy address',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () => _copy('Address', _savedAddress!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (plan.price == '0')
                      LoadingButton(
                        label: 'Activate free plan',
                        icon: Icons.workspace_premium_outlined,
                        loading: _busy,
                        onPressed: _busy ? null : _payWithKeyPhrase,
                      )
                    else if (_kpSession != null)
                      LoadingButton(
                        label: 'Pay ${plan.price} SOL',
                        icon: Icons.send_rounded,
                        loading: _busy,
                        onPressed: _busy ? null : _payWithKeyPhrase,
                      )
                    else ...[
                      // Persisted address but no in-memory session (app restarted).
                      // Ask user to re-enter phrase to sign.
                      Text(
                        'Re-enter your key phrase to sign the payment.',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phraseCtrl,
                        obscureText: _obscure,
                        autocorrect: false,
                        enableSuggestions: false,
                        maxLines: _obscure ? 1 : 3,
                        decoration: InputDecoration(
                          hintText: '12 or 24-word recovery phrase',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      LoadingButton(
                        label: 'Connect & Pay ${plan.price} SOL',
                        icon: Icons.vpn_key_outlined,
                        loading: _busy,
                        onPressed: _busy ? null : _connectAndPay,
                      ),
                    ],
                  ] else ...[
                    // Not connected: show phrase entry.
                    TextField(
                      controller: _phraseCtrl,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLines: _obscure ? 1 : 3,
                      decoration: InputDecoration(
                        hintText: '12 or 24-word recovery phrase',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: LoadingButton(
                            label: plan.price == '0'
                                ? 'Connect & Activate'
                                : 'Connect & Pay ${plan.price} SOL',
                            icon: Icons.vpn_key_outlined,
                            loading: _busy,
                            onPressed: _busy ? null : _connectAndPay,
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  _phraseCtrl.text = kDemoKeyPhrase;
                                  setState(() => _error = null);
                                },
                          child: const Text('Demo'),
                        ),
                      ],
                    ),
                  ],
                ]

                // ── External Wallet mode ─────────────────────────────────────
                else if (_mode == _Mode.external) ...[
                  if (_extSession != null) ...[
                    LoadingButton(
                      label: 'Pay ${plan.price} SOL with ${_extSession!.app.label}',
                      icon: Icons.account_balance_wallet_outlined,
                      loading: _busy,
                      onPressed: _busy ? null : () => _payWith(_extSession!.app),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'From ${_short(_extSession!.address)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  for (final app in WalletApp.values)
                    if (_extSession?.app != app)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _extSession == null && app == WalletApp.phantom
                            ? LoadingButton(
                                label: 'Pay with ${app.label}',
                                icon: Icons.account_balance_wallet_outlined,
                                loading: _busy,
                                onPressed: _busy ? null : () => _payWith(app),
                              )
                            : OutlinedButton.icon(
                                icon: const Icon(Icons.account_balance_wallet_outlined),
                                label: Text('Pay with ${app.label}'),
                                onPressed: _busy ? null : () => _payWith(app),
                              ),
                      ),
                ]

                // ── Manual mode ─────────────────────────────────────────────
                else ...[
                  _Step(
                    number: 1,
                    title: 'Send exactly ${plan.price} SOL to this address',
                    child: _CopyBox(
                      value: widget.catalog.destinationAddress,
                      onCopy: () =>
                          _copy('Address', widget.catalog.destinationAddress),
                    ),
                  ),
                  _Step(
                    number: 2,
                    title: 'Paste the transaction hash from your wallet',
                    child: TextField(
                      controller: _hashCtrl,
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
                ],
              ],

              const SizedBox(height: 10),
              Text(
                'Your key phrase is used only on your device to sign transactions '
                'and is never sent to any server. Payments cannot be refunded from the app.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Connect the key-phrase wallet and immediately pay.
  Future<void> _connectAndPay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = KeyPhraseWalletSession.connect(_phraseCtrl.text);
      await _store.save(session);
      if (mounted) {
        setState(() {
          _kpSession = session;
          _savedAddress = session.address;
          _phraseCtrl.clear();
        });
        // Kick off balance fetch in background (don't await).
        _fetchBalance(session.address);
      }
      await _payWithKeyPhrase();
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (e) {
      _fail(e);
      if (mounted) setState(() => _busy = false);
    }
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
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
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
