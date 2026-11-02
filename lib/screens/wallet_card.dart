import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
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

/// Connect any wallet by entering its 12 or 24-word recovery phrase.
class WalletCard extends StatefulWidget {
  const WalletCard({super.key, this.wallet});
  final dynamic wallet;

  @override
  State<WalletCard> createState() => _WalletCardState();
}

enum _WalletEntryMode { importWallet, createNew }

class _WalletCardState extends State<WalletCard> {
  final _store = KeyPhraseWalletStore();
  final _rpc = SolanaRpc();
  String _enteredPhrase = '';
  final _wordBoxKey = GlobalKey<WordBoxPhraseInputState>();

  _WalletEntryMode _entryMode = _WalletEntryMode.importWallet;
  String? _generatedPhrase;
  bool _copied = false;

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

  void _ensureGenerated() {
    _generatedPhrase ??= generateRecoveryPhrase(wordCount: 12);
  }

  void _regenerate() {
    setState(() {
      _generatedPhrase = generateRecoveryPhrase(wordCount: 12);
      _copied = false;
    });
  }

  Future<void> _copyGenerated() async {
    if (_generatedPhrase == null) return;
    await Clipboard.setData(ClipboardData(text: _generatedPhrase!));
    if (!mounted) return;
    setState(() => _copied = true);
    showMessage(context, '12-word recovery phrase copied');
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

  Future<void> _connectPhrase(String raw) async {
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
          _generatedPhrase = null;
          _copied = false;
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

  Future<void> _connect() async {
    final raw = _enteredPhrase.isNotEmpty
        ? _enteredPhrase
        : _wordBoxKey.currentState?.currentPhrase ?? '';
    await _connectPhrase(raw);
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header banner ──────────────────────────────────────────────
          if (_isConnected)
            // Connected: gradient banner
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              decoration: BoxDecoration(gradient: scheme.brandGradient),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Connected Wallet',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _shortAddr(_persistedAddress!),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy address',
                    icon: const Icon(
                      Icons.copy_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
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
            )
          else
            // Disconnected: plain header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Row(
                children: [
                  const IconBadge(
                    icon: Icons.account_balance_wallet_outlined,
                    size: 42,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Connect Wallet',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Enter your 12 or 24-word recovery phrase.',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // ── Body ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Notice(message: _error!),
                  const SizedBox(height: 12),
                ],

                // ---- Connected state ----
                if (_isConnected) ...[
                  _BalanceRow(
                    balance: _balance,
                    onRefresh: () => _fetchBalance(_persistedAddress!),
                  ),
                  if (_persistedMasked != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Phrase: $_persistedMasked',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _disconnect,
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: const Text('Disconnect wallet'),
                  ),
                ]
                // ---- Disconnected state ----
                else ...[
                  // Mode toggle: Import vs Create
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(Radii.md),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _entryMode = _WalletEntryMode.importWallet;
                              _error = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color:
                                    _entryMode == _WalletEntryMode.importWallet
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(Radii.sm),
                              ),
                              child: Center(
                                child: Text(
                                  'Import Phrase',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight:
                                        _entryMode ==
                                            _WalletEntryMode.importWallet
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color:
                                        _entryMode ==
                                            _WalletEntryMode.importWallet
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              _ensureGenerated();
                              setState(() {
                                _entryMode = _WalletEntryMode.createNew;
                                _error = null;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _entryMode == _WalletEntryMode.createNew
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(Radii.sm),
                              ),
                              child: Center(
                                child: Text(
                                  'Create New',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight:
                                        _entryMode == _WalletEntryMode.createNew
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color:
                                        _entryMode == _WalletEntryMode.createNew
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_entryMode == _WalletEntryMode.createNew) ...[
                    // Generated words preview
                    Builder(
                      builder: (context) {
                        _ensureGenerated();
                        final words = _generatedPhrase!.split(' ');
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Your Recovery Phrase',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('New phrase'),
                                  onPressed: _regenerate,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: words.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: 3.2,
                                  ),
                              itemBuilder: (context, index) => Container(
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest
                                      .withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: scheme.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  children: [
                                    Text(
                                      '${index + 1}.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: scheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      words[index],
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _copyGenerated,
                              icon: Icon(
                                _copied
                                    ? Icons.check_circle_outline
                                    : Icons.copy_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _copied
                                    ? 'Copied to clipboard'
                                    : 'Copy 12 words',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: scheme.warning.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(Radii.md),
                                border: Border.all(
                                  color: scheme.warning.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 18,
                                    color: scheme.warning,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Write these 12 words down and save them in a safe place. You need them to recover your wallet.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurface,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: _busy
                                    ? null
                                    : () => _connectPhrase(_generatedPhrase!),
                                child: _busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Save & Connect Wallet',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ] else ...[
                    // Import phrase
                    WordBoxPhraseInput(
                      key: _wordBoxKey,
                      onChanged: (p) => setState(() {
                        _enteredPhrase = p;
                        if (_error != null) _error = null;
                      }),
                    ),
                    const SizedBox(height: 14),
                    // Security note
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 16,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your recovery phrase stays on this device and is never sent to any server.',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _busy ? null : _connect,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Connect Wallet',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_rounded,
            size: 16,
            color: scheme.primary,
          ),
          const SizedBox(width: 8),
          Text(
            'Balance: $text',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          if (balance == null)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.primary,
              ),
            )
          else
            InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(99),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.refresh_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [WalletCard(wallet: wallet)],
        ),
      ),
    );
  }
}
