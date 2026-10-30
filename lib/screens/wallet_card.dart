import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../wallet/key_phrase_wallet.dart';
import '../wallet/solana_rpc.dart';
import '../widgets/common.dart';
import '../widgets/word_box_phrase_input.dart';

/// Shortened wallet address for display.
String _shortAddr(String a) =>
    a.length > 12 ? '${a.substring(0, 6)}…${a.substring(a.length - 6)}' : a;

// ---------------------------------------------------------------------------
// Key-phrase wallet card
// ---------------------------------------------------------------------------

/// Connect a Solana wallet by entering a 12 or 24-word recovery key phrase.
class WalletCard extends StatefulWidget {
  const WalletCard({super.key, this.wallet});
  final dynamic wallet;

  @override
  State<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<WalletCard> {
  final _store = KeyPhraseWalletStore();
  final _rpc = SolanaRpc();
  String _enteredPhrase = '';
  final _wordBoxKey = GlobalKey<WordBoxPhraseInputState>();

  /// Persisted info for display when app restarts (no signing).
  String? _persistedAddress;
  String? _persistedMasked;

  /// SOL balance for the connected address (null = loading, -1 = error).
  double? _balance;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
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
  }

  Future<void> _fetchBalance(String address) async {
    if (!mounted) return;
    setState(() => _balance = null); // loading
    final bal = await _rpc.getBalance(address);
    if (mounted) setState(() => _balance = bal);
  }

  Future<void> _connect() async {
    final raw = _enteredPhrase.isNotEmpty
        ? _enteredPhrase
        : _wordBoxKey.currentState?.currentPhrase ?? '';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = KeyPhraseWalletSession.connect(raw);
      await _store.save(session);
      if (mounted) {
        setState(() {
          _persistedAddress = session.address;
          _persistedMasked = session.maskedPhrase;
          _enteredPhrase = '';
        });
        _wordBoxKey.currentState?.clearAll();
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
        _persistedAddress = null;
        _persistedMasked = null;
        _balance = null;
      });
    }
  }

  bool get _isConnected => _persistedAddress != null;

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
                        _isConnected ? 'Connected Solana Wallet' : 'Connect Solana Wallet',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isConnected
                            ? _shortAddr(_persistedAddress!)
                            : 'Connect any Solana wallet using your 12 or 24-word recovery phrase.',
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
              WordBoxPhraseInput(
                key: _wordBoxKey,
                onChanged: (p) => setState(() {
                  _enteredPhrase = p;
                  if (_error != null) _error = null;
                }),
              ),
              const SizedBox(height: 14),
              FilledButton(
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
              const SizedBox(height: 10),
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
  final dynamic wallet;

  @override
  State<WalletTile> createState() => _WalletTileState();
}

class _WalletTileState extends State<WalletTile> {
  final _store = KeyPhraseWalletStore();
  String? _address;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kp = await _store.load();
    if (mounted) setState(() => _address = kp?.address);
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
  final dynamic wallet;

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
            'Enter your 12 or 24-word recovery phrase to connect any Solana wallet. '
            'Your recovery phrase is processed locally on your device to sign '
            'transactions securely and is never transmitted to any server.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
