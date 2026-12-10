import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../wallet/dex_wallet.dart';
import '../widgets/common.dart';
import '../brand.dart';

class DexWalletScreen extends StatefulWidget {
  const DexWalletScreen({super.key, this.onOpenPlans});

  final VoidCallback? onOpenPlans;

  @override
  State<DexWalletScreen> createState() => _DexWalletScreenState();
}

class _DexWalletScreenState extends State<DexWalletScreen> {
  String _short(String a) =>
      a.length > 10 ? '${a.substring(0, 5)}…${a.substring(a.length - 5)}' : a;

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    showMessage(context, '$label copied to clipboard');
  }

  void _showCreateWalletDialog(BuildContext context, String phrase) {
    final words = phrase.split(' ');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(Icons.key_rounded, color: Brand.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Your 12-Word Recovery Phrase',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Write these words down in exact order and store them safely. This is the only way to recover your funds.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(words.length, (i) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: scheme.outline.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        '${i + 1}. ${words[i]}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copy('Seed phrase', phrase),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy Phrase'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Brand.accentStrong,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('I Have Saved It'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showImportWalletDialog(BuildContext context) {
    final ctrl = TextEditingController();
    String? localError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final scheme = Theme.of(ctx).colorScheme;
            final bottomPadding = MediaQuery.of(ctx).viewInsets.bottom;

            return Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border.all(color: scheme.outlineVariant),
              ),
              padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Import Solana Seed Phrase',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Paste your 12 or 24-word recovery phrase separated by spaces.',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'e.g. abandon talent access...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.paste_rounded),
                        tooltip: 'Paste from clipboard',
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          if (data?.text != null) {
                            setSheetState(() => ctrl.text = data!.text!.trim());
                          }
                        },
                      ),
                    ),
                  ),
                  if (localError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      localError!,
                      style: const TextStyle(color: Brand.danger, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () async {
                      final phrase = ctrl.text.trim();
                      try {
                        await context.read<DexWallet>().importWallet(phrase);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          showMessage(context, 'Wallet imported successfully!');
                        }
                      } catch (e) {
                        setSheetState(() {
                          localError = e is FormatException
                              ? e.message
                              : e.toString();
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Brand.accentStrong,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Import Wallet',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showReceiveSheet(BuildContext context, String address) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(
                    Icons.arrow_downward_rounded,
                    color: Brand.success,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Receive Solana (SOL)',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Send SOL from Phantom, Solflare, Coinbase, Binance or any exchange to this address.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    SelectableText(
                      address,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _copy('Solana address', address),
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copy Address'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Brand.accentStrong,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSendSheet(BuildContext context, DexWallet wallet) {
    final addrCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String? localError;
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final scheme = Theme.of(ctx).colorScheme;
            final bottomPadding = MediaQuery.of(ctx).viewInsets.bottom;

            return Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border.all(color: scheme.outlineVariant),
              ),
              padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(
                        Icons.arrow_upward_rounded,
                        color: Brand.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Send Solana (SOL)',
                        style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: addrCtrl,
                    decoration: InputDecoration(
                      labelText: 'Recipient Address',
                      hintText: 'Base58 Solana address',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.paste_rounded),
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          if (data?.text != null) {
                            setSheetState(
                              () => addrCtrl.text = data!.text!.trim(),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Amount (SOL)',
                      hintText: '0.00',
                      suffixIcon: TextButton(
                        onPressed: () {
                          final maxAmount = (wallet.balance - 0.000005).clamp(
                            0.0,
                            999999.0,
                          );
                          setSheetState(() {
                            amountCtrl.text = maxAmount.toStringAsFixed(4);
                          });
                        },
                        child: const Text('MAX'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Available: ${wallet.balance.toStringAsFixed(4)} SOL • Network fee: ~0.000005 SOL',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  if (localError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      localError!,
                      style: const TextStyle(color: Brand.danger, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: isSending
                        ? null
                        : () async {
                            final recipient = addrCtrl.text.trim();
                            final amount =
                                double.tryParse(amountCtrl.text.trim()) ?? 0.0;

                            setSheetState(() {
                              isSending = true;
                              localError = null;
                            });

                            try {
                              final txHash = await wallet.sendSol(
                                recipient: recipient,
                                amount: amount,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                showMessage(
                                  context,
                                  'Sent ${amount.toStringAsFixed(4)} SOL! Tx: ${_short(txHash)}',
                                );
                              }
                            } catch (e) {
                              setSheetState(() {
                                isSending = false;
                                localError = e is FormatException
                                    ? e.message
                                    : e.toString();
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Brand.accentStrong,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: isSending
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Confirm & Send',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<DexWallet>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Brand.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Solana',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: wallet.refreshBalance,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            if (!wallet.isConnected) ...[
              // Unconnected State
              _UnconnectedHero(
                onCreate: () async {
                  try {
                    final phrase = await wallet.createWallet();
                    if (context.mounted) {
                      _showCreateWalletDialog(context, phrase);
                    }
                  } catch (e) {
                    if (context.mounted) showMessage(context, e.toString());
                  }
                },
                onImport: () => _showImportWalletDialog(context),
              ),
            ] else ...[
              // Connected State Hero Balance Card
              _BalanceHeroCard(
                wallet: wallet,
                onCopyAddress: () => _copy('Address', wallet.address!),
                onRefresh: wallet.refreshBalance,
              ),

              const SizedBox(height: 20),

              // Action Buttons: Send & Receive
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _showReceiveSheet(context, wallet.address!),
                      icon: const Icon(Icons.arrow_downward_rounded),
                      label: const Text('Receive SOL'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Brand.accentStrong,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showSendSheet(context, wallet),
                      icon: const Icon(Icons.arrow_upward_rounded),
                      label: const Text('Send SOL'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Radii.md),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 1-Tap Subscription Ready Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(Radii.lg),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Brand.warning,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '1-Tap Subscription Checkout',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This wallet is connected directly to ${AppBrand.name}. Fund your balance with SOL to unlock Creator, Pro, or Studio subscriptions in 1 tap without pasting transaction hashes.',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: widget.onOpenPlans,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: scheme.surfaceContainerHigh,
                        foregroundColor: scheme.onSurface,
                        elevation: 0,
                      ),
                      child: const Text('Explore Subscription Plans ➜'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Security & Seed Phrase Management
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: const Text('Backup Recovery Phrase'),
                      subtitle: const Text('View your 12-word recovery seed'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        final phrase = wallet.exportRecoveryPhrase();
                        if (phrase != null) {
                          _showCreateWalletDialog(context, phrase);
                        } else {
                          showMessage(
                            context,
                            'Please re-import your phrase to view it.',
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: Brand.danger,
                      ),
                      title: const Text(
                        'Disconnect Wallet',
                        style: TextStyle(color: Brand.danger),
                      ),
                      subtitle: const Text(
                        'Wipes wallet keys from this device',
                      ),
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Disconnect Wallet?'),
                            content: const Text(
                              'Ensure you have backed up your recovery phrase before disconnecting, or you will lose access to your funds.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Brand.danger,
                                ),
                                child: const Text('Disconnect'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await wallet.disconnect();
                          if (context.mounted) {
                            showMessage(context, 'Wallet disconnected');
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UnconnectedHero extends StatelessWidget {
  const _UnconnectedHero({required this.onCreate, required this.onImport});

  final VoidCallback onCreate;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1F2A55), Color(0xFF0B1020)],
            ),
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Brand.accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Brand.accent,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Solana Wallet',
                style: TextStyle(
                  fontFamily: Brand.display,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Create or import your Solana wallet to manage funds and subscribe to ${AppBrand.name} plans directly on-chain.',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: const Text('Create New Solana Wallet'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Brand.accentStrong,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            textStyle: const TextStyle(
              fontFamily: Brand.display,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onImport,
          icon: const Icon(Icons.download_rounded),
          label: const Text('Import Existing Seed Phrase'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            textStyle: const TextStyle(
              fontFamily: Brand.display,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _BalanceHeroCard extends StatelessWidget {
  const _BalanceHeroCard({
    required this.wallet,
    required this.onCopyAddress,
    required this.onRefresh,
  });

  final DexWallet wallet;
  final VoidCallback onCopyAddress;
  final VoidCallback onRefresh;

  String _short(String a) =>
      a.length > 10 ? '${a.substring(0, 5)}…${a.substring(a.length - 5)}' : a;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F2A55), Color(0xFF0B1020)],
        ),
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1020).withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SOLANA BALANCE',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Colors.white70,
                  size: 20,
                ),
                onPressed: onRefresh,
                tooltip: 'Refresh balance',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${wallet.balance.toStringAsFixed(4)} SOL',
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: onCopyAddress,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _short(wallet.address!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.copy_rounded,
                    color: Colors.white70,
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
