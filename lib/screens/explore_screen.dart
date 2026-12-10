import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/app_api.dart';
import '../api/models.dart';
import '../state/auth_controller.dart';
import '../state/workspace_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Tab 0: Google Flow–inspired "Flow TV" Showcase + Active Projects hub.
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

    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(height: 24),
        actions: [
          // Credits pill -> opens Plans & Solana Top-Up
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.onOpenPlans,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.30),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt_rounded, size: 16, color: scheme.primary),
                  const SizedBox(width: 3),
                  Text(
                    '$creditsLeft',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onOpenProfile,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: Brand.accent,
                child: Text(
                  firstName.isNotEmpty ? firstName[0].toUpperCase() : 'C',
                  style: const TextStyle(
                    color: Colors.white,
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              // Studio Hero Header
              Text(
                'Direct your next story, $firstName',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Write scripts, craft visual Ingredients, and animate shots in one Flow workspace.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
              ),
              const SizedBox(height: 18),

              // 3 Multimodal Quick-Entry Cards (Google Flow Modes)
              Row(
                children: [
                  Expanded(
                    child: _QuickModeTile(
                      icon: Icons.chat_bubble_rounded,
                      title: 'Script',
                      subtitle: 'AI Director',
                      accent: const Color(0xFF38BDF8),
                      onTap: () => widget.onOpenMode(StudioMode.script),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickModeTile(
                      icon: Icons.auto_awesome_rounded,
                      title: 'Image',
                      subtitle: 'Ingredients',
                      accent: const Color(0xFFF59E0B),
                      onTap: () => widget.onOpenMode(StudioMode.image),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickModeTile(
                      icon: Icons.movie_filter_rounded,
                      title: 'Video',
                      subtitle: 'Veo Cinema',
                      accent: Brand.accent,
                      onTap: () => widget.onOpenMode(StudioMode.video),
                    ),
                  ),
                ],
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

              // Recent Creations & Ingredients Strip
              if (recentImages.isNotEmpty || recentScripts.isNotEmpty) ...[
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your Studio Vault',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.onOpenLibrary,
                      icon: const Icon(
                        Icons.collections_bookmark_outlined,
                        size: 16,
                      ),
                      label: const Text('All'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 132,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final img in recentImages.take(5))
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _RecentImageChip(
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
                          padding: const EdgeInsets.only(right: 12),
                          child: _RecentScriptChip(
                            entry: entry,
                            onTap: () => widget.onOpenScript(entry),
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // Flow TV Showcase Feed
              const SizedBox(height: 26),
              Row(
                children: [
                  const Icon(
                    Icons.live_tv_rounded,
                    size: 20,
                    color: Brand.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Flow Showcase',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (recentImages.isEmpty && recentScripts.isEmpty)
                    TextButton(
                      onPressed: widget.onOpenLibrary,
                      child: const Text('Library'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Inspect director prompts, camera moves, and Ingredients—remix any shot in 1 tap.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 12),

              // Mode filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (mode, label) in const <(StudioMode?, String)>[
                      (null, 'All'),
                      (StudioMode.video, 'Cinema Shots'),
                      (StudioMode.image, 'Ingredients & Frames'),
                      (StudioMode.script, 'Storyboards'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _filterMode == mode,
                          onSelected: (_) => setState(() => _filterMode = mode),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              for (final item in filteredShowcase)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _ShowcaseCard(
                    item: item,
                    accent: _parseHex(item.accentHex),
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

class _QuickModeTile extends StatelessWidget {
  const _QuickModeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.lg),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentImageChip extends StatefulWidget {
  const _RecentImageChip({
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
  State<_RecentImageChip> createState() => _RecentImageChipState();
}

class _RecentImageChipState extends State<_RecentImageChip> {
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
        width: 170,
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
                  child: Icon(Icons.image_outlined, size: 26),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    if (widget.image.isIngredient) ...[
                      const Icon(
                        Icons.extension_rounded,
                        size: 13,
                        color: Color(0xFFFBBF24),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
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
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentScriptChip extends StatelessWidget {
  const _RecentScriptChip({required this.entry, required this.onTap});

  final HistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      child: Container(
        width: 185,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  entry.videos.isNotEmpty
                      ? Icons.movie_creation_rounded
                      : Icons.description_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  '${entry.script.scenes.length} scenes',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              entry.script.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              entry.videos.isNotEmpty
                  ? '${entry.videos.length} clip(s) rendered'
                  : 'Tap to edit or animate',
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
    required this.onRemix,
  });

  final ShowcaseItem item;
  final Color accent;
  final VoidCallback onRemix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (modeIcon, modeLabel) = switch (item.mode) {
      StudioMode.video => (Icons.movie_filter_rounded, 'VEO SHOT'),
      StudioMode.image => (Icons.extension_rounded, 'INGREDIENT'),
      StudioMode.script => (Icons.theaters_rounded, 'STORYBOARD'),
    };

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cinematic header banner
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.22),
                  scheme.surfaceContainerHigh,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(modeIcon, size: 13, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        modeLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  item.aspectRatio.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '“${item.prompt}”',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (item.stylePreset != null)
                      _MetaTag(
                        icon: Icons.palette_outlined,
                        text: item.stylePreset!,
                      ),
                    if (item.mode == StudioMode.video)
                      _MetaTag(
                        icon: Icons.videocam_outlined,
                        text: item.cameraMovement.label,
                      ),
                    _MetaTag(
                      icon: Icons.timer_outlined,
                      text: '${item.durationSec}s',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: onRemix,
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                    label: const Text('Remix in Studio'),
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

class _MetaTag extends StatelessWidget {
  const _MetaTag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
