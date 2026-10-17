import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../widgets/common.dart';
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
      final entries = await context.read<TelevorisApi>().history();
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
      appBar: AppBar(title: const Text('History')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search scripts',
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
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
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
                  children: [
                    Expanded(
                      child: Text(
                        s.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (entry.latestVideo != null)
                      VideoStatusPill(job: entry.latestVideo!),
                  ],
                ),
                if (s.idea.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    s.idea,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  '${s.scenes.length} scenes · ${entry.videos.length} ${entry.videos.length == 1 ? 'video' : 'videos'} · ${relativeTime(s.updatedAt)}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                if (entry.videos.isNotEmpty) ...[
                  const SizedBox(height: 10),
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
              MaterialPageRoute(builder: (_) => VideoDetailScreen(job: job)),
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
          FilledButton.icon(
            onPressed: () => shareVideo(context, job),
            icon: const Icon(Icons.ios_share),
            label: const Text('Save or share'),
          ),
        ],
      ),
    );
  }
}
