import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../wallet/wallet_link.dart';
import '../widgets/common.dart';

/// Connect Phantom or Solflare from the Account tab, so paying for a plan
/// later is one tap. The app only ever holds the wallet's public address.
class WalletCard extends StatefulWidget {
  const WalletCard({super.key, this.wallet});
  final WalletLink? wallet;

  @override
  State<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<WalletCard> {
  late final WalletLink _wallet = widget.wallet ?? WalletLink();
  WalletSession? _session;
  WalletApp? _connecting;
  String? _error;

  @override
  void initState() {
    super.initState();
    _wallet.savedSession().then((s) {
      if (mounted) setState(() => _session = s);
    });
  }

  Future<void> _connect(WalletApp app) async {
    setState(() {
      _connecting = app;
      _error = null;
    });
    try {
      final s = await _wallet.connect(app);
      if (mounted) setState(() => _session = s);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = null);
    }
  }

  Future<void> _disconnect() async {
    await _wallet.forget();
    if (mounted) setState(() => _session = null);
  }

  static String _short(String a) =>
      a.length > 12 ? '${a.substring(0, 6)}…${a.substring(a.length - 6)}' : a;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = _session;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                        s == null ? 'No wallet connected' : s.app.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s == null
                            ? 'Connect a Solana wallet to pay for plans.'
                            : _short(s.address),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                          fontFamily: s == null ? null : 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                if (s != null)
                  IconButton(
                    tooltip: 'Copy address',
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: s.address));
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
            if (s == null)
              Row(
                children: [
                  for (final app in WalletApp.values) ...[
                    if (app != WalletApp.values.first) const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _connecting != null
                            ? null
                            : () => _connect(app),
                        child: _connecting == app
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(app.label, maxLines: 1),
                      ),
                    ),
                  ],
                ],
              )
            else
              OutlinedButton(
                onPressed: _disconnect,
                child: const Text('Disconnect'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Settings row on the Profile tab: shows the connected wallet, if any,
/// and opens [WalletScreen].
class WalletTile extends StatefulWidget {
  const WalletTile({super.key, this.wallet});
  final WalletLink? wallet;

  @override
  State<WalletTile> createState() => _WalletTileState();
}

class _WalletTileState extends State<WalletTile> {
  late final WalletLink _wallet = widget.wallet ?? WalletLink();
  WalletSession? _session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _wallet.savedSession();
    if (mounted) setState(() => _session = s);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = _session;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: const IconBadge(
        icon: Icons.account_balance_wallet_outlined,
        size: 38,
      ),
      title: const Text('Wallet'),
      subtitle: Text(
        s == null
            ? 'Not connected'
            : '${s.app.label} · ${_WalletCardState._short(s.address)}',
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => WalletScreen(wallet: _wallet)),
        );
        _load();
      },
    );
  }
}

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
            'The connected wallet is used whenever you buy or renew a plan. '
            'Televoris only keeps its public address and never asks for your seed phrase.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
