import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

class _Page {
  const _Page(this.icon, this.title, this.body, this.tags);
  final IconData icon;
  final String title;
  final String body;
  final List<String> tags;
}

const _pages = [
  _Page(
    Icons.chat_bubble_outline,
    'Start with an idea',
    'Tell Televoris what your video is about. Chat it through until the idea feels right.',
    ['Chat', 'Brainstorm'],
  ),
  _Page(
    Icons.description_outlined,
    'Get a script',
    'Televoris writes a scene-by-scene script. Edit any scene and your changes save as you type.',
    ['Scenes', 'Autosave'],
  ),
  _Page(
    Icons.movie_creation_outlined,
    'Make the video',
    'Pick portrait or landscape and a length, then watch each scene render. Save or share it when it is done.',
    ['16:9', '9:16', 'Audio'],
  ),
  _Page(
    Icons.video_library_outlined,
    'Keep everything',
    'History holds every script and video. Account has your plan, payments, creative preferences and theme.',
    ['History', 'Preferences'],
  ),
];

/// A short swipeable tour of the app, shown on first launch and from Account.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _last => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_last) {
      widget.onDone();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      // Back steps to the previous page before leaving the tour.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _controller.previousPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      },
      child: Scaffold(
        body: GlowBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
                  child: Row(
                    children: [
                      const Wordmark(height: 24),
                      const Spacer(),
                      if (!_last)
                        TextButton(
                          onPressed: widget.onDone,
                          child: const Text('Skip'),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => _PageBody(
                      page: _pages[i],
                      index: i,
                      count: _pages.length,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Row(
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _page ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? scheme.primary
                                : scheme.outline.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      const Spacer(),
                      SizedBox(
                        width: 168,
                        child: LoadingButton(
                          label: _last ? 'Get started' : 'Next',
                          icon: _last ? null : Icons.arrow_forward_rounded,
                          onPressed: _next,
                        ),
                      ),
                    ],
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

class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.page,
    required this.index,
    required this.count,
  });
  final _Page page;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: _Hero(icon: page.icon, tags: page.tags),
              ),
              const SizedBox(height: 48),
              Text(
                '${(index + 1).toString().padLeft(2, '0')} / ${count.toString().padLeft(2, '0')}',
                style: TextStyle(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              Text(page.title, style: text.headlineMedium),
              const SizedBox(height: 12),
              Text(
                page.body,
                style: text.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 17,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gradient tile with the page icon, framed by soft rings and floating tags.
class _Hero extends StatelessWidget {
  const _Hero({required this.icon, required this.tags});
  final IconData icon;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget ring(double size, double alpha) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: scheme.primary.withValues(alpha: alpha)),
      ),
    );
    Widget tag(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        t,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );
    return SizedBox(
      width: 260,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ring(236, 0.10),
          ring(176, 0.18),
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              gradient: scheme.brandGradient,
              borderRadius: BorderRadius.circular(Radii.xl + 4),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.40),
                  blurRadius: 36,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Icon(icon, size: 52, color: Colors.white),
          ),
          if (tags.isNotEmpty)
            Positioned(top: 18, right: 4, child: tag(tags[0])),
          if (tags.length > 1)
            Positioned(bottom: 22, left: 0, child: tag(tags[1])),
          if (tags.length > 2)
            Positioned(bottom: 2, right: 26, child: tag(tags[2])),
        ],
      ),
    );
  }
}
