import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import '../wallet/dex_wallet.dart';
import '../widgets/common.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateToTab,
    required this.onOpenScript,
    this.onOpenPlans,
  });

  final void Function(int tabIndex, {String? prompt}) onNavigateToTab;
  final void Function(HistoryEntry entry) onOpenScript;
  final VoidCallback? onOpenPlans;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<HistoryEntry>? _recentHistory;
  Subscription? _subscription;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final api = context.read<AppApi>();
    final auth = context.read<AuthController>();

    try {
      final results = await Future.wait([
        api.history(),
        api.mySubscription(),
        auth.refreshUser(),
      ]);

      if (mounted) {
        setState(() {
          _recentHistory = results[0] as List<HistoryEntry>;
          _subscription = results[1] as Subscription?;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = errorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final scheme = Theme.of(context).colorScheme;
    final firstName = user?.name.trim().split(' ').first ?? '';
    final name = firstName.isEmpty ? 'Creator' : firstName;

    final used = _subscription?.used ?? user?.quotaUsed ?? 0;
    final limit = _subscription?.limit ?? user?.quotaLimit ?? 5;
    final remaining = (limit - used).clamp(0, limit);

    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(height: 24),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => widget.onNavigateToTab(4), // Tab 4: Profile
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: Brand.accent,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'U',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            // Welcome Greeting
            Text(
              '${_greeting()}, $name',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'One idea is all it takes.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              Notice(
                tone: Tone.warning,
                title: 'Some of your studio data did not load',
                message: _error!,
                action: TextButton(
                  onPressed: _loading ? null : _loadDashboardData,
                  child: const Text('Try again'),
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Hero Quick Create Banner
            _HeroCreateCard(
              onTapCreate: () => widget.onNavigateToTab(1), // Tab 1: Create
              onSelectPrompt: (prompt) =>
                  widget.onNavigateToTab(1, prompt: prompt),
            ),

            const SizedBox(height: 24),

            // Quota & Plan Stats Row
            Row(
              children: [
                // Quota Card
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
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
                            Icon(
                              Icons.movie_filter_outlined,
                              size: 18,
                              color: Brand.accent,
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Brand.accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$remaining LEFT',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Brand.accent,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$used / $limit',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Videos generated',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: limit > 0
                                ? (used / limit).clamp(0.0, 1.0)
                                : 0,
                            backgroundColor: scheme.surfaceContainerHighest,
                            valueColor: const AlwaysStoppedAnimation(
                              Brand.accent,
                            ),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Current Plan Card
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.lg),
                    onTap:
                        widget.onOpenPlans ?? () => widget.onNavigateToTab(2),
                    child: Container(
                      padding: const EdgeInsets.all(16),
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
                                size: 18,
                                color: Brand.warning,
                              ),
                              const Spacer(),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _subscription?.plan?.name ?? 'Free Plan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subscription?.status == 'ACTIVE'
                                ? 'Active Subscription'
                                : 'Tap to Upgrade',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 11),
                          Text(
                            'UPGRADE PLAN ➜',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // In-App Solana Wallet Summary Card
            _WalletSummaryBanner(
              onOpenWallet: () => widget.onNavigateToTab(2), // Tab 2: Wallet
            ),

            const SizedBox(height: 28),

            // Recent Projects Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Creations',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: () => widget.onNavigateToTab(3), // Tab 3: History
                  child: const Text('View all'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Recent Projects Content
            if (_loading && (_recentHistory == null || _recentHistory!.isEmpty))
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_recentHistory == null || _recentHistory!.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.movie_creation_outlined,
                      size: 36,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No videos yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your generated scripts and cinematic videos will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: () => widget.onNavigateToTab(1),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Create First Video'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Brand.accentStrong,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: _recentHistory!.take(3).map((entry) {
                  final script = entry.script;
                  final hasVideo = entry.videos.isNotEmpty;
                  final latestJob = entry.latestVideo;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(Radii.md),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: hasVideo
                              ? Brand.deep.withValues(alpha: 0.15)
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          hasVideo
                              ? Icons.play_arrow_rounded
                              : Icons.description_outlined,
                          color: hasVideo
                              ? Brand.accent
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      title: Text(
                        script.title.isNotEmpty
                            ? script.title
                            : 'Untitled Script',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${script.scenes.length} scenes · ${hasVideo ? (latestJob?.status == VideoStatus.completed ? 'Video Ready' : 'Rendering') : 'Script Only'}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => widget.onOpenScript(entry),
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 28),

            // Creative Inspiration Sparks
            Text(
              'Creative Sparks',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Select a concept preset to direct in the studio',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PromptChip(
                  label: '🚀 Deep Space Odyssey',
                  onTap: () => widget.onNavigateToTab(
                    1,
                    prompt:
                        'A dramatic deep space exploration vessel entering the event horizon of a supermassive black hole with pulsating quantum light.',
                  ),
                ),
                _PromptChip(
                  label: '🏙️ Cyberpunk Rain Alley',
                  onTap: () => widget.onNavigateToTab(
                    1,
                    prompt:
                        'A mysterious detective in a drenched neo-Tokyo alley under neon holographic billboards, tracking an elusive synth android.',
                  ),
                ),
                _PromptChip(
                  label: '🌊 Bioluminescent Ocean',
                  onTap: () => widget.onNavigateToTab(
                    1,
                    prompt:
                        'Deep sea explorers encounter colossal glowing aquatic creatures illuminating an ancient submerged civilization.',
                  ),
                ),
                _PromptChip(
                  label: '🏎️ Midnight Supercar Chase',
                  onTap: () => widget.onNavigateToTab(
                    1,
                    prompt:
                        'High-speed hypercar pursuit through mountain tunnels with anamorphic headlights, screeching tires, and dramatic drone shots.',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCreateCard extends StatelessWidget {
  const _HeroCreateCard({
    required this.onTapCreate,
    required this.onSelectPrompt,
  });

  final VoidCallback onTapCreate;
  final void Function(String prompt) onSelectPrompt;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: Theme.of(context).colorScheme.heroGradient,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: [
          BoxShadow(
            color: Brand.pink.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 170,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, size: 14, color: Brand.sun),
                      SizedBox(width: 6),
                      Text(
                        'NEW PROJECT',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'What are we\nmaking today?',
                  style: TextStyle(
                    fontFamily: Brand.display,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    height: 1.1,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Start with one idea. Leave with a script and a finished video.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: onTapCreate,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Start Creating'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Brand.deep,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: Brand.display,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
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

class _PromptChip extends StatelessWidget {
  const _PromptChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _WalletSummaryBanner extends StatelessWidget {
  const _WalletSummaryBanner({required this.onOpenWallet});

  final VoidCallback onOpenWallet;

  String _short(String a) =>
      a.length > 10 ? '${a.substring(0, 5)}…${a.substring(a.length - 5)}' : a;

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<DexWallet>();
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Brand.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: Brand.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'Solana Wallet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: wallet.isConnected
                            ? Brand.success
                            : Brand.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  wallet.isConnected
                      ? '${wallet.balance.toStringAsFixed(4)} SOL • ${_short(wallet.address!)}'
                      : 'Not connected • 1-tap setup',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onOpenWallet,
            child: Text(wallet.isConnected ? 'Manage' : 'Connect'),
          ),
        ],
      ),
    );
  }
}
