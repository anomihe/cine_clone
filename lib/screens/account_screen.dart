import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../config.dart';
import '../state/auth_controller.dart';
import '../widgets/common.dart';
import '../widgets/usage.dart';
import '../state/theme_controller.dart';
import 'delete_account_screen.dart';
import 'payments_screen.dart';
import 'plans_screen.dart';
import 'wallet_card.dart';
import 'wallet_screen.dart';
import 'preferences_screen.dart';
import '../brand.dart';

/// Profile, plan and usage, preferences and sign out.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.onOpenLibrary});

  final VoidCallback? onOpenLibrary;

  @override
  State<AccountScreen> createState() => AccountScreenState();
}

class AccountScreenState extends State<AccountScreen> {
  Subscription? _sub;
  String? _error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final api = context.read<AppApi>();
    final auth = context.read<AuthController>();
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        api.mySubscription(),
        auth.refreshUser(),
        auth.refreshUsage(),
      ]);
      if (!mounted) return;
      setState(() => _sub = results[0] as Subscription?);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<void> _openWebsite(String path) async {
    final ok = await launchUrl(
      Uri.parse('${AppConfig.websiteUrl}$path'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      showMessage(context, 'Could not open ${AppConfig.websiteUrl}.');
    }
  }

  Future<void> _openPlans() async {
    final bought = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'PlansScreen'),
        builder: (_) => PlansScreen(currentPlanId: _sub?.plan?.id),
      ),
    );
    if (bought == true && mounted) refresh();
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
    final usage = context.watch<AuthController>().usage;
    final scheme = Theme.of(context).colorScheme;
    final sub = _sub;
    final used = sub?.used ?? user?.quotaUsed ?? 0;
    final limit = sub?.limit ?? user?.quotaLimit ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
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
            if (!AppConfig.billingEnabled)
              FreePlanCard(usage: usage)
            else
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
                      Row(
                        children: [
                          Text(
                            sub?.plan?.name ?? 'Free',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (sub?.plan != null) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.currency_bitcoin,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ],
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
                      Text(
                        '${limit > 0 && used > limit ? limit : used} / ${limit > 0 ? limit : '∞'} videos used',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SlimProgress(
                        value: limit == 0 ? 0 : (used / limit).clamp(0, 1),
                        height: 6,
                      ),
                      if (limit > 0 && used >= limit) ...[
                        const SizedBox(height: 14),
                        Text(
                          'You have used all your videos. New videos won\'t start until you get more.',
                          style: TextStyle(color: scheme.warning, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: LoadingButton(
                          label: 'View plans',
                          icon: Icons.workspace_premium_outlined,
                          onPressed: _openPlans,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 28),
            const SectionLabel('Settings'),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (widget.onOpenLibrary != null) ...[
                    _SettingsTile(
                      icon: Icons.collections_bookmark_outlined,
                      title: 'Studio Vault & Library',
                      subtitle: 'All your generated scripts, frames and videos',
                      onTap: widget.onOpenLibrary!,
                    ),
                    const Divider(indent: 68),
                  ],
                  if (AppConfig.billingEnabled) ...[
                    _SettingsTile(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Solana Self-Custody Wallet',
                      subtitle:
                          'Manage 12-word phrase, SOL balance and transfers',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(
                            name: 'DexWalletScreen',
                          ),
                          builder: (_) =>
                              DexWalletScreen(onOpenPlans: _openPlans),
                        ),
                      ),
                    ),
                    const Divider(indent: 68),
                  ],
                  _SettingsTile(
                    icon: Icons.tune_rounded,
                    title: 'Creative preferences',
                    subtitle: 'Genres, style, tone and pacing',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        settings: const RouteSettings(
                          name: 'PreferencesScreen',
                        ),
                        builder: (_) => const PreferencesScreen(),
                      ),
                    ),
                  ),
                  if (AppConfig.billingEnabled) ...[
                    const Divider(indent: 68),
                    _SettingsTile(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Plans',
                      subtitle: 'Buy or renew a plan',
                      onTap: _openPlans,
                    ),
                    const Divider(indent: 68),
                    const WalletTile(),
                    const Divider(indent: 68),
                    _SettingsTile(
                      icon: Icons.receipt_long_outlined,
                      title: 'Payment history',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(
                            name: 'PaymentHistoryScreen',
                          ),
                          builder: (_) => const PaymentHistoryScreen(),
                        ),
                      ),
                    ),
                  ],
                  if (user?.isAdmin == true) ...[
                    const Divider(indent: 68),
                    _SettingsTile(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Admin Portal',
                      subtitle: 'Manage plans, users, quotas and settings',
                      trailing: Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () => _openWebsite('/admin'),
                    ),
                  ],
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
                    title: 'Open ${AppBrand.domain}',
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () => _openWebsite('/'),
                  ),
                  const Divider(indent: 68),
                  _SettingsTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy Policy',
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () => _openWebsite('/privacy'),
                  ),
                  const Divider(indent: 68),
                  _SettingsTile(
                    icon: Icons.description_outlined,
                    title: 'Terms of Service',
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () => _openWebsite('/terms'),
                  ),
                  const Divider(indent: 68),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                          side: BorderSide(
                            color: scheme.error.withValues(alpha: 0.4),
                          ),
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Log out'),
                        onPressed: _logout,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const SectionLabel('Danger zone'),
            Card(
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Radii.lg),
                side: BorderSide(color: scheme.error.withValues(alpha: 0.35)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: IconBadge(
                  icon: Icons.person_remove_rounded,
                  size: 38,
                  color: scheme.error,
                ),
                title: Text(
                  'Delete account',
                  style: TextStyle(color: scheme.error),
                ),
                subtitle: const Text('Permanently erase your account and data'),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const DeleteAccountScreen(),
                  ),
                ),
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

/// Card with the person's initials, name and email.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.outline),
            ),
            child: Text(
              user.initials,
              style: TextStyle(
                fontFamily: Brand.display,
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Brand.display,
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 19,
                        ),
                      ),
                    ),
                    if (user.isAdmin)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Text(
                          'ADMIN',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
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
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBadge(icon: icon, size: 38),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing:
          trailing ??
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
