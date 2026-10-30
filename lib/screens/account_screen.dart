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
  String? _plansError;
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
      _loadPlans(api);
      final results = await Future.wait([
        api.mySubscription(),
        auth.refreshUser(),
      ]);
      if (!mounted) return;
      setState(() => _sub = results[0] as Subscription?);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _loadPlans(TelevorisApi api) async {
    setState(() => _plansError = null);
    try {
      final catalog = await api.plans();
      if (mounted) setState(() => _catalog = catalog);
    } catch (e) {
      if (mounted) setState(() => _plansError = errorMessage(e));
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
          padding: Space.page,
          children: [
            if (user != null) _ProfileHeader(user: user),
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'YOUR PLAN',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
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
                    const SizedBox(height: 6),
                    Text(
                      sub?.plan?.name ?? 'Free',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (sub?.periodEnd != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Renews or ends ${formatDate(sub!.periodEnd!)}',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$used',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4, left: 6),
                          child: Text(
                            limit > 0 ? 'of $limit videos used' : 'videos used',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SlimProgress(
                      value: limit == 0 ? 0 : (used / limit).clamp(0, 1),
                    ),
                  ],
                ),
              ),
            ),
            if (_catalog == null) ...[
              const SizedBox(height: 28),
              const SectionLabel('Plans'),
              if (_plansError == null)
                const Center(child: CircularProgressIndicator())
              else
                Notice(
                  message: 'Could not load plans. $_plansError',
                  action: TextButton(
                    onPressed: () => _loadPlans(context.read<TelevorisApi>()),
                    child: const Text('Try again'),
                  ),
                ),
            ],
            if (_catalog != null && _catalog!.plans.isEmpty) ...[
              const SizedBox(height: 28),
              const SectionLabel('Plans'),
              Text(
                'No plans are available right now.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
            if (_catalog != null && _catalog!.plans.isNotEmpty) ...[
              const SizedBox(height: 28),
              const SectionLabel('Plans'),
              Text(
                _catalog!.canPay
                    ? 'Pay in SOL with Phantom or Solflare. Your plan turns on as soon as the payment is confirmed.'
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
            const SizedBox(height: 28),
            const SectionLabel('Settings'),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SettingsTile(
                    icon: Icons.tune_rounded,
                    title: 'Creative preferences',
                    subtitle: 'Genres, style, tone and pacing',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PreferencesScreen(),
                      ),
                    ),
                  ),
                  const Divider(indent: 68),
                  _SettingsTile(
                    icon: Icons.receipt_long_outlined,
                    title: 'Payment history',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PaymentHistoryScreen(),
                      ),
                    ),
                  ),
                  const Divider(indent: 68),
                  const _ThemeTile(),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const SectionLabel('More'),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SettingsTile(
                    icon: Icons.language_rounded,
                    title: 'Open televoris.com',
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () => _openWebsite('/'),
                  ),
                  const Divider(indent: 68),
                  _SettingsTile(
                    icon: Icons.logout_rounded,
                    title: 'Log out',
                    color: scheme.error,
                    trailing: const SizedBox.shrink(),
                    onTap: _logout,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Center(
              child: Opacity(opacity: 0.5, child: Wordmark(height: 18)),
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
                      minimumSize: const Size(76, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      textStyle: const TextStyle(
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

class _ThemeTile extends StatelessWidget {
  const _ThemeTile();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              IconBadge(icon: Icons.palette_outlined, size: 38),
              SizedBox(width: 14),
              Text(
                'Appearance',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System', maxLines: 1, softWrap: false),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light', maxLines: 1, softWrap: false),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark', maxLines: 1, softWrap: false),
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

/// Gradient card with the person's initials, name and email.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: scheme.brandGradient,
        borderRadius: BorderRadius.circular(Radii.lg),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            child: Text(
              user.initials,
              style: const TextStyle(
                fontFamily: Brand.display,
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: Brand.display,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 2),
                Text(
                  'Member since ${formatDate(user.createdAt)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBadge(icon: icon, size: 38, color: color),
      title: Text(title, style: color == null ? null : TextStyle(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing:
          trailing ??
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
