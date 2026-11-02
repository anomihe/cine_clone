import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

class _Page {
  const _Page(this.icon, this.title, this.body, this.tags, this.photo);
  final IconData icon;

  /// A photo of someone at this stage of making a video (see assets/onboarding/CREDITS.txt).
  final String photo;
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
    'assets/onboarding/step1.jpg',
  ),
  _Page(
    Icons.description_outlined,
    'Get a script',
    'Televoris writes a scene-by-scene script. Edit any scene and your changes save as you type.',
    ['Scenes', 'Autosave'],
    'assets/onboarding/step2.jpg',
  ),
  _Page(
    Icons.movie_creation_outlined,
    'Make the video',
    'Pick portrait or landscape and a length, then watch each scene render. Save or share it when it is done.',
    ['16:9', '9:16', 'Audio'],
    'assets/onboarding/step3.jpg',
  ),
  _Page(
    Icons.video_library_outlined,
    'Keep everything',
    'History holds every script and video. Account has your plan, payments, creative preferences and theme.',
    ['History', 'Preferences'],
    'assets/onboarding/step4.jpg',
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
                          duration: Motion.medium,
                          curve: Motion.standard,
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _page ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            gradient: i == _page ? scheme.brandGradient : null,
                            color: i == _page
                                ? null
                                : i < _page
                                ? scheme.primary.withValues(alpha: 0.45)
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
              FadeSlideIn(
                offset: 28,
                child: Center(
                  child: _PhotoHero(
                    page: page,
                    // Leave room for the text below on short phones.
                    height: (box.maxHeight * 0.5).clamp(220.0, 420.0),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        'STEP ${(index + 1).toString().padLeft(2, '0')} OF ${count.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          color: scheme.brightness == Brightness.dark
                              ? const Color(0xFFCBB8FF)
                              : scheme.primary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      page.title,
                      style: text.headlineLarge?.copyWith(fontSize: 34),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      page.body,
                      style: text.bodyLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 17,
                        height: 1.55,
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

/// A floating frosted pill naming a feature of the step.
class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
      decoration: BoxDecoration(
        color: scheme.glass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: scheme.lift,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              gradient: scheme.brandGradient,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// The step's photo in a viewfinder-style frame, over a tilted brand card,
/// with the step icon as a badge and its tags floating around the edges.
/// Falls back to the icon hero if the photo can't be loaded.
class _PhotoHero extends StatelessWidget {
  const _PhotoHero({required this.page, required this.height});
  final _Page page;
  final double height;

  static const _radius = 30.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = height * 0.8;
    final tags = page.tags;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final photo = Image.asset(
      page.photo,
      fit: BoxFit.cover,
      semanticLabel: page.title,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
        opacity: sync || frame != null ? 1 : 0,
        duration: Motion.medium,
        child: child,
      ),
    );

    return SizedBox(
      width: width + 64,
      height: height + 28,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Halo.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.75,
                  colors: [
                    scheme.primary.withValues(alpha: 0.28),
                    scheme.primary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Tilted card behind the photo, for depth.
          Transform.rotate(
            angle: 0.07,
            child: Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                gradient: scheme.heroGradient,
                borderRadius: BorderRadius.circular(_radius),
              ),
            ),
          ),
          // The photo.
          Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.7),
                width: 3,
              ),
              boxShadow: scheme.glow(1.1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_radius - 3),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fallback shown behind (and instead of) a missing photo.
                  DecoratedBox(
                    decoration: BoxDecoration(gradient: scheme.heroGradient),
                    child: Icon(
                      page.icon,
                      size: 56,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  // A slow push-in, like a camera move.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 1.0, end: 1.08),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(seconds: 6),
                    curve: Curves.easeOutCubic,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: photo,
                  ),
                  // Soft fade at the bottom so the badge sits cleanly.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x99000000)],
                        stops: [0.6, 1],
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: CustomPaint(painter: _ViewfinderPainter()),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Step icon badge on the bottom-left corner.
          Positioned(
            left: 10,
            bottom: 0,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: scheme.heroGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.surface, width: 3),
                boxShadow: scheme.glow(0.7),
              ),
              child: Icon(page.icon, color: Colors.white, size: 26),
            ),
          ),
          if (tags.isNotEmpty)
            Positioned(top: 22, right: 0, child: _Tag(tags[0])),
          if (tags.length > 1)
            Positioned(bottom: 30, right: 6, child: _Tag(tags[1])),
          if (tags.length > 2)
            Positioned(top: height * 0.42, left: 0, child: _Tag(tags[2])),
        ],
      ),
    );
  }
}

/// Camera-viewfinder corner marks over the photo.
class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const l = 18.0;
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (w, 0.0, -1.0, 1.0),
      (0.0, h, 1.0, -1.0),
      (w, h, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * l)
          ..lineTo(x, y)
          ..lineTo(x + dx * l, y),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) => false;
}
