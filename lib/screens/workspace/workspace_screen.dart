import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/models.dart';
import '../../state/workspace_controller.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/video_view.dart';
import 'past_chats_screen.dart';
import '../../brand.dart';

/// The create flow in three steps: Idea (chat), Script (edit) and Video (settings, progress, result).
class WorkspaceScreen extends StatelessWidget {
  const WorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [LogoTile(size: 32), SizedBox(width: 12), Text('Create')],
        ),
        actions: [
          IconButton(
            tooltip: 'Past chats',
            icon: const Icon(Icons.forum_outlined),
            onPressed: () async {
              final session = await Navigator.of(context).push<ChatSession>(
                MaterialPageRoute(
                  settings: const RouteSettings(name: 'PastChatsScreen'),
                  builder: (_) => const PastChatsScreen(),
                ),
              );
              if (session != null) ws.openSession(session);
            },
          ),
          IconButton(
            tooltip: 'Start over',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: ws.messages.isEmpty && ws.draft == null
                ? null
                : () => _confirmStartOver(context, ws),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: _StepBar(step: ws.step, onTap: ws.goTo),
        ),
      ),
      body: switch (ws.step) {
        WorkspaceStep.idea => const _IdeaStep(),
        WorkspaceStep.script => const _ScriptStep(),
        WorkspaceStep.video => const _VideoStep(),
      },
    );
  }

  Future<void> _confirmStartOver(
    BuildContext context,
    WorkspaceController ws,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Start a new project?'),
        content: const Text(
          'Your current chat and script stay saved in History and Past chats.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Start over'),
          ),
        ],
      ),
    );
    if (ok == true) ws.startOver();
  }
}

/// Idea → Script → Video, with numbered steps joined by a progress line.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.onTap});
  final WorkspaceStep step;
  final ValueChanged<WorkspaceStep> onTap;

  static const _labels = ['Idea', 'Script', 'Video'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            for (final s in WorkspaceStep.values)
              Expanded(child: _segment(context, scheme, s)),
          ],
        ),
      ),
    );
  }

  Widget _segment(BuildContext context, ColorScheme scheme, WorkspaceStep s) {
    final i = s.index;
    final active = s == step;
    final done = i < step.index;
    final fg = active ? Colors.white : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: active,
      label: _labels[i],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(s),
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.standard,
          height: 38,
          decoration: BoxDecoration(
            gradient: active ? scheme.brandGradient : null,
            borderRadius: BorderRadius.circular(99),
            boxShadow: active ? scheme.glow(0.35) : null,
          ),
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: Motion.fast,
                  child: done
                      ? Icon(
                          Icons.check_circle_rounded,
                          key: const ValueKey('done'),
                          size: 16,
                          color: scheme.primary,
                        )
                      : Text(
                          '${i + 1}',
                          key: const ValueKey('n'),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: fg.withValues(alpha: active ? 0.8 : 1),
                          ),
                        ),
                ),
                const SizedBox(width: 7),
                Text(
                  _labels[i],
                  style: TextStyle(
                    fontFamily: Brand.display,
                    fontWeight: active || done
                        ? FontWeight.w700
                        : FontWeight.w600,
                    fontSize: 14,
                    color: done ? scheme.onSurface : fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/* Idea                                                                */
/* ------------------------------------------------------------------ */

class _IdeaStep extends StatefulWidget {
  const _IdeaStep();

  @override
  State<_IdeaStep> createState() => _IdeaStepState();
}

class _IdeaStepState extends State<_IdeaStep> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  static const _starters = [
    (Icons.rocket_launch_outlined, 'A lone astronaut finds a garden on Mars'),
    (
      Icons.local_cafe_outlined,
      'A 30-second ad for a neighbourhood coffee shop',
    ),
    (Icons.wb_twilight_rounded, 'A street food vendor in Lagos at dawn'),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ws = context.watch<WorkspaceController>();
    if (ws.pendingIdea != null && ws.pendingIdea!.isNotEmpty) {
      final idea = ws.pendingIdea!;
      ws.pendingIdea = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _input.text = idea;
          _input.selection = TextSelection.fromPosition(
            TextPosition(offset: idea.length),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final ws = context.read<WorkspaceController>();
    final value = text ?? _input.text;
    if (value.trim().isEmpty) return;
    _input.clear();
    try {
      await ws.send(value);
    } catch (_) {
      // Give the text back so nothing is lost.
      if (_input.text.isEmpty) _input.text = value;
    }
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    final scheme = Theme.of(context).colorScheme;
    final hasUserText = ws.messages.any((m) => m.isUser);
    if (ws.chatPending) _toBottom();

    return Column(
      children: [
        Expanded(
          child: ws.messages.isEmpty && !ws.chatPending
              ? GlowBackground(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                    children: [
                      FadeSlideIn(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
                              decoration: BoxDecoration(
                                color: scheme.glass,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.auto_awesome,
                                    size: 15,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'AI video studio',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'What do you want to',
                              style: Theme.of(
                                context,
                              ).textTheme.headlineLarge?.copyWith(fontSize: 34),
                            ),
                            GradientText(
                              'make today?',
                              style: Theme.of(
                                context,
                              ).textTheme.headlineLarge?.copyWith(fontSize: 34),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Describe an idea and chat it through. When it feels right, generate a scene-by-scene script.',
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      const FadeSlideIn(
                        delay: Duration(milliseconds: 100),
                        child: SectionLabel('Try one of these'),
                      ),
                      for (final (i, (icon, s)) in _starters.indexed)
                        FadeSlideIn(
                          delay: Duration(milliseconds: 160 + 70 * i),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _StarterCard(
                              icon: icon,
                              text: s,
                              onTap: () => _send(s),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: ws.messages.length + (ws.chatPending ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == ws.messages.length) return const _TypingBubble();
                    return _MessageBubble(message: ws.messages[i]);
                  },
                ),
        ),
        if (ws.chatError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Notice(message: ws.chatError!),
          ),
        if (ws.generateError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Notice(message: ws.generateError!),
          ),
        if (hasUserText || ws.draft != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: ws.draft != null && !ws.generating
                  ? Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => ws.generateScript(),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Regenerate'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: LoadingButton(
                            onPressed: () => ws.goTo(WorkspaceStep.script),
                            icon: Icons.description_outlined,
                            label: 'Open script',
                          ),
                        ),
                      ],
                    )
                  : LoadingButton(
                      label: ws.generating
                          ? 'Writing your script…'
                          : 'Generate script',
                      icon: Icons.auto_awesome,
                      loading: ws.generating,
                      onPressed: ws.chatPending
                          ? null
                          : () => ws.generateScript(),
                    ),
            ),
          ),
        _Composer(controller: _input, enabled: !ws.chatPending, onSend: _send),
      ],
    );
  }
}

/// One suggested idea on the empty Create screen.
class _StarterCard extends StatelessWidget {
  const _StarterCard({
    required this.icon,
    required this.text,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Pressable(
      child: Material(
        color: scheme.glass,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: scheme.brandGradient,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: scheme.glow(0.4),
                  ),
                  child: Icon(icon, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_outward_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool enabled;
  final void Function([String?]) onSend;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;
    final enabled = widget.enabled;
    final onSend = widget.onSend;
    final focused = _focus.hasFocus;
    return Container(
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: SafeArea(
        top: false,
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.standard,
          padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(Radii.xl),
            border: Border.all(
              color: focused
                  ? scheme.primary.withValues(alpha: 0.7)
                  : scheme.outlineVariant,
              width: focused ? 1.4 : 1,
            ),
            boxShadow: focused ? scheme.glow(0.45) : scheme.lift,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: _focus,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Describe your idea…',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: enabled ? (_) => onSend() : null,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Opacity(
                  opacity: enabled ? 1 : 0.5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: scheme.brandGradient,
                      shape: BoxShape.circle,
                      boxShadow: enabled ? scheme.glow(0.35) : null,
                    ),
                    child: IconButton(
                      tooltip: 'Send',
                      color: Colors.white,
                      onPressed: enabled ? () => onSend() : null,
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = message.isUser;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) ...[const LogoTile(size: 28), const SizedBox(width: 8)],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: mine ? scheme.brandGradient : null,
                color: mine ? null : scheme.surfaceContainerHigh,
                border: mine ? null : Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(mine ? 20 : 6),
                  bottomRight: Radius.circular(mine ? 6 : 20),
                ),
              ),
              child: SelectableText(
                message.content,
                style: TextStyle(
                  color: mine ? Colors.white : scheme.onSurface,
                  height: 1.45,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LogoTile(size: 28),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
              ),
            ),
            child: const _TypingDots(),
          ),
        ],
      ),
    );
  }
}

/// Three dots rising in turn while the assistant is writing.
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${AppBrand.name} is typing',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Builder(
                builder: (context) {
                  // Each dot peaks a third of a cycle after the previous one.
                  final phase = (_c.value - i * 0.18) % 1.0;
                  final t = phase < 0.5
                      ? Curves.easeInOut.transform(1 - (phase * 4 - 1).abs())
                      : 0.0;
                  return Transform.translate(
                    offset: Offset(0, -4 * t),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          scheme.primary,
                          t,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/* Script                                                              */
/* ------------------------------------------------------------------ */

class _ScriptStep extends StatelessWidget {
  const _ScriptStep();

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();

    if (ws.loadingScript || ws.generating) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(ws.generating ? 'Writing your script…' : 'Opening script…'),
          ],
        ),
      );
    }
    final draft = ws.draft;
    if (draft == null) {
      return EmptyState(
        icon: Icons.description_outlined,
        title: ws.generateError ?? 'No script yet',
        message: 'Chat about your idea first, then tap Generate script.',
        action: FilledButton(
          onPressed: () => ws.goTo(WorkspaceStep.idea),
          child: const Text('Go to Idea'),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _SaveIndicator(
                state: ws.saveState,
                error: ws.saveError,
                onRetry: ws.save,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: ValueKey('title-${draft.id}'),
                initialValue: draft.title,
                maxLines: null,
                style: Theme.of(context).textTheme.headlineSmall,
                decoration: const InputDecoration(
                  hintText: 'Title',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) => ws.edit((s) => s.title = v),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _MetaChip(
                    icon: Icons.view_agenda_outlined,
                    label: '${draft.scenes.length} scenes',
                  ),
                  _MetaChip(
                    icon: Icons.timer_outlined,
                    label: 'about ${draft.totalSeconds}s',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < draft.scenes.length; i++)
                _SceneCard(
                  key: ObjectKey(draft.scenes[i]),
                  index: i,
                  scene: draft.scenes[i],
                  count: draft.scenes.length,
                ),
              OutlinedButton.icon(
                onPressed: ws.addScene,
                icon: const Icon(Icons.add),
                label: const Text('Add scene'),
              ),
            ],
          ),
        ),
        _BottomBar(
          child: LoadingButton(
            onPressed: draft.scenes.isEmpty
                ? null
                : () => ws.goTo(WorkspaceStep.video),
            icon: Icons.movie_creation_outlined,
            label: 'Continue to video',
          ),
        ),
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveIndicator extends StatelessWidget {
  const _SaveIndicator({
    required this.state,
    required this.error,
    required this.onRetry,
  });
  final SaveState state;
  final String? error;
  final Future<bool> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (state == SaveState.error) {
      return Notice(
        message: error ?? 'Your changes were not saved.',
        title: 'Not saved',
        action: TextButton(onPressed: onRetry, child: const Text('Try again')),
      );
    }
    final (icon, label) = switch (state) {
      SaveState.saved => (Icons.cloud_done_outlined, 'All changes saved'),
      SaveState.dirty => (Icons.edit_outlined, 'Editing…'),
      SaveState.saving => (Icons.cloud_upload_outlined, 'Saving…'),
      SaveState.error => (Icons.error_outline, ''),
    };
    return Row(
      children: [
        Icon(icon, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
      ],
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    super.key,
    required this.index,
    required this.scene,
    required this.count,
  });
  final int index;
  final Scene scene;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ws = context.read<WorkspaceController>();
    final scheme = Theme.of(context).colorScheme;
    final meta = [
      scene.shotType,
      scene.cameraMovement,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 6, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: scheme.brandGradient,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Scene ${index + 1}',
                    style: const TextStyle(
                      fontFamily: Brand.display,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      meta,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Scene options',
                    onSelected: (v) {
                      if (v == 'up') ws.moveScene(index, index - 1);
                      if (v == 'down') ws.moveScene(index, index + 1);
                      if (v == 'delete') ws.removeScene(index);
                    },
                    itemBuilder: (_) => [
                      if (index > 0)
                        const PopupMenuItem(
                          value: 'up',
                          child: Text('Move up'),
                        ),
                      if (index < count - 1)
                        const PopupMenuItem(
                          value: 'down',
                          child: Text('Move down'),
                        ),
                      if (count > 1)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete scene'),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      initialValue: scene.visual,
                      minLines: 2,
                      maxLines: 8,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'What the camera sees',
                        alignLabelWithHint: true,
                      ),
                      onChanged: (v) => ws.edit((_) => scene.visual = v),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: scene.narration,
                      minLines: 1,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Narration',
                        alignLabelWithHint: true,
                      ),
                      onChanged: (v) => ws.edit((_) => scene.narration = v),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text('${scene.durationSec}s'),
                        Expanded(
                          child: Slider(
                            value: scene.durationSec.clamp(1, 20).toDouble(),
                            min: 1,
                            max: 20,
                            divisions: 19,
                            label: '${scene.durationSec}s',
                            onChanged: (v) =>
                                ws.edit((_) => scene.durationSec = v.round()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/* Video                                                               */
/* ------------------------------------------------------------------ */

class _VideoStep extends StatelessWidget {
  const _VideoStep();

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    final job = ws.job;

    if (ws.draft == null && job == null) {
      return EmptyState(
        icon: Icons.movie_outlined,
        title: 'No script yet',
        message:
            'Generate and review a script first. Your video settings will appear here.',
        action: FilledButton(
          onPressed: () => ws.goTo(WorkspaceStep.idea),
          child: const Text('Go to Idea'),
        ),
      );
    }
    if (job != null) return _JobView(job: job);
    return const _VideoSettings();
  }
}

class _VideoSettings extends StatelessWidget {
  const _VideoSettings();

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    final scheme = Theme.of(context).colorScheme;
    final o = ws.options;
    final limitReached =
        (o?.limitReached ?? false) || (ws.submitError?.isLimitReached ?? false);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: ws.loadOptions,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (ws.draft != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                      child: Row(
                        children: [
                          const IconBadge(icon: Icons.description_outlined),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ws.draft!.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  '${ws.draft!.scenes.length} scenes',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => ws.goTo(WorkspaceStep.script),
                            child: const Text('Edit'),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                if (ws.optionsError != null)
                  Notice(
                    message: ws.optionsError!,
                    action: TextButton(
                      onPressed: ws.loadOptions,
                      child: const Text('Try again'),
                    ),
                  )
                else if (o == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  const SectionLabel('Shape'),
                  Row(
                    children: [
                      for (final r in o.aspectRatios) ...[
                        if (r != o.aspectRatios.first)
                          const SizedBox(width: 12),
                        Expanded(
                          child: _ShapeCard(
                            ratio: r,
                            selected: ws.aspectRatio == r,
                            onTap: () => ws.setAspectRatio(r),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  const SectionLabel('Length'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final d in o.durations)
                        ChoiceChip(
                          label: SizedBox(
                            width: 36,
                            child: Text('${d}s', textAlign: TextAlign.center),
                          ),
                          selected: ws.duration == d,
                          onSelected: (_) => ws.setDuration(d),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (o.limit > 0) _UsageMeter(used: o.used, limit: o.limit),
                ],
                const SizedBox(height: 16),
                if (limitReached)
                  const Notice(
                    tone: Tone.warning,
                    title: 'Video limit reached',
                    message:
                        'You have used all the videos on your plan. Upgrade or top up on the Account tab to keep creating.',
                  )
                else if (ws.submitError != null)
                  Notice(
                    tone: ws.submitError!.status == 400
                        ? Tone.warning
                        : Tone.danger,
                    title: 'Video request not sent',
                    message: ws.submitError!.message,
                  ),
                const SizedBox(height: 8),
                Text(
                  'Videos are generated with audio and usually take a few minutes. You can leave this screen; '
                  'the video will be in History.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
        _BottomBar(
          child: LoadingButton(
            label: 'Generate video',
            icon: Icons.movie_creation_outlined,
            loading: ws.submitting,
            onPressed:
                o == null ||
                    limitReached ||
                    ws.saveState == SaveState.saving ||
                    ws.draft == null
                ? null
                : ws.submitVideo,
          ),
        ),
      ],
    );
  }
}

/// A large selectable card for one video shape, with a drawn frame.
class _ShapeCard extends StatelessWidget {
  const _ShapeCard({
    required this.ratio,
    required this.selected,
    required this.onTap,
  });
  final VideoShape ratio;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = ratio.value >= 1 ? 44.0 : 44.0 * ratio.value;
    final h = ratio.value >= 1 ? 44.0 / ratio.value : 44.0;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Center(
                    child: Container(
                      width: w,
                      height: h,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: selected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ratio.label,
                  style: TextStyle(
                    fontFamily: Brand.display,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: selected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                ),
                Text(
                  ratio.name_,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UsageMeter extends StatelessWidget {
  const _UsageMeter({required this.used, required this.limit});
  final int used;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Videos used',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$used',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      TextSpan(
                        text: ' of $limit',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SlimProgress(value: limit == 0 ? 0 : (used / limit).clamp(0, 1)),
          ],
        ),
      ),
    );
  }
}

class _JobView extends StatelessWidget {
  const _JobView({required this.job});
  final VideoJob job;

  @override
  Widget build(BuildContext context) {
    final ws = context.read<WorkspaceController>();
    final pollError = context.select<WorkspaceController, String?>(
      (w) => w.pollError,
    );
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                job.scriptTitle,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            VideoStatusPill(job: job),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${job.aspectRatio.label} · ${job.durationSec}s · started ${relativeTime(job.createdAt)}',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        if (job.inFlight) ...[
          AspectRatio(
            aspectRatio: job.aspectRatio.value.clamp(0.8, 2.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    scheme.primary.withValues(alpha: 0.35),
                    scheme.surfaceContainerHigh,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.movie_filter_outlined, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        job.status == VideoStatus.queued
                            ? 'Waiting in line…'
                            : 'Generating your video…',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (job.progressLabel != null) ...[
                        const SizedBox(height: 4),
                        Text(job.progressLabel!),
                      ],
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: job.progress,
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'This usually takes a few minutes. You can leave this screen; the video will be in History.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          if (pollError != null) ...[
            const SizedBox(height: 12),
            Notice(
              tone: Tone.warning,
              message:
                  'Checking progress failed: $pollError We will keep trying.',
            ),
          ],
        ] else if (job.status == VideoStatus.completed) ...[
          VideoPlayerCard(job: job),
          const SizedBox(height: 16),
          LoadingButton(
            onPressed: () => shareVideo(context, job),
            icon: Icons.ios_share,
            label: 'Save or share',
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: ws.newVideo,
            icon: const Icon(Icons.replay),
            label: const Text('Make another version'),
          ),
        ] else ...[
          Notice(
            tone: job.rejected ? Tone.warning : Tone.danger,
            title: job.rejected ? 'Video declined' : 'Video failed',
            message: job.failureReason ?? 'The video could not be generated.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => ws.goTo(WorkspaceStep.script),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit script'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: ws.newVideo,
            icon: const Icon(Icons.replay),
            label: const Text('Try again'),
          ),
        ],
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SafeArea(
        top: false,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
