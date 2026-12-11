import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'payments_screen.dart';

/// Every plan on sale, opened from the Profile tab. Pops `true` after a
/// purchase so Profile can reload the subscription.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.currentPlanId, this.isTab = false});
  final String? currentPlanId;
  final bool isTab;

  @override
  State<PlansScreen> createState() => PlansScreenState();
}

class PlansScreenState extends State<PlansScreen> {
  PlanCatalog? _catalog;
  String? _error;
  late String? _currentId = widget.currentPlanId;
  bool _bought = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> refresh() => _load();

  Future<void> _load() async {
    final api = context.read<AppApi>();
    setState(() => _error = null);
    try {
      final catalog = await api.plans();
      if (mounted) setState(() => _catalog = catalog);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _buy(Plan plan) async {
    final paid = await showModalBottomSheet<PaymentResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PaymentSheet(plan: plan, catalog: _catalog!),
    );
    if (paid == null || !mounted) return;
    setState(() {
      _bought = true;
      _currentId = plan.id;
    });
    showMessage(
      context,
      '${plan.videoQuota} videos added. ${paid.planName} is active.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final catalog = _catalog;
    return PopScope(
      canPop: widget.isTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.isTab) Navigator.of(context).pop(_bought);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Plans'),
          automaticallyImplyLeading: !widget.isTab,
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (catalog == null && _error == null)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (catalog == null)
                Notice(
                  message: 'Could not load plans. $_error',
                  action: TextButton(
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                )
              else if (catalog.plans.isEmpty)
                const EmptyState(
                  icon: Icons.workspace_premium_outlined,
                  title: 'No plans yet',
                  message: 'No plans are available right now. Check back soon.',
                )
              else ...[
                Text(
                  catalog.canPay
                      ? 'Pay with any crypto wallet. Your plan turns on as soon as the payment is confirmed.'
                      : 'Payments are switched off right now. Please check back later.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                for (final p in catalog.plans)
                  PlanTile(
                    plan: p,
                    current: p.id == _currentId,
                    onBuy: catalog.canPay ? () => _buy(p) : null,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PlanTile extends StatelessWidget {
  const PlanTile({
    super.key,
    required this.plan,
    required this.current,
    this.onBuy,
  });
  final Plan plan;
  final bool current;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: current ? scheme.primary : scheme.outlineVariant,
            width: current ? 1.6 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        plan.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      if (current) ...[
                        const SizedBox(width: 8),
                        StatusPill(label: 'Current', color: scheme.primary),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${plan.videoQuota} videos${plan.priorityQueue ? ' · priority queue' : ''}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  if (plan.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      plan.description,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${plan.price} SOL',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  plan.intervalLabel,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                if (onBuy != null) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(76, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: Brand.display,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    onPressed: onBuy,
                    child: Text(current ? 'Renew' : 'Buy'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
