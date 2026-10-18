import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/models.dart';
import '../../state/workspace_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/video_view.dart';
import 'past_chats_screen.dart';

/// The create flow in three steps: Idea (chat), Script (edit) and Video (settings, progress, result).
class WorkspaceScreen extends StatelessWidget {
  const WorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ws = context.watch<WorkspaceController>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [LogoTile(size: 30), SizedBox(width: 10), Text('Create')],
        ),
        actions: [
          IconButton(
            tooltip: 'Past chats',
            icon: const Icon(Icons.forum_outlined),
            onPressed: () async {
              final session = await Navigator.of(context).push<ChatSession>(
                MaterialPageRoute(builder: (_) => const PastChatsScreen()),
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
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<WorkspaceStep>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: WorkspaceStep.idea,
                    label: Text('Idea'),
                    icon: Icon(Icons.chat_bubble_outline, size: 18),
                  ),
                  ButtonSegment(
                    value: WorkspaceStep.script,
                    label: Text('Script'),
                    icon: Icon(Icons.description_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: WorkspaceStep.video,
                    label: Text('Video'),
                    icon: Icon(Icons.movie_outlined, size: 18),
                  ),
                ],
                selected: {ws.step},
                onSelectionChanged: (s) => ws.goTo(s.first),
              ),
            ),
          ),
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
    'A lone astronaut finds a garden on Mars',
    'A 30-second ad for a neighbourhood coffee shop',
    'A street food vendor in Lagos at dawn',
  ];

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
      if (_input.text.isEmpty)
        _input.text = value; // give the text back so nothing is lost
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
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const SizedBox(height: 24),
                    Text(
                      'What do you want to make?',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Describe an idea and chat it through. When it feels right, generate a scene-by-scene script.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    for (final s in _starters)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.all(16),
                          ),
                          onPressed: () => _send(s),
                          child: Row(
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(s)),
                            ],
                          ),
                        ),
                      ),
                  ],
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
                          child: FilledButton.icon(
                            onPressed: () => ws.goTo(WorkspaceStep.script),
                            icon: const Icon(Icons.description_outlined),
                            label: const Text('Open script'),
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

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool enabled;
  final void Function([String?]) onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Describe your idea…',
                ),
                onSubmitted: enabled ? (_) => onSend() : null,
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: enabled ? () => onSend() : null,
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: mine ? scheme.primary : scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
              ),
              child: SelectableText(
                message.content,
                style: TextStyle(
                  color: mine ? scheme.onPrimary : scheme.onSurface,
                  height: 1.4,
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(18),
            ),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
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
    final scheme = Theme.of(context).colorScheme;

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
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: (v) => ws.edit((s) => s.title = v),
              ),
              const SizedBox(height: 8),
              Text(
                '${draft.scenes.length} scenes · about ${draft.totalSeconds}s',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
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
          child: FilledButton.icon(
            onPressed: draft.scenes.isEmpty
                ? null
                : () => ws.goTo(WorkspaceStep.video),
            icon: const Icon(Icons.movie_creation_outlined),
            label: const Text('Continue to video'),
          ),
        ),
      ],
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
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Scene ${index + 1}',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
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
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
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
                    child: ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(
                        ws.draft!.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${ws.draft!.scenes.length} scenes'),
                      trailing: TextButton(
                        onPressed: () => ws.goTo(WorkspaceStep.script),
                        child: const Text('Edit'),
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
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
                  Text(
                    'Shape',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final r in o.aspectRatios)
                        ChoiceChip(
                          avatar: _RatioGlyph(
                            ratio: r,
                            selected: ws.aspectRatio == r,
                          ),
                          label: Text('${r.name_} ${r.label}'),
                          selected: ws.aspectRatio == r,
                          onSelected: (_) => ws.setAspectRatio(r),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Length',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final d in o.durations)
                        ChoiceChip(
                          label: Text('${d}s'),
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

class _RatioGlyph extends StatelessWidget {
  const _RatioGlyph({required this.ratio, required this.selected});
  final VideoShape ratio;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final w = ratio.value >= 1 ? 18.0 : 18.0 * ratio.value;
    final h = ratio.value >= 1 ? 18.0 / ratio.value : 18.0;
    return SizedBox(
      width: 18,
      height: 18,
      child: Center(
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1.6),
            borderRadius: BorderRadius.circular(3),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Videos used'),
            const Spacer(),
            Text(
              '$used of $limit',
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
          FilledButton.icon(
            onPressed: () => shareVideo(context, job),
            icon: const Icon(Icons.ios_share),
            label: const Text('Save or share'),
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
