import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../config.dart';
import '../state/auth_controller.dart';
import '../widgets/common.dart';
import '../state/theme_controller.dart';
import 'onboarding_screen.dart';
import 'payments_screen.dart';
import 'preferences_screen.dart';

/// Profile, plan and usage, preferences and sign out.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => AccountScreenState();
}

class AccountScreenState extends State<AccountScreen> {
  Subscription? _sub;
  PlanCatalog? _catalog;
  String? _error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final api = context.read<TelevorisApi>();
    final auth = context.read<AuthController>();
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        api.mySubscription(),
        api.plans(),
        auth.refreshUser(),
      ]);
      if (!mounted) return;
      setState(() {
        _sub = results[0] as Subscription?;
        _catalog = results[1] as PlanCatalog;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _openWebsite(String path) async {
    final ok = await launchUrl(
      Uri.parse('${AppConfig.websiteUrl}$path'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted)
      showMessage(context, 'Could not open ${AppConfig.websiteUrl}.');
  }

  Future<void> _buy(Plan plan) async {
    final paid = await showModalBottomSheet<PaymentResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PaymentSheet(plan: plan, catalog: _catalog!),
    );
    if (paid == null || !mounted) return;
    showMessage(
      context,
      '${plan.videoQuota} videos added. ${paid.planName} is active.',
    );
    refresh();
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<AuthController>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final scheme = Theme.of(context).colorScheme;
    final sub = _sub;
    final used = sub?.used ?? user?.quotaUsed ?? 0;
    final limit = sub?.limit ?? user?.quotaLimit ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        child: Text(
                          user.initials,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                            Text(
                              user.email,
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                            Text(
                              'Member since ${formatDate(user.createdAt)}',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Notice(
                message: _error!,
                action: TextButton(
                  onPressed: refresh,
                  child: const Text('Try again'),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Your plan',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        if (sub?.status != null)
                          StatusPill(
                            label: _statusLabel(sub!.status!),
                            color: sub.status == 'ACTIVE'
                                ? scheme.success
                                : scheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub?.plan?.name ?? 'Free',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (sub?.periodEnd != null)
                      Text(
                        'Renews or ends ${formatDate(sub!.periodEnd!)}',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text('Videos used'),
                        const Spacer(),
                        Text(
                          limit > 0 ? '$used of $limit' : '$used',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: limit == 0 ? 0 : (used / limit).clamp(0, 1),
                        minHeight: 8,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_catalog != null && _catalog!.plans.isEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Plans',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'No plans are available right now.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
            if (_catalog != null && _catalog!.plans.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Plans',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                _catalog!.canPay
                    ? 'Pay in SOL from your wallet, then paste the transaction hash to activate the plan.'
                    : 'Payments are switched off right now. Please check back later.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (final p in _catalog!.plans)
                _PlanTile(
                  plan: p,
                  current: p.id == sub?.plan?.id,
                  onBuy: _catalog!.canPay ? () => _buy(p) : null,
                ),
            ],
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: const Text('Creative preferences'),
                    subtitle: const Text('Genres, style, tone and pacing'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PreferencesScreen(),
                      ),
                    ),
                  ),
                  const Divider(indent: 56),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: const Text('Payment history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PaymentHistoryScreen(),
                      ),
                    ),
                  ),
                  const Divider(indent: 56),
                  const _ThemeTile(),
                  const Divider(indent: 56),
                  ListTile(
                    leading: const Icon(Icons.tour_outlined),
                    title: const Text('App walkthrough'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => OnboardingScreen(
                          onDone: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                  ),
                  const Divider(indent: 56),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: const Text('Open televoris.com'),
                    trailing: const Icon(Icons.open_in_new, size: 20),
                    onTap: () => _openWebsite('/'),
                  ),
                  const Divider(indent: 56),
                  ListTile(
                    leading: Icon(Icons.logout, color: scheme.error),
                    title: Text(
                      'Log out',
                      style: TextStyle(color: scheme.error),
                    ),
                    onTap: _logout,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Center(
              child: Opacity(opacity: 0.6, child: Wordmark(height: 20)),
            ),
          ],
        ),
      ),
    );
  }

  static String _statusLabel(String s) => switch (s) {
    'ACTIVE' => 'Active',
    'EXPIRED' => 'Expired',
    'CANCELED' => 'Cancelled',
    _ => s,
  };
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.current, this.onBuy});
  final Plan plan;
  final bool current;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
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
                  style: const TextStyle(fontWeight: FontWeight.w800),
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
                      minimumSize: const Size(72, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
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

class _ThemeTile extends StatelessWidget {
  const _ThemeTile();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.palette_outlined),
              SizedBox(width: 16),
              Text('Appearance'),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined, size: 18),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined, size: 18),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined, size: 18),
                ),
              ],
              selected: {theme.mode},
              onSelectionChanged: (s) => theme.setMode(s.first),
            ),
          ),
        ],
      ),
    );
  }
}
