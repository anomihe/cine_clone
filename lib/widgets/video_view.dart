import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../theme.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import 'common.dart';
import '../brand.dart';

/// Streams a finished video from the API, with play/pause and a scrubber.
class VideoPlayerCard extends StatefulWidget {
  const VideoPlayerCard({super.key, required this.job});
  final VideoJob job;

  @override
  State<VideoPlayerCard> createState() => _VideoPlayerCardState();
}

class _VideoPlayerCardState extends State<VideoPlayerCard> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(VideoPlayerCard old) {
    super.didUpdateWidget(old);
    if (old.job.id != widget.job.id) {
      _controller?.dispose();
      _controller = null;
      _init();
    }
  }

  Future<void> _init() async {
    final api = context.read<AppApi>();
    final controller = VideoPlayerController.networkUrl(
      api.videoFileUrl(widget.job.id),
      httpHeaders: api.client.authHeaders(),
    );
    setState(() {
      _controller = controller;
      _error = null;
    });
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The video could not be loaded. Check your connection and try again.',
        );
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    final ratio = ready ? c.value.aspectRatio : widget.job.aspectRatio.value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: Colors.black,
        child: AspectRatio(
          aspectRatio: ratio,
          child: _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        TextButton(
                          onPressed: _init,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : !ready
              ? const Center(child: CircularProgressIndicator())
              : Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    GestureDetector(
                      onTap: () => setState(
                        () => c.value.isPlaying ? c.pause() : c.play(),
                      ),
                      child: VideoPlayer(c),
                    ),
                    ValueListenableBuilder(
                      valueListenable: c,
                      builder: (context, value, _) => Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          if (!value.isPlaying)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 40,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          VideoProgressIndicator(
                            c,
                            allowScrubbing: true,
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                            colors: VideoProgressColors(
                              playedColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              bufferedColor: Colors.white30,
                              backgroundColor: Colors.white12,
                            ),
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

/// Downloads the video and opens the share sheet, from which people can save it or send it.
Future<void> shareVideo(BuildContext context, VideoJob job) async {
  final api = context.read<AppApi>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Preparing your video…'),
      duration: Duration(seconds: 30),
    ),
  );
  try {
    final bytes = await api.videoFile(job.id);
    final name =
        '${_slug(job.scriptTitle)}-${job.id.substring(0, job.id.length.clamp(0, 8))}.mp4';
    messenger.hideCurrentSnackBar();
    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'video/mp4', name: name)],
        ),
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'video/mp4')],
        subject: job.scriptTitle,
      ),
    );
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorMessage(e))));
  }
}

String _slug(String s) {
  final slug = s
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? AppBrand.videoFallbackName : slug;
}

/// Label and colour for a video's status.
(String, Color) videoStatusStyle(BuildContext context, VideoJob job) {
  final scheme = Theme.of(context).colorScheme;
  return switch (job.status) {
    VideoStatus.queued => ('Queued', scheme.onSurfaceVariant),
    VideoStatus.processing => ('Generating', scheme.primary),
    VideoStatus.completed => ('Ready', scheme.success),
    VideoStatus.failed => (job.rejected ? 'Declined' : 'Failed', scheme.error),
  };
}

class VideoStatusPill extends StatelessWidget {
  const VideoStatusPill({super.key, required this.job});
  final VideoJob job;

  @override
  Widget build(BuildContext context) {
    final (label, color) = videoStatusStyle(context, job);
    return StatusPill(label: label, color: color);
  }
}
