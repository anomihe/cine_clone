import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'payments_screen.dart';

/// Every plan on sale, opened from the Profile tab. Pops `true` after a
/// purchase so Profile can reload the subscription.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.currentPlanId});
  final String? currentPlanId;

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
    final api = context.read<TelevorisApi>();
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
    final canPopRoute = ModalRoute.of(context)?.canPop ?? false;

    final scaffold = Scaffold(
      appBar: AppBar(
        title: const Text('Plans'),
        automaticallyImplyLeading: canPopRoute,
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
                title: 'No plans available',
                message: 'No plans are available right now. Check back soon.',
              )
            else ...[
              Text(
                catalog.canPay
                    ? 'Plans are billed in SOL. Your plan activates as soon as payment is confirmed.'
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
                  featured: p.interval == 'MONTHLY' && !p.priorityQueue,
                  onBuy: catalog.canPay ? () => _buy(p) : null,
                ),
            ],
          ],
        ),
      ),
    );

    if (canPopRoute) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.of(context).pop(_bought);
        },
        child: scaffold,
      );
    }
    return scaffold;
  }
}

class PlanTile extends StatelessWidget {
  const PlanTile({
    required this.plan,
    required this.current,
    required this.featured,
    this.onBuy,
    super.key,
  });

  final Plan plan;
  final bool current;
  final bool featured;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: featured
              ? scheme.primary.withValues(alpha: 0.04)
              : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: featured || current ? scheme.primary : scheme.outlineVariant,
            width: featured || current ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Left: name + badges + description ──────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        plan.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      if (featured) const _MostPopularBadge(),
                      if (current)
                        StatusPill(label: 'Current', color: scheme.primary),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${plan.videoQuota} videos'
                    '${plan.priorityQueue ? ' · priority queue' : ''}',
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

            const SizedBox(width: 12),

            // ── Right: price chip + interval + buy button ──────────────────
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _PriceChip(price: plan.price, scheme: scheme),
                const SizedBox(height: 2),
                Text(
                  plan.intervalLabel,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                if (onBuy != null) ...[
                  const SizedBox(height: 10),
                  _BuyButton(
                    featured: featured,
                    current: current,
                    onBuy: onBuy!,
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

// ── "Most Popular" gradient pill ───────────────────────────────────────────────

class _MostPopularBadge extends StatelessWidget {
  const _MostPopularBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: scheme.brandGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'Most Popular',
        style: TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          height: 1.2,
        ),
      ),
    );
  }
}

// ── Gradient price chip ────────────────────────────────────────────────────────

class _PriceChip extends StatelessWidget {
  const _PriceChip({required this.price, required this.scheme});

  final dynamic price; // matches whatever type Plan.price is
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: scheme.brandGradient,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Text(
        '$price SOL',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 14,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

// ── Buy / Renew button ─────────────────────────────────────────────────────────

class _BuyButton extends StatelessWidget {
  const _BuyButton({
    required this.featured,
    required this.current,
    required this.onBuy,
  });

  final bool featured;
  final bool current;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final label = Text(current ? 'Renew' : 'Buy');
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.sm),
    );

    if (featured) {
      return FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(76, 38),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        onPressed: onBuy,
        child: label,
      );
    }

    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        minimumSize: const Size(76, 38),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      onPressed: onBuy,
      child: label,
    );
  }
}
