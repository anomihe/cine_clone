import 'package:flutter/material.dart';

import '../brand.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _Slide {
  const _Slide({
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.art,
  });

  final String title;
  final String subtitle;
  final List<Color> colors;
  final Widget art;
}

const _slides = [
  _Slide(
    title: 'Drop in any idea',
    subtitle:
        'A line, a mood, a half-formed thought. Chat it through with ${AppBrand.name} until the story clicks.',
    colors: [Color(0xFFFF2E7E), Color(0xFFFF6A3D)],
    art: _ChatArt(),
  ),
  _Slide(
    title: 'Get a script in seconds',
    subtitle:
        'Scenes, shots and dialogue, laid out and ready. Tweak any line and it saves as you type.',
    colors: [Color(0xFFFF6A1F), Color(0xFFFFB020)],
    art: _ScriptArt(),
  ),
  _Slide(
    title: 'Hit play on your video',
    subtitle:
        'Pick widescreen or vertical, then watch it render. Download or share it in one tap.',
    colors: [Color(0xFF3D7BFF), Color(0xFFB04BFF)],
    art: _VideoArt(),
  ),
];

/// Three bright, illustrated cards that explain the app before sign-in.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _slides.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      widget.onDone();
    } else {
      _controller.nextPage(duration: Motion.slow, curve: Motion.standard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final slide = _slides[_page];

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _controller.previousPage(
            duration: Motion.medium,
            curve: Motion.standard,
          );
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 14, 4),
                child: Row(
                  children: [
                    const Wordmark(height: 28),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _isLast ? 0 : 1,
                      duration: Motion.fast,
                      child: TextButton(
                        onPressed: _isLast ? null : widget.onDone,
                        child: const Text('Skip'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (i) {
                        final on = i == _page;
                        return AnimatedContainer(
                          duration: Motion.medium,
                          curve: Motion.standard,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: on ? 26 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            gradient: on
                                ? LinearGradient(colors: slide.colors)
                                : null,
                            color: on ? null : scheme.outline,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          gradient: scheme.brandGradient,
                          shadows: scheme.glow(0.7),
                        ),
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                          ),
                          child: Text(
                            _isLast ? 'Get Started' : 'Next',
                            style: text.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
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

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: (box.maxHeight * 0.56).clamp(220.0, 380.0),
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.xl),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: slide.colors,
                ),
                boxShadow: [
                  BoxShadow(
                    color: slide.colors.first.withValues(alpha: 0.35),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.xl),
                child: Stack(
                  children: [
                    Positioned(
                      right: -40,
                      top: -40,
                      child: _Circle(160, Colors.white.withValues(alpha: 0.14)),
                    ),
                    Positioned(
                      left: -30,
                      bottom: -50,
                      child: _Circle(140, Colors.white.withValues(alpha: 0.10)),
                    ),
                    Center(child: slide.art),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(slide.title, style: text.headlineMedium),
            const SizedBox(height: 10),
            Text(
              slide.subtitle,
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle(this.size, this.color);
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

/// White card used inside every illustration.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 230,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.16),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: child,
  );
}

class _Line extends StatelessWidget {
  const _Line(this.width, {this.color = const Color(0xFFEDE6F0)});
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 9,
    margin: const EdgeInsets.symmetric(vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(9),
    ),
  );
}

class _ChatArt extends StatelessWidget {
  const _ChatArt();

  @override
  Widget build(BuildContext context) {
    Widget bubble(String s, {required bool mine}) => Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 190),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF1A1426) : Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          s,
          style: TextStyle(
            fontFamily: Brand.body,
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: mine ? Colors.white : const Color(0xFF1A1426),
          ),
        ),
      ),
    );
    return SizedBox(
      width: 250,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bubble('A fox who opens a tiny café in the woods', mine: true),
          bubble('Love it! Cosy, or a little bit spooky?', mine: false),
          bubble('Cosy, at golden hour', mine: true),
        ],
      ),
    );
  }
}

class _ScriptArt extends StatelessWidget {
  const _ScriptArt();

  @override
  Widget build(BuildContext context) {
    Widget scene(String n, Color c) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              n,
              style: const TextStyle(
                fontFamily: Brand.display,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Line(110, color: Color(0xFF1A1426)),
                _Line(150),
              ],
            ),
          ),
        ],
      ),
    );
    return _Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          scene('1', Brand.pink),
          scene('2', Brand.orange),
          scene('3', Brand.cool),
        ],
      ),
    );
  }
}

class _VideoArt extends StatelessWidget {
  const _VideoArt();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _frame(170, 100, '16:9'),
        const SizedBox(width: 14),
        _frame(84, 150, '9:16'),
      ],
    );
  }

  Widget _frame(double w, double h, String label) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1426),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Brand.accentStrong,
              size: 28,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        label,
        style: const TextStyle(
          fontFamily: Brand.display,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    ],
  );
}
