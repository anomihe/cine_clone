import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../wallet/key_phrase_wallet.dart';
import '../wallet/solana_rpc.dart';
import '../wallet/wallet_link.dart';
import '../widgets/common.dart';

/// Shortened wallet address for display.
String _shortAddr(String a) =>
    a.length > 12 ? '${a.substring(0, 6)}…${a.substring(a.length - 6)}' : a;

// ---------------------------------------------------------------------------
// Key-phrase wallet card
// ---------------------------------------------------------------------------

/// Connect a Solana wallet by entering a 12 or 24-word recovery key phrase.
/// Phantom / Solflare deep-link remain available as secondary options.
class WalletCard extends StatefulWidget {
  const WalletCard({super.key, this.wallet});
  final WalletLink? wallet;

  @override
  State<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<WalletCard> {
  late final WalletLink _walletLink = widget.wallet ?? WalletLink();
  final _store = KeyPhraseWalletStore();
  final _rpc = SolanaRpc();
  final _phraseCtrl = TextEditingController();

  /// In-memory session (has signing ability).
  KeyPhraseWalletSession? _kpSession;

  /// Persisted info for display when app restarts (no signing).
  String? _persistedAddress;
  String? _persistedMasked;

  /// SOL balance for the connected address (null = loading, -1 = error).
  double? _balance;

  bool _obscure = true;
  bool _busy = false;
  String? _error;

  /// For the "external wallet" section.
  WalletApp? _connecting;
  WalletSession? _extSession;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _phraseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final saved = await _store.load();
    if (mounted && saved != null) {
      setState(() {
        _persistedAddress = saved.address;
        _persistedMasked = saved.maskedPhrase;
      });
      _fetchBalance(saved.address);
    }
    // Also try to restore a deep-link wallet session.
    final ext = await _walletLink.savedSession();
    if (mounted && ext != null && _kpSession == null && _persistedAddress == null) {
      setState(() => _extSession = ext);
      _fetchBalance(ext.address);
    }
  }

  Future<void> _fetchBalance(String address) async {
    if (!mounted) return;
    setState(() => _balance = null); // loading
    final bal = await _rpc.getBalance(address);
    if (mounted) setState(() => _balance = bal);
  }

  Future<void> _connect() async {
    final raw = _phraseCtrl.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = KeyPhraseWalletSession.connect(raw);
      await _store.save(session);
      if (mounted) {
        setState(() {
          _kpSession = session;
          _persistedAddress = session.address;
          _persistedMasked = session.maskedPhrase;
          _phraseCtrl.clear();
        });
        _fetchBalance(session.address);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    await _store.clear();
    if (mounted) {
      setState(() {
        _kpSession = null;
        _persistedAddress = null;
        _persistedMasked = null;
        _balance = null;
      });
    }
  }

  Future<void> _connectExternal(WalletApp app) async {
    setState(() {
      _connecting = app;
      _error = null;
    });
    try {
      final s = await _walletLink.connect(app);
      if (mounted) {
        setState(() => _extSession = s);
        _fetchBalance(s.address);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = null);
    }
  }

  Future<void> _disconnectExternal() async {
    await _walletLink.forget();
    if (mounted) {
      setState(() {
        _extSession = null;
        _balance = null;
      });
    }
  }

  void _useDemo() {
    _phraseCtrl.text = kDemoKeyPhrase;
    setState(() => _error = null);
  }

  bool get _isConnected => _persistedAddress != null;
  bool get _extConnected => _extSession != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row
            Row(
              children: [
                const IconBadge(
                  icon: Icons.account_balance_wallet_outlined,
                  size: 38,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isConnected ? 'Key-phrase Wallet' : 'Connect Wallet',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isConnected
                            ? _shortAddr(_persistedAddress!)
                            : 'Enter your 12 or 24-word recovery phrase.',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                          fontFamily: _isConnected ? 'monospace' : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isConnected)
                  IconButton(
                    tooltip: 'Copy address',
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _persistedAddress!),
                      );
                      if (context.mounted) {
                        showMessage(context, 'Wallet address copied');
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),

            if (_error != null) ...[
              Notice(message: _error!),
              const SizedBox(height: 12),
            ],

            // ---- Connected state ----
            if (_isConnected) ...[
              // Balance row
              _BalanceRow(balance: _balance, onRefresh: () => _fetchBalance(_persistedAddress!)),
              const SizedBox(height: 10),
              if (_persistedMasked != null)
                Text(
                  'Phrase: $_persistedMasked',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _disconnect,
                child: const Text('Disconnect wallet'),
              ),
            ]

            // ---- Disconnected state: key phrase entry ----
            else ...[
              TextField(
                controller: _phraseCtrl,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                maxLines: _obscure ? 1 : 3,
                decoration: InputDecoration(
                  hintText: '12 or 24-word recovery phrase',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show phrase' : 'Hide phrase',
                    icon: Icon(
                      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _connect,
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Connect Wallet'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _busy ? null : _useDemo,
                    child: const Text('Demo'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Divider
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'or connect external wallet',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),

              if (_extConnected) ...[
                Text(
                  '${_extSession!.app.label}: ${_shortAddr(_extSession!.address)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                _BalanceRow(
                  balance: _balance,
                  onRefresh: () => _fetchBalance(_extSession!.address),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _disconnectExternal,
                  child: const Text('Disconnect external wallet'),
                ),
              ] else ...[
                Row(
                  children: [
                    for (final app in WalletApp.values) ...[
                      if (app != WalletApp.values.first) const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _connecting != null
                              ? null
                              : () => _connectExternal(app),
                          child: _connecting == app
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(app.label, maxLines: 1),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _BalanceRow — shows SOL balance with a refresh icon
// ---------------------------------------------------------------------------

class _BalanceRow extends StatelessWidget {
  const _BalanceRow({required this.balance, required this.onRefresh});
  final double? balance;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = balance == null
        ? '…'
        : '${balance!.toStringAsFixed(balance! < 0.001 ? 6 : 4)} SOL';
    return Row(
      children: [
        Icon(Icons.account_balance_wallet, size: 16, color: scheme.primary),
        const SizedBox(width: 6),
        Text(
          'Balance: $text',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 4),
        if (balance == null)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
          )
        else
          InkWell(
            onTap: onRefresh,
            borderRadius: BorderRadius.circular(99),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.refresh_rounded, size: 16, color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// WalletTile — settings row on the Account tab
// ---------------------------------------------------------------------------

/// Settings-list row that shows the connected wallet and opens [WalletScreen].
class WalletTile extends StatefulWidget {
  const WalletTile({super.key, this.wallet});
  final WalletLink? wallet;

  @override
  State<WalletTile> createState() => _WalletTileState();
}

class _WalletTileState extends State<WalletTile> {
  late final WalletLink _walletLink = widget.wallet ?? WalletLink();
  final _store = KeyPhraseWalletStore();
  String? _address;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Prefer key-phrase wallet; fall back to deep-link wallet.
    final kp = await _store.load();
    if (kp != null) {
      if (mounted) setState(() => _address = kp.address);
      return;
    }
    final ext = await _walletLink.savedSession();
    if (mounted) setState(() => _address = ext?.address);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: const IconBadge(
        icon: Icons.account_balance_wallet_outlined,
        size: 38,
      ),
      title: const Text('Wallet'),
      subtitle: Text(
        _address == null ? 'Not connected' : _shortAddr(_address!),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WalletScreen(wallet: widget.wallet),
          ),
        );
        _load();
      },
    );
  }
}

// ---------------------------------------------------------------------------
// WalletScreen — full-page wallet management
// ---------------------------------------------------------------------------

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key, this.wallet});
  final WalletLink? wallet;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          WalletCard(wallet: wallet),
          const SizedBox(height: 16),
          Text(
            'Enter your 12 or 24-word recovery phrase to connect your wallet. '
            'The phrase is used locally to sign transactions and is never sent '
            'to any server. Alternatively, connect Phantom or Solflare via '
            'deep link for the same privacy guarantees.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
