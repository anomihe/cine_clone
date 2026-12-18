import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/models.dart';
import '../../config.dart';
import '../../state/auth_controller.dart';
import '../../state/workspace_controller.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/usage.dart';
import '../../widgets/report_sheet.dart';
import '../../widgets/video_view.dart';
import 'past_chats_screen.dart';

/// Unified Google Flow–inspired AI Filmmaking Studio:
/// One active Project Workspace with seamless transitions across:
///  • Script & AI Director Chat (conversation + interactive multi-scene storyboard)
///  • Image Generation ("Ingredients" & Storyboard Keyframes via Gemini / Imagen)
///  • Video Generation (Veo Text-to-Video, Frame/Ingredient-to-Video, Camera Motion & Scenebuilder)
class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    this.onModeChanged,
    this.onOpenPlans,
    this.onOpenLibrary,
  });

  final ValueChanged<StudioMode>? onModeChanged;
  final VoidCallback? onOpenPlans;
  final VoidCallback? onOpenLibrary;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final _promptCtrl = TextEditingController();
  int _lastSeenRevision = -1;
  bool _ingredientsOnlyFilter = false;
  bool _showChatInScriptMode = false;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  void _syncComposerFromController(WorkspaceController ws) {
    if (ws.composerRevision != _lastSeenRevision) {
      _lastSeenRevision = ws.composerRevision;
      if (ws.composerDraft != null) {
        _promptCtrl.text = ws.composerDraft!;
        _promptCtrl.selection = TextSelection.collapsed(
          offset: _promptCtrl.text.length,
        );
      }
    }
  }

  void _switchMode(WorkspaceController ws, StudioMode next) {
    ws.setMode(next);
    widget.onModeChanged?.call(next);
  }

  Future<void> _submitOmnibox(WorkspaceController ws) async {
    final text = _promptCtrl.text.trim();
    FocusManager.instance.primaryFocus?.unfocus();

    switch (ws.mode) {
      case StudioMode.script:
        if (text.isEmpty) return;
        _promptCtrl.clear();
        setState(() => _showChatInScriptMode = true);
        try {
          await ws.send(text);
        } catch (_) {}
      case StudioMode.image:
        if (text.isEmpty) return;
        final created = await ws.generateFlowImage(text);
        if (created != null) _promptCtrl.clear();
      case StudioMode.video:
        await ws.submitFlowVideo(text);
        if (ws.submitError == null) _promptCtrl.clear();
    }
  }

  Future<void> _openProjectMenu(
    BuildContext context,
    WorkspaceController ws,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.add_circle_outline_rounded),
                title: const Text('New Flow Project'),
                subtitle: const Text(
                  'Start a fresh canvas; current work stays saved',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ws.startOver();
                  _promptCtrl.clear();
                },
              ),
              ListTile(
                leading: const Icon(Icons.forum_outlined),
                title: const Text('Past AI Director Sessions'),
                subtitle: const Text('Resume an earlier conversation thread'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final session = await Navigator.of(context).push<ChatSession>(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'PastChatsScreen'),
                      builder: (_) => const PastChatsScreen(),
                    ),
                  );
                  if (session != null) {
                    setState(() => _showChatInScriptMode = true);
                    await ws.openSession(session);
                  }
                },
              ),
              if (widget.onOpenLibrary != null)
                ListTile(
                  leading: const Icon(Icons.collections_bookmark_outlined),
                  title: const Text('Project Vault & Library'),
                  subtitle: const Text(
                    'Browse all saved scripts, frames, and clips',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.onOpenLibrary!();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openFramePicker(
    BuildContext context,
    WorkspaceController ws,
  ) async {
    if (ws.images.isEmpty && !ws.loadingImages) {
      await ws.loadImages();
    }
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.88,
        minChildSize: 0.4,
        builder: (ctx, scrollCtrl) => ListenableBuilder(
          listenable: ws,
          builder: (ctx, _) {
            final imgs = ws.images;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.extension_rounded, color: Brand.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Attach Start Frame & Ingredients',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap a generated frame to set it as the Start Frame, or toggle Ingredients for visual continuity.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: imgs.isEmpty
                        ? EmptyState(
                            icon: Icons.auto_awesome_outlined,
                            title: 'No generated frames yet',
                            message:
                                'Switch to Image mode to generate character Ingredients or scene keyframes first.',
                            action: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _switchMode(ws, StudioMode.image);
                              },
                              icon: const Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                              ),
                              label: const Text('Go to Image Mode'),
                            ),
                          )
                        : GridView.builder(
                            controller: scrollCtrl,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 1.05,
                                ),
                            itemCount: imgs.length,
                            itemBuilder: (ctx, index) {
                              final img = imgs[index];
                              final isStart = ws.startFrame?.id == img.id;
                              final isIng = ws.selectedIngredientIds.contains(
                                img.id,
                              );
                              return _FramePickerTile(
                                image: img,
                                bytes: ws.imageBytesCache[img.id],
                                onLoadBytes: () => ws.ensureImageBytes(img.id),
                                isStartFrame: isStart,
                                isIngredientSelected: isIng,
                                onSelectStartFrame: () {
                                  ws.attachStartFrame(isStart ? null : img);
                                },
                                onToggleIngredient: () {
                                  ws.toggleVideoIngredient(img.id);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    final user = context.watch<AuthController>().user;
    final scheme = Theme.of(context).colorScheme;
    _syncComposerFromController(ws);

    final used = ws.options?.used ?? user?.quotaUsed ?? 0;
    final limit = ws.options?.limit ?? user?.quotaLimit ?? 5;
    final creditsLeft = (limit - used).clamp(0, 99999);
    final usage = context.watch<AuthController>().usage;
    final freeLeft = AppConfig.billingEnabled || usage == null
        ? null
        : switch (ws.mode) {
            StudioMode.script => allowanceLeft(
              usage.chat,
              'message',
              'messages',
            ),
            StudioMode.image => allowanceLeft(usage.images, 'image', 'images'),
            StudioMode.video => allowanceLeft(
              usage.videos,
              'second of video',
              'seconds of video',
            ),
          };

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: InkWell(
          borderRadius: BorderRadius.circular(Radii.sm),
          onTap: () => _openProjectMenu(context, ws),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(Radii.sm),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LogoTile(size: 22),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    ws.projectTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (ws.ingredients.isNotEmpty)
            IconButton(
              tooltip: '${ws.ingredients.length} pinned Ingredients',
              onPressed: () {
                setState(() => _ingredientsOnlyFilter = true);
                _switchMode(ws, StudioMode.image);
              },
              icon: Badge(
                label: Text('${ws.ingredients.length}'),
                child: const Icon(Icons.extension_outlined, size: 20),
              ),
            ),
          if (freeLeft != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: UsagePill(label: freeLeft),
            )
          else if (AppConfig.billingEnabled && widget.onOpenPlans != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(Radii.sm),
                onTap: widget.onOpenPlans,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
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
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Main Unified Studio Canvas
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: switch (ws.mode) {
                StudioMode.script => _ScriptStudioCanvas(
                  ws: ws,
                  showChat: _showChatInScriptMode || ws.draft == null,
                  onToggleChatOrScript: () => setState(
                    () => _showChatInScriptMode = !_showChatInScriptMode,
                  ),
                  onGenerateScriptFromPrompt: () async {
                    final typed = _promptCtrl.text.trim();
                    final ok = await ws.generateScript(
                      typed.isNotEmpty ? typed : null,
                    );
                    if (ok) {
                      _promptCtrl.clear();
                      setState(() => _showChatInScriptMode = false);
                    }
                  },
                  onBatchGenerateKeyframes: () async {
                    widget.onModeChanged?.call(StudioMode.image);
                    await ws.generateScriptKeyframes();
                  },
                  onJumpToFullVideoRender: () {
                    if (ws.draft != null) {
                      ws.setDuration(ws.draft!.totalSeconds.clamp(4, 300));
                    }
                    _switchMode(ws, StudioMode.video);
                  },
                  onGenerateFrameForScene: (scene) async {
                    widget.onModeChanged?.call(StudioMode.image);
                    await ws.generateFrameForScene(scene);
                  },
                  onAnimateScene: (scene) {
                    ws.animateSceneToVideo(scene);
                    widget.onModeChanged?.call(StudioMode.video);
                  },
                ),
                StudioMode.image => _ImageStudioCanvas(
                  ws: ws,
                  ingredientsOnly: _ingredientsOnlyFilter,
                  onFilterChanged: (v) =>
                      setState(() => _ingredientsOnlyFilter = v),
                  onAnimateImage: (img) {
                    ws.animateImageToVideo(img);
                    widget.onModeChanged?.call(StudioMode.video);
                  },
                ),
                StudioMode.video => _VideoStudioCanvas(
                  ws: ws,
                  onOpenPlans: widget.onOpenPlans,
                  onPickFrame: () => _openFramePicker(context, ws),
                  onSwitchToScript: () => _switchMode(ws, StudioMode.script),
                ),
              },
            ),
          ),

          // Google Flow Multimodal Bottom Omnibox Composer
          _FlowOmniboxComposer(
            ws: ws,
            controller: _promptCtrl,
            onModeSelected: (m) => _switchMode(ws, m),
            onSubmit: () => _submitOmnibox(ws),
            onGenerateFullScript: () async {
              final typed = _promptCtrl.text.trim();
              final ok = await ws.generateScript(
                typed.isNotEmpty ? typed : null,
              );
              if (ok) {
                _promptCtrl.clear();
                setState(() => _showChatInScriptMode = false);
              }
            },
            onOpenFramePicker: () => _openFramePicker(context, ws),
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * 1. SCRIPT & AI DIRECTOR CANVAS
 * ========================================================================== */

class _ScriptStudioCanvas extends StatelessWidget {
  const _ScriptStudioCanvas({
    required this.ws,
    required this.showChat,
    required this.onToggleChatOrScript,
    required this.onGenerateScriptFromPrompt,
    required this.onBatchGenerateKeyframes,
    required this.onJumpToFullVideoRender,
    required this.onGenerateFrameForScene,
    required this.onAnimateScene,
  });

  final WorkspaceController ws;
  final bool showChat;
  final VoidCallback onToggleChatOrScript;
  final VoidCallback onGenerateScriptFromPrompt;
  final VoidCallback onBatchGenerateKeyframes;
  final VoidCallback onJumpToFullVideoRender;
  final ValueChanged<Scene> onGenerateFrameForScene;
  final ValueChanged<Scene> onAnimateScene;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (ws.loadingScript) {
      return const Center(child: CircularProgressIndicator());
    }

    // Storyboard Scene Editor view when a script draft exists and user isn't viewing chat
    if (ws.draft != null && !showChat) {
      final script = ws.draft!;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      script.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${script.scenes.length} scenes • ${WorkspaceController.formatDurationLabel(script.totalSeconds)} total • ${_saveStatusText(ws.saveState)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (ws.messages.isNotEmpty)
                TextButton.icon(
                  onPressed: onToggleChatOrScript,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  label: const Text('Chat'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Guided Flow Pipeline Card: Script -> Keyframe Images -> Full Stitched Video (up to 5m)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(Radii.md),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next in Flow: Generate scene keyframes or stitch the full ${WorkspaceController.formatDurationLabel(script.totalSeconds)} video',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: ws.generatingImage
                            ? null
                            : onBatchGenerateKeyframes,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                        label: const Text(
                          '1. Scene Images',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onJumpToFullVideoRender,
                        icon: const Icon(Icons.movie_filter_rounded, size: 15),
                        label: Text(
                          '2. Full Video (${WorkspaceController.formatDurationLabel(script.totalSeconds)})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (ws.saveError != null) ...[
            Notice(message: ws.saveError!),
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < script.scenes.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _StoryboardSceneCard(
                index: i,
                scene: script.scenes[i],
                canDelete: script.scenes.length > 1,
                onVisualChanged: (v) => ws.edit((s) => s.scenes[i].visual = v),
                onNarrationChanged: (v) =>
                    ws.edit((s) => s.scenes[i].narration = v),
                onDelete: () => ws.removeScene(i),
                onGenerateFrame: () =>
                    onGenerateFrameForScene(script.scenes[i]),
                onAnimateScene: () => onAnimateScene(script.scenes[i]),
              ),
            ),
          OutlinedButton.icon(
            onPressed: ws.addScene,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Scene Beat'),
          ),
        ],
      );
    }

    // AI Director Chat Conversation Stream
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        if (ws.draft != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: onToggleChatOrScript,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.theaters_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Active Storyboard: ${ws.draft!.title} (${ws.draft!.scenes.length} scenes)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const Text(
                      'View →',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (ws.chatError != null) ...[
          Notice(message: ws.chatError!),
          const SizedBox(height: 12),
        ],
        if (ws.generateError != null) ...[
          Notice(message: ws.generateError!),
          const SizedBox(height: 12),
        ],
        if (ws.messages.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: Column(
              children: [
                const IconBadge(icon: Icons.movie_edit, size: 64),
                const SizedBox(height: 16),
                Text(
                  'AI Director & Storyboarder',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Brainstorm characters, dialogue, and camera arcs—then turn any idea into editable storyboard scenes, keyframes, and Veo clips.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final spark in const [
                      '30s cyberpunk sneaker commercial in rainy Tokyo',
                      'Emotional short film about a lighthouse keeper',
                      'Luxury watch macro product trailer with dramatic lighting',
                    ])
                      ActionChip(
                        label: Text(
                          spark,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => ws.setComposerPrompt(spark),
                      ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          for (final msg in ws.messages)
            Align(
              alignment: msg.isUser
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 340),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: msg.isUser
                      ? scheme.surfaceContainerHighest
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  border: msg.isUser
                      ? null
                      : Border.all(color: scheme.outlineVariant),
                ),
                child: msg.isUser
                    ? Text(
                        msg.content,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.content,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ReportButton(
                              targetType: 'CHAT_MESSAGE',
                              targetId:
                                  msg.id.startsWith('local-') ||
                                      msg.id.startsWith('reply-')
                                  ? null
                                  : msg.id,
                              size: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          if (ws.chatPending)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Director is thinking…',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: ws.generating ? null : onGenerateScriptFromPrompt,
            icon: ws.generating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(
              ws.generating
                  ? 'Building multi-scene storyboard…'
                  : 'Turn Conversation into Storyboard Script',
            ),
          ),
        ],
      ],
    );
  }

  static String _saveStatusText(SaveState state) => switch (state) {
    SaveState.saved => 'Saved',
    SaveState.dirty => 'Unsaved edits',
    SaveState.saving => 'Saving…',
    SaveState.error => 'Save error',
  };
}

class _StoryboardSceneCard extends StatelessWidget {
  const _StoryboardSceneCard({
    required this.index,
    required this.scene,
    required this.canDelete,
    required this.onVisualChanged,
    required this.onNarrationChanged,
    required this.onDelete,
    required this.onGenerateFrame,
    required this.onAnimateScene,
  });

  final int index;
  final Scene scene;
  final bool canDelete;
  final ValueChanged<String> onVisualChanged;
  final ValueChanged<String> onNarrationChanged;
  final VoidCallback onDelete;
  final VoidCallback onGenerateFrame;
  final VoidCallback onAnimateScene;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Text(
                  'SCENE ${index + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (scene.shotType != null)
                Text(
                  scene.shotType!.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const Spacer(),
              Text(
                '${scene.durationSec}s',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (canDelete)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  onPressed: onDelete,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: ValueKey('visual-$index-${scene.number}'),
            initialValue: scene.visual,
            minLines: 2,
            maxLines: 4,
            onChanged: onVisualChanged,
            decoration: const InputDecoration(
              labelText: 'Visual shot & camera prompt',
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: ValueKey('narration-$index-${scene.number}'),
            initialValue: scene.narration,
            minLines: 1,
            maxLines: 3,
            onChanged: onNarrationChanged,
            decoration: const InputDecoration(
              labelText: 'Voiceover / dialogue',
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          // Google Flow Cross-Mode Bridges: Generate Keyframe Image OR Animate directly to Video!
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onGenerateFrame,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                  label: const Text(
                    'Generate Frame',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onAnimateScene,
                  icon: const Icon(Icons.movie_filter_rounded, size: 15),
                  label: const Text(
                    'Animate Shot',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * 2. IMAGE ("INGREDIENTS" & STORYBOARD FRAMES) CANVAS
 * ========================================================================== */

class _ImageStudioCanvas extends StatelessWidget {
  const _ImageStudioCanvas({
    required this.ws,
    required this.ingredientsOnly,
    required this.onFilterChanged,
    required this.onAnimateImage,
  });

  final WorkspaceController ws;
  final bool ingredientsOnly;
  final ValueChanged<bool> onFilterChanged;
  final ValueChanged<FlowImage> onAnimateImage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = ingredientsOnly ? ws.ingredients : ws.images;

    return RefreshIndicator(
      onRefresh: ws.loadImages,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('All Frames (${ws.images.length})'),
                selected: !ingredientsOnly,
                onSelected: (_) => onFilterChanged(false),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.extension_rounded, size: 15),
                label: Text('Ingredients (${ws.ingredients.length})'),
                selected: ingredientsOnly,
                onSelected: (_) => onFilterChanged(true),
              ),
            ],
          ),
          if (ws.imageError != null) ...[
            const SizedBox(height: 12),
            Notice(message: ws.imageError!),
          ],
          if (ws.generatingImage) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(Radii.md),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: const Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Rendering cinematic frame with Imagen…',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (visible.isEmpty && !ws.generatingImage)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: EmptyState(
                icon: Icons.auto_awesome_outlined,
                title: ingredientsOnly
                    ? 'No pinned Ingredients yet'
                    : 'Craft your visual Ingredients',
                message:
                    'Generate character sheets, props, or scene keyframes below—then pin them as Ingredients or tap "Animate" to turn any still into a Veo video shot.',
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              itemCount: visible.length,
              itemBuilder: (ctx, i) {
                final img = visible[i];
                return _FlowImageCard(
                  image: img,
                  bytes: ws.imageBytesCache[img.id],
                  onLoadBytes: () => ws.ensureImageBytes(img.id),
                  onToggleIngredient: () => ws.toggleIngredient(img),
                  onAnimate: () => onAnimateImage(img),
                  onDelete: () => ws.deleteFlowImage(img),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FlowImageCard extends StatefulWidget {
  const _FlowImageCard({
    required this.image,
    required this.bytes,
    required this.onLoadBytes,
    required this.onToggleIngredient,
    required this.onAnimate,
    required this.onDelete,
  });

  final FlowImage image;
  final Uint8List? bytes;
  final VoidCallback onLoadBytes;
  final VoidCallback onToggleIngredient;
  final VoidCallback onAnimate;
  final VoidCallback onDelete;

  @override
  State<_FlowImageCard> createState() => _FlowImageCardState();
}

class _FlowImageCardState extends State<_FlowImageCard> {
  @override
  void initState() {
    super.initState();
    if (widget.bytes == null) widget.onLoadBytes();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(
          color: widget.image.isIngredient
              ? Brand.sun.withValues(alpha: 0.65)
              : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.bytes != null)
                  Image.memory(widget.bytes!, fit: BoxFit.cover)
                else
                  Container(
                    color: scheme.surfaceContainerHighest,
                    child: const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                Positioned(
                  top: 6,
                  left: 6,
                  child: InkWell(
                    onTap: widget.onToggleIngredient,
                    borderRadius: BorderRadius.circular(Radii.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.extension_rounded,
                            size: 13,
                            color: widget.image.isIngredient
                                ? Brand.sun
                                : Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.image.isIngredient ? 'Ingredient' : 'Pin',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 15),
                    onPressed: widget.onDelete,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.image.displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      height: 24,
                      child: ReportButton(
                        targetType: 'IMAGE',
                        targetId: widget.image.id,
                        size: 15,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 30,
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: widget.onAnimate,
                    icon: const Icon(Icons.movie_filter_rounded, size: 14),
                    label: const Text(
                      'Animate → Video',
                      style: TextStyle(fontSize: 11.5),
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

/* ============================================================================
 * 3. VIDEO & SCENEBUILDER CANVAS
 * ========================================================================== */

class _VideoStudioCanvas extends StatelessWidget {
  const _VideoStudioCanvas({
    required this.ws,
    required this.onOpenPlans,
    required this.onPickFrame,
    required this.onSwitchToScript,
  });

  final WorkspaceController ws;
  final VoidCallback? onOpenPlans;
  final VoidCallback onPickFrame;
  final VoidCallback onSwitchToScript;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeJob = ws.job;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: [
        // Google Flow Scenebuilder Sequence Strip
        if (ws.projectVideos.isNotEmpty) ...[
          Row(
            children: [
              const Icon(
                Icons.view_carousel_outlined,
                size: 18,
                color: Brand.accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Scenebuilder (${ws.projectVideos.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: ws.newVideo,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('New Shot'),
              ),
            ],
          ),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ws.projectVideos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final clip = ws.projectVideos[i];
                final selected = activeJob?.id == clip.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => ws.selectProjectVideo(clip),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary.withValues(alpha: 0.14)
                          : scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? scheme.primary
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Shot ${ws.projectVideos.length - i}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: selected ? scheme.primary : scheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 8),
                        VideoStatusPill(job: clip),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],

        if (ws.submitError != null) ...[
          Notice(
            message: ws.submitError!.message,
            action:
                ws.submitError!.isLimitReached &&
                    AppConfig.billingEnabled &&
                    onOpenPlans != null
                ? FilledButton.tonal(
                    onPressed: onOpenPlans,
                    child: const Text('Upgrade Credits'),
                  )
                : null,
          ),
          const SizedBox(height: 12),
        ],

        if (activeJob != null) ...[
          Container(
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
                    Expanded(
                      child: Text(
                        activeJob.scriptTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    VideoStatusPill(job: activeJob),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _ChipBadge(
                      icon: Icons.aspect_ratio_rounded,
                      text: activeJob.aspectRatio.label,
                    ),
                    _ChipBadge(
                      icon: Icons.videocam_outlined,
                      text: activeJob.cameraMovement.label,
                    ),
                    _ChipBadge(
                      icon: Icons.timer_outlined,
                      text: '${activeJob.durationSec}s',
                    ),
                    if (activeJob.sourceImageId != null)
                      const _ChipBadge(
                        icon: Icons.image_outlined,
                        text: 'Frame-to-Video',
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (activeJob.inFlight) ...[
                  _RenderProgress(job: activeJob),
                ] else if (activeJob.status == VideoStatus.completed) ...[
                  VideoPlayerCard(job: activeJob),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => shareVideo(context, activeJob),
                          icon: const Icon(Icons.ios_share_rounded, size: 17),
                          label: const Text('Save / Share MP4'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: ws.newVideo,
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Next Shot'),
                      ),
                      ReportButton(targetType: 'VIDEO', targetId: activeJob.id),
                    ],
                  ),
                ] else if (activeJob.failureReason != null) ...[
                  Notice(message: activeJob.failureReason!),
                ],
              ],
            ),
          ),
        ] else ...[
          // Ready-to-Direct Viewfinder Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(Radii.lg),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                const IconBadge(icon: Icons.movie_filter_rounded, size: 64),
                const SizedBox(height: 14),
                Text(
                  ws.startFrame != null
                      ? 'Frame-to-Video Ready'
                      : ws.draft != null
                      ? 'Storyboard Ready to Render'
                      : 'Direct a Cinema Shot',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  ws.startFrame != null
                      ? 'Start Frame "${ws.startFrame!.displayLabel}" is locked in. Pick a camera motion below and describe the action.'
                      : ws.draft != null
                      ? 'Your "${ws.draft!.title}" script (${ws.draft!.scenes.length} scenes) is loaded—tap Generate below to render the sequence, or type a custom single-shot prompt.'
                      : 'Type any shot prompt below, or attach a generated Ingredient image as your Start Frame.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onPickFrame,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 17,
                      ),
                      label: Text(
                        ws.startFrame == null
                            ? 'Attach Start Frame / Ingredient'
                            : 'Change Start Frame',
                      ),
                    ),
                    if (ws.draft != null)
                      FilledButton.tonalIcon(
                        onPressed: ws.submitting
                            ? null
                            : () => ws.submitFlowVideo(''),
                        icon: const Icon(Icons.theaters_rounded, size: 17),
                        label: const Text('Render Full Storyboard'),
                      )
                    else
                      TextButton.icon(
                        onPressed: onSwitchToScript,
                        icon: const Icon(Icons.auto_stories_outlined, size: 17),
                        label: const Text('Write Script First'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ChipBadge extends StatelessWidget {
  const _ChipBadge({required this.icon, required this.text});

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

/* ============================================================================
 * 4. GOOGLE FLOW MULTIMODAL BOTTOM OMNIBOX COMPOSER
 * ========================================================================== */

class _FlowOmniboxComposer extends StatelessWidget {
  const _FlowOmniboxComposer({
    required this.ws,
    required this.controller,
    required this.onModeSelected,
    required this.onSubmit,
    required this.onGenerateFullScript,
    required this.onOpenFramePicker,
  });

  final WorkspaceController ws;
  final TextEditingController controller;
  final ValueChanged<StudioMode> onModeSelected;
  final VoidCallback onSubmit;
  final VoidCallback onGenerateFullScript;
  final VoidCallback onOpenFramePicker;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy =
        ws.chatPending || ws.generating || ws.generatingImage || ws.submitting;

    final placeholder = switch (ws.mode) {
      StudioMode.script => 'Chat with AI Director or describe a story…',
      StudioMode.image => 'Describe a character Ingredient or scene frame…',
      StudioMode.video =>
        ws.startFrame != null
            ? 'Describe how this Start Frame should move…'
            : 'Describe your shot, lighting, and action…',
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Attached Start Frame & Ingredients Preview Bar (in Video mode)
          if (ws.mode == StudioMode.video &&
              (ws.startFrame != null || ws.selectedIngredientIds.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (ws.startFrame != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InputChip(
                          avatar: const Icon(Icons.image_rounded, size: 16),
                          label: Text(
                            'Start: ${ws.startFrame!.displayLabel}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onDeleted: () => ws.attachStartFrame(null),
                        ),
                      ),
                    if (ws.selectedIngredientIds.isNotEmpty)
                      InputChip(
                        avatar: const Icon(Icons.extension_rounded, size: 16),
                        label: Text(
                          '${ws.selectedIngredientIds.length} Ingredient(s)',
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: onOpenFramePicker,
                      ),
                  ],
                ),
              ),
            ),

          // Contextual Filmmaking Controls Strip
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: switch (ws.mode) {
                StudioMode.script => [
                  PopupMenuButton<int>(
                    onSelected: ws.setScriptTargetDuration,
                    itemBuilder: (_) => [
                      for (final (sec, label) in const [
                        (15, '15s Short / Reel'),
                        (30, '30s Marketing Ad'),
                        (60, '1 Min Story'),
                        (120, '2 Min Short Film'),
                        (300, '5 Min Full Story'),
                      ])
                        if (ws.fitsPlan(sec))
                          PopupMenuItem(value: sec, child: Text(label)),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.timer_outlined, size: 15),
                      label: Text(
                        'Length: ${WorkspaceController.formatDurationLabel(ws.scriptTargetDurationSec)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: Text(
                      'Request ${WorkspaceController.formatDurationLabel(ws.scriptTargetDurationSec)} Script',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: busy ? null : onGenerateFullScript,
                  ),
                ],
                StudioMode.image => [
                  // Aspect ratio cycle
                  ActionChip(
                    avatar: const Icon(Icons.aspect_ratio_rounded, size: 15),
                    label: Text(
                      ws.imageAspectRatio.label,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      final next = switch (ws.imageAspectRatio) {
                        VideoShape.landscape => VideoShape.portrait,
                        VideoShape.portrait => VideoShape.square,
                        VideoShape.square => VideoShape.landscape,
                      };
                      ws.setImageAspectRatio(next);
                    },
                  ),
                  const SizedBox(width: 6),
                  // Style preset selector
                  PopupMenuButton<String>(
                    onSelected: ws.setImageStyle,
                    itemBuilder: (_) => [
                      for (final style in WorkspaceController.imageStylePresets)
                        PopupMenuItem(value: style, child: Text(style)),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.palette_outlined, size: 15),
                      label: Text(
                        ws.imageStyle,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilterChip(
                    selected: ws.pinNextAsIngredient,
                    onSelected: ws.setPinNextAsIngredient,
                    label: const Text(
                      'Pin Ingredient',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
                StudioMode.video => [
                  // Video Aspect Ratio
                  ActionChip(
                    avatar: const Icon(Icons.aspect_ratio_rounded, size: 15),
                    label: Text(
                      (ws.aspectRatio ?? VideoShape.landscape).label,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      final next =
                          (ws.aspectRatio ?? VideoShape.landscape) ==
                              VideoShape.landscape
                          ? VideoShape.portrait
                          : VideoShape.landscape;
                      ws.setAspectRatio(next);
                    },
                  ),
                  const SizedBox(width: 6),
                  // Duration Picker (supports 6s clips up to 5-minute stitched stories)
                  PopupMenuButton<int>(
                    onSelected: ws.setDuration,
                    itemBuilder: (_) => [
                      for (final d
                          in (ws.options?.durations ??
                              const [6, 15, 30, 60, 120, 300]))
                        if (ws.fitsPlan(d))
                          PopupMenuItem(
                            value: d,
                            child: Text(
                              AppConfig.billingEnabled
                                  ? '${WorkspaceController.formatDurationLabel(d)} (${WorkspaceController.creditCostForDuration(d)} credits)'
                                  : WorkspaceController.formatDurationLabel(d),
                            ),
                          ),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.timer_outlined, size: 15),
                      label: Text(
                        AppConfig.billingEnabled
                            ? '${WorkspaceController.formatDurationLabel(ws.duration ?? 15)} · ${WorkspaceController.creditCostForDuration(ws.duration ?? 15)} credits'
                            : WorkspaceController.formatDurationLabel(
                                ws.duration ?? 15,
                              ),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Camera Motion Picker
                  PopupMenuButton<CameraMotion>(
                    onSelected: ws.setCameraMotion,
                    itemBuilder: (_) => [
                      for (final m in CameraMotion.values)
                        PopupMenuItem(value: m, child: Text(m.label)),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.videocam_outlined, size: 15),
                      label: Text(
                        ws.cameraMotion.label,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 15,
                    ),
                    label: const Text(
                      'Frame / Ingredient',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: onOpenFramePicker,
                  ),
                ],
              },
            ),
          ),
          const SizedBox(height: 8),

          // Unified Mode Switcher Pills (Script | Image | Video)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Row(
              children: [
                for (final (m, icon, title) in const [
                  (
                    StudioMode.script,
                    Icons.chat_bubble_outline_rounded,
                    'Script',
                  ),
                  (StudioMode.image, Icons.auto_awesome_outlined, 'Image'),
                  (StudioMode.video, Icons.movie_filter_outlined, 'Video'),
                ])
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onModeSelected(m),
                      child: AnimatedContainer(
                        duration: Motion.fast,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: ws.mode == m
                              ? scheme.surfaceContainerHighest
                              : null,
                          borderRadius: BorderRadius.circular(Radii.sm),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              icon,
                              size: 14,
                              color: ws.mode == m
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ws.mode == m
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Prompt Input + Glowing Action Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) {
                    if (!busy) onSubmit();
                  },
                  decoration: InputDecoration(
                    hintText: placeholder,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                width: 44,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: IconButton(
                    onPressed: busy ? null : onSubmit,
                    icon: busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: scheme.onPrimary,
                            ),
                          )
                        : Icon(
                            ws.mode == StudioMode.script
                                ? Icons.arrow_upward_rounded
                                : Icons.auto_awesome_rounded,
                            color: scheme.onPrimary,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FramePickerTile extends StatefulWidget {
  const _FramePickerTile({
    required this.image,
    required this.bytes,
    required this.onLoadBytes,
    required this.isStartFrame,
    required this.isIngredientSelected,
    required this.onSelectStartFrame,
    required this.onToggleIngredient,
  });

  final FlowImage image;
  final Uint8List? bytes;
  final VoidCallback onLoadBytes;
  final bool isStartFrame;
  final bool isIngredientSelected;
  final VoidCallback onSelectStartFrame;
  final VoidCallback onToggleIngredient;

  @override
  State<_FramePickerTile> createState() => _FramePickerTileState();
}

class _FramePickerTileState extends State<_FramePickerTile> {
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
      onTap: widget.onSelectStartFrame,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(
            width: widget.isStartFrame ? 2.2 : 1,
            color: widget.isStartFrame ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.bytes != null)
              Image.memory(widget.bytes!, fit: BoxFit.cover)
            else
              Container(color: scheme.surfaceContainerHighest),
            if (widget.isStartFrame)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Text(
                    'START FRAME',
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 6,
              right: 6,
              child: InkWell(
                onTap: widget.onToggleIngredient,
                borderRadius: BorderRadius.circular(Radii.sm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isIngredientSelected
                        ? Brand.sun
                        : Colors.black54,
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Text(
                    widget.isIngredientSelected
                        ? '✓ Ingredient'
                        : '+ Ingredient',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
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

/// Progress for a render in flight. Says plainly whether it is waiting to
/// start or rendering, how long it has taken, and when it is slower than
/// usual, instead of a bar sitting at 0%.
class _RenderProgress extends StatelessWidget {
  const _RenderProgress({required this.job});

  final VideoJob job;

  static String _elapsed(Duration d) {
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    return '${d.inHours} h ${d.inMinutes % 60} min';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final waited = DateTime.now().difference(job.createdAt);
    final queued = job.status == VideoStatus.queued;
    final hasProgress = (job.progress ?? 0) > 0;

    final headline = queued
        ? 'Waiting to start · ${_elapsed(waited)}'
        : '${job.progressLabel ?? 'Rendering'} · ${_elapsed(waited)}';
    final slow = queued ? waited.inMinutes >= 3 : waited.inMinutes >= 10;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          // Moving bar until real scene progress arrives.
          value: hasProgress ? job.progress : null,
          minHeight: 6,
          borderRadius: BorderRadius.circular(99),
        ),
        const SizedBox(height: 8),
        Text(
          headline,
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
        if (slow) ...[
          const SizedBox(height: 10),
          Notice(
            tone: Tone.warning,
            message: queued
                ? 'This is taking longer than usual to start. If it has not '
                      'started within 15 minutes it will be stopped and your '
                      'allowance returned, so you can try again.'
                : 'Longer videos take a while to render. You can leave this '
                      'screen; it keeps rendering and appears in your Library.',
          ),
        ],
      ],
    );
  }
}
