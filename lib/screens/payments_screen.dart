import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../widgets/common.dart';

/// Buying a plan: send SOL to the Televoris wallet, then paste the transaction hash to confirm it.
class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key, required this.plan, required this.catalog});
  final Plan plan;
  final PlanCatalog catalog;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final _hash = TextEditingController();
  bool _busy = false;
  String? _error;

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

  Future<void> _verify() async {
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
      if (!mounted) return;
      setState(
        () => _error = e is ApiException && e.status == 409
            ? 'This transaction has already been used for a payment.'
            : errorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final plan = widget.plan;
    final address = widget.catalog.destinationAddress;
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
              _Step(
                number: 1,
                title: 'Send exactly ${plan.price} SOL to this address',
                child: _CopyBox(
                  value: address,
                  onCopy: () => _copy('Address', address),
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
              if (_error != null) ...[
                Notice(message: _error!),
                const SizedBox(height: 14),
              ],
              LoadingButton(
                label: 'Confirm payment',
                icon: Icons.verified_outlined,
                loading: _busy,
                onPressed: _verify,
              ),
              const SizedBox(height: 10),
              Text(
                'Send from a wallet you control. Payments are checked on-chain and cannot be refunded from the app.',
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
