import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/app_api.dart';
import '../api/models.dart';
import '../config.dart';
import '../state/auth_controller.dart';
import '../state/workspace_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/usage.dart';

/// Tab 0: Clean editorial Studio Dashboard & Flow Showcase.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.onOpenMode,
    required this.onRemixShowcase,
    required this.onOpenScript,
    required this.onOpenLibrary,
    required this.onOpenPlans,
    required this.onOpenProfile,
  });

  final ValueChanged<StudioMode> onOpenMode;
  final ValueChanged<ShowcaseItem> onRemixShowcase;
  final ValueChanged<HistoryEntry> onOpenScript;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenPlans;
  final VoidCallback onOpenProfile;

  @override
  State<ExploreScreen> createState() => ExploreScreenState();
}

class ExploreScreenState extends State<ExploreScreen> {
  List<ShowcaseItem> _showcase = _fallbackShowcase;
  StudioLibrarySnapshot? _library;
  Subscription? _subscription;
  StudioMode? _filterMode;
  bool _loading = false;
  String? _error;

  static final List<ShowcaseItem> _fallbackShowcase = [
    ShowcaseItem(
      id: 'flow-neon-detective',
      title: 'Rain-Soaked Shibuya Relic',
      category: 'Sci-Fi Noir',
      mode: StudioMode.video,
      prompt:
          'Anamorphic 35mm night shot of a lone detective holding a glowing obsidian artifact in a rain-drenched Tokyo alley, neon reflections rippling across wet asphalt.',
      aspectRatio: VideoShape.landscape,
      cameraMovement: CameraMotion.slowPushIn,
      stylePreset: 'Cyberpunk Neon',
      durationSec: 6,
      accentHex: '#E8175D',
    ),
    ShowcaseItem(
      id: 'flow-desert-nomad',
      title: 'Sahara Astronaut Ingredient',
      category: 'Character Ingredient',
      mode: StudioMode.image,
      prompt:
          'Editorial portrait of a weathered astronaut wearing desert linen draped over a matte white spacesuit helmet, golden hour rim lighting, 35mm film grain.',
      aspectRatio: VideoShape.portrait,
      cameraMovement: CameraMotion.lockedStatic,
      stylePreset: 'Golden Hour',
      durationSec: 5,
      accentHex: '#F59E0B',
    ),
    ShowcaseItem(
      id: 'flow-rooftop-chase',
      title: 'Lagos Skyline Dawn Run',
      category: '3-Scene Storyboard',
      mode: StudioMode.script,
      prompt:
          'A 3-scene high-energy commercial following a street runner sprinting across misty Lagos rooftops at sunrise as city lights fade into golden dawn.',
      aspectRatio: VideoShape.portrait,
      cameraMovement: CameraMotion.tracking,
      stylePreset: '35mm Anamorphic',
      durationSec: 15,
      accentHex: '#38BDF8',
    ),
  ];

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<AppApi>();
    final auth = context.read<AuthController>();
    try {
      final showcaseFuture = api.explore().catchError((_) => _showcase);
      if (api.client.token == null) {
        final items = await showcaseFuture;
        if (mounted && items.isNotEmpty) setState(() => _showcase = items);
        return;
      }
      final results = await Future.wait([
        showcaseFuture,
        api.studioLibrary(),
        api.mySubscription(),
        auth.refreshUser(),
      ]);
      if (!mounted) return;
      final items = results[0] as List<ShowcaseItem>;
      setState(() {
        if (items.isNotEmpty) _showcase = items;
        _library = results[1] as StudioLibrarySnapshot;
        _subscription = results[2] as Subscription?;
      });
    } catch (e) {
      if (mounted && api.client.token != null) {
        setState(() => _error = errorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _parseHex(String hex) {
    final clean = hex.replaceAll('#', '');
    final val = int.tryParse('FF$clean', radix: 16);
    return val != null ? Color(val) : Brand.accent;
  }

  void _openShowcaseDetail(ShowcaseItem item) {
    final accent = _parseHex(item.accentHex);
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item.category} · ${item.aspectRatio.label}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
                child: Text(
                  '“${item.prompt}”',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                [
                  if (item.stylePreset != null) item.stylePreset!,
                  if (item.mode == StudioMode.video) item.cameraMovement.label,
                  '${item.durationSec}s',
                ].join('  ·  '),
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.onRemixShowcase(item);
                },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('Remix in Studio'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final ws = context.watch<WorkspaceController>();
    final scheme = Theme.of(context).colorScheme;
    final firstName = (user?.name ?? 'Creator').split(' ').first;

    final used = _subscription?.used ?? user?.quotaUsed ?? 0;
    final limit = _subscription?.limit ?? user?.quotaLimit ?? 5;
    final creditsLeft = (limit - used).clamp(0, 99999);

    final filteredShowcase = _filterMode == null
        ? _showcase
        : _showcase.where((item) => item.mode == _filterMode).toList();

    final recentScripts = _library?.entries ?? const <HistoryEntry>[];
    final recentImages = ws.images.isNotEmpty
        ? ws.images
        : (_library?.images ?? const <FlowImage>[]);
    final hasRecent = recentImages.isNotEmpty || recentScripts.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(height: 24),
        actions: [
          AppConfig.billingEnabled
              ? _CreditsPill(
                  creditsLeft: creditsLeft,
                  onTap: widget.onOpenPlans,
                )
              : const UsagePill(label: 'Free plan'),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onOpenProfile,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                child: Text(
                  firstName.isNotEmpty ? firstName[0].toUpperCase() : 'C',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: GlowBackground(
        grid: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([refresh(), ws.loadImages()]);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 112),
            children: [
              _StudioLauncherCard(
                firstName: firstName,
                onStartPrompt: () => widget.onOpenMode(StudioMode.script),
                onOpenMode: widget.onOpenMode,
              ),

              if (_error != null) ...[
                const SizedBox(height: 16),
                Notice(
                  message: _error!,
                  action: TextButton(
                    onPressed: refresh,
                    child: const Text('Retry'),
                  ),
                ),
              ],

              if (hasRecent) ...[
                const SizedBox(height: 24),
                _SectionHeader(
                  title: 'Recent',
                  actionLabel: 'Library',
                  onAction: widget.onOpenLibrary,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 116,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final img in recentImages.take(5))
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: _RecentImageTile(
                            image: img,
                            bytes: ws.imageBytesCache[img.id],
                            onLoadBytes: () => ws.ensureImageBytes(img.id),
                            onTap: () {
                              ws.animateImageToVideo(img);
                              widget.onOpenMode(StudioMode.video);
                            },
                          ),
                        ),
                      for (final entry in recentScripts.take(5))
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: _RecentScriptTile(
                            entry: entry,
                            onTap: () => widget.onOpenScript(entry),
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              _SectionHeader(
                title: 'Showcase',
                actionLabel: hasRecent ? null : 'Library',
                onAction: hasRecent ? null : widget.onOpenLibrary,
              ),
              const SizedBox(height: 10),

              _FilterPillBar(
                selected: _filterMode,
                onSelected: (mode) => setState(() => _filterMode = mode),
              ),
              const SizedBox(height: 14),

              if (filteredShowcase.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No prompts in this category yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                )
              else
                for (final item in filteredShowcase)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ShowcaseCard(
                      item: item,
                      accent: _parseHex(item.accentHex),
                      onTap: () => _openShowcaseDetail(item),
                      onRemix: () => widget.onRemixShowcase(item),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreditsPill extends StatelessWidget {
  const _CreditsPill({required this.creditsLeft, required this.onTap});

  final int creditsLeft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.sm),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              creditsLeft == 1 ? '1 credit' : '$creditsLeft credits',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioLauncherCard extends StatelessWidget {
  const _StudioLauncherCard({
    required this.firstName,
    required this.onStartPrompt,
    required this.onOpenMode,
  });

  final String firstName;
  final VoidCallback onStartPrompt;
  final ValueChanged<StudioMode> onOpenMode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome back, $firstName',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'What are we creating?',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(Radii.md),
            onTap: onStartPrompt,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(Radii.md),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Start with an idea, script, or shot...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: scheme.onPrimary,
                      size: 17,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ModePill(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Script',
                  onTap: () => onOpenMode(StudioMode.script),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ModePill(
                  icon: Icons.auto_awesome_outlined,
                  label: 'Image',
                  onTap: () => onOpenMode(StudioMode.image),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ModePill(
                  icon: Icons.movie_filter_outlined,
                  label: 'Video',
                  onTap: () => onOpenMode(StudioMode.video),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _FilterPillBar extends StatelessWidget {
  const _FilterPillBar({required this.selected, required this.onSelected});

  final StudioMode? selected;
  final ValueChanged<StudioMode?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const options = <(StudioMode?, String)>[
      (null, 'All'),
      (StudioMode.video, 'Video'),
      (StudioMode.image, 'Image'),
      (StudioMode.script, 'Script'),
    ];
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.sm),
              onTap: () => onSelected(options[i].$1),
              child: AnimatedContainer(
                duration: Motion.fast,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected == options[i].$1
                      ? scheme.surfaceContainerHighest
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(Radii.sm),
                  border: Border.all(
                    color: selected == options[i].$1
                        ? scheme.outline
                        : scheme.outlineVariant,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  options[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected == options[i].$1
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RecentImageTile extends StatefulWidget {
  const _RecentImageTile({
    required this.image,
    required this.bytes,
    required this.onLoadBytes,
    required this.onTap,
  });

  final FlowImage image;
  final Uint8List? bytes;
  final VoidCallback onLoadBytes;
  final VoidCallback onTap;

  @override
  State<_RecentImageTile> createState() => _RecentImageTileState();
}

class _RecentImageTileState extends State<_RecentImageTile> {
  @override
  void initState() {
    super.initState();
    if (widget.bytes == null) widget.onLoadBytes();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: widget.onTap,
      child: Container(
        width: 148,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.bytes != null)
              Image.memory(widget.bytes!, fit: BoxFit.cover)
            else
              Container(
                color: scheme.surfaceContainerHighest,
                child: const Center(
                  child: Icon(Icons.image_outlined, size: 24),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.78),
                    ],
                  ),
                ),
                child: Text(
                  widget.image.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentScriptTile extends StatelessWidget {
  const _RecentScriptTile({required this.entry, required this.onTap});

  final HistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      child: Container(
        width: 172,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.script.scenes.length == 1
                  ? '1 scene'
                  : '${entry.script.scenes.length} scenes',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            Text(
              entry.script.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              entry.videos.isNotEmpty
                  ? (entry.videos.length == 1
                        ? '1 clip'
                        : '${entry.videos.length} clips')
                  : 'Open in studio',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({
    required this.item,
    required this.accent,
    required this.onTap,
    required this.onRemix,
  });

  final ShowcaseItem item;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onRemix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modeName = switch (item.mode) {
      StudioMode.video => 'Video',
      StudioMode.image => 'Image',
      StudioMode.script => 'Script',
    };
    final metaParts = [
      if (item.stylePreset != null) item.stylePreset!,
      if (item.mode == StudioMode.video) item.cameraMovement.label,
      '${item.durationSec}s',
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(Radii.lg),
      onTap: onTap,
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
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: scheme.outline,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$modeName · ${item.aspectRatio.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onRemix,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: const Text('Remix'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              item.prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
