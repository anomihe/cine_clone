import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/report_sheet.dart';
import '../widgets/video_view.dart';

enum _Filter { all, withVideo, scriptsOnly }

/// Every script the person has written, with its videos.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.onOpenScript});

  /// Opens a script in the Create tab.
  final void Function(HistoryEntry entry) onOpenScript;

  @override
  State<HistoryScreen> createState() => HistoryScreenState();
}

class HistoryScreenState extends State<HistoryScreen> {
  List<HistoryEntry>? _entries;
  String? _error;
  bool _loading = false;
  String _search = '';
  _Filter _filter = _Filter.all;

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
    try {
      final entries = await context.read<AppApi>().history();
      if (mounted) setState(() => _entries = entries);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<HistoryEntry> get _visible {
    final term = _search.trim().toLowerCase();
    return (_entries ?? []).where((e) {
      if (_filter == _Filter.withVideo && e.videos.isEmpty) return false;
      if (_filter == _Filter.scriptsOnly && e.videos.isNotEmpty) return false;
      if (term.isEmpty) return true;
      return e.script.title.toLowerCase().contains(term) ||
          e.script.idea.toLowerCase().contains(term);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search scripts and ideas',
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final (f, label) in const [
                  (_Filter.all, 'All'),
                  (_Filter.withVideo, 'With video'),
                  (_Filter.scriptsOnly, 'Scripts only'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _filter == f,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      side: BorderSide(
                        color: _filter == f
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                      ),
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: entries == null
                ? (_error != null
                      ? EmptyState(
                          icon: Icons.wifi_off,
                          title: 'Could not load History',
                          message: _error!,
                          action: FilledButton(
                            onPressed: refresh,
                            child: const Text('Try again'),
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()))
                : RefreshIndicator(
                    onRefresh: refresh,
                    child: _visible.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 60),
                              EmptyState(
                                icon: Icons.video_library_outlined,
                                title: entries.isEmpty
                                    ? 'Nothing here yet'
                                    : 'No matches',
                                message: entries.isEmpty
                                    ? 'Scripts and videos you create will appear here.'
                                    : 'Try a different search or filter.',
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                            itemCount: _visible.length,
                            itemBuilder: (context, i) => _HistoryCard(
                              entry: _visible[i],
                              onOpen: () => widget.onOpenScript(_visible[i]),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry, required this.onOpen});
  final HistoryEntry entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = entry.script;
    final latest = entry.latestVideo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Thumb(job: latest),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                          ),
                          if (s.idea.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              s.idea,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (latest != null) ...[
                                VideoStatusPill(job: latest),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  '${s.scenes.length} scenes · ${relativeTime(s.updatedAt)}',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (entry.videos.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 4),
                  for (final v in entry.videos.take(3)) _VideoRow(job: v),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small gradient frame standing in for a thumbnail, shaped like the video.
class _Thumb extends StatelessWidget {
  const _Thumb({this.job});
  final VideoJob? job;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final has = job != null;
    final done = job?.status == VideoStatus.completed;
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        gradient: has ? scheme.heroGradient : null,
        color: has ? null : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.md),
        border: has ? null : Border.all(color: scheme.outlineVariant),
        boxShadow: has
            ? [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Icon(
        done
            ? Icons.play_arrow_rounded
            : has
            ? Icons.movie_filter_outlined
            : Icons.description_outlined,
        color: has ? Colors.white : scheme.onSurfaceVariant,
        size: done ? 32 : 26,
      ),
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({required this.job});
  final VideoJob job;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: job.status == VideoStatus.completed
          ? () => Navigator.of(context).push(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'VideoDetailScreen'),
                builder: (_) => VideoDetailScreen(job: job),
              ),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              job.status == VideoStatus.completed
                  ? Icons.play_circle_outline
                  : Icons.movie_outlined,
              size: 20,
              color: job.status == VideoStatus.completed
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${job.aspectRatio.label} · ${job.durationSec}s · ${formatDate(job.createdAt)}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            VideoStatusPill(job: job),
          ],
        ),
      ),
    );
  }
}

/// Full-screen view of one finished video.
class VideoDetailScreen extends StatelessWidget {
  const VideoDetailScreen({super.key, required this.job});
  final VideoJob job;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = formatBytes(job.fileSize);
    return Scaffold(
      appBar: AppBar(
        title: Text(job.scriptTitle, overflow: TextOverflow.ellipsis),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VideoPlayerCard(job: job),
          const SizedBox(height: 12),
          Text(
            [
              job.aspectRatio.label,
              '${job.durationSec}s',
              formatDate(job.createdAt, time: true),
              if (size.isNotEmpty) size,
            ].join(' · '),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          LoadingButton(
            onPressed: () => shareVideo(context, job),
            icon: Icons.ios_share,
            label: 'Save or share',
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () =>
                showReportSheet(context, targetType: 'VIDEO', targetId: job.id),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: const Text('Report this video'),
          ),
        ],
      ),
    );
  }
}
