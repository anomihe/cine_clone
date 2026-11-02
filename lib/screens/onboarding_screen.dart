import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

class _OnboardingItem {
  const _OnboardingItem({
    required this.imageAsset,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.tags,
    required this.accentColor,
  });

  final String imageAsset;
  final String step;
  final String title;
  final String subtitle;
  final List<String> tags;
  final Color accentColor;
}

const _items = [
  _OnboardingItem(
    imageAsset: 'assets/onboarding/onboarding_1_idea.jpg',
    step: '01 / 03',
    title: 'Spark Your Cinematic Vision',
    subtitle:
        'Tell Televoris what you envision. Brainstorm and refine concepts with conversational AI until the story feels unforgettable.',
    tags: ['AI Brainstorm', 'Storyboards', 'Concept Art'],
    accentColor: Brand.violet,
  ),
  _OnboardingItem(
    imageAsset: 'assets/onboarding/onboarding_2_script.jpg',
    step: '02 / 03',
    title: 'Scene-by-Scene Screenplays',
    subtitle:
        'Turn concepts into structured production scripts. Edit scenes, camera angles, pacing, and dialogue live with instant auto-save.',
    tags: ['Smart Script', 'Camera Cuts', 'Live Editing'],
    accentColor: Color(0xFFB388FF),
  ),
  _OnboardingItem(
    imageAsset: 'assets/onboarding/onboarding_3_render.jpg',
    step: '03 / 03',
    title: 'Direct & Render Cinema Quality',
    subtitle:
        'Choose cinematic 16:9 or vertical 9:16 reels. Watch your scenes render into photorealistic video ready to export and share.',
    tags: ['4K Cinema', '16:9 & 9:16', 'One-Click Export'],
    accentColor: Brand.violetHover,
  ),
];

/// A premium, immersive onboarding experience showcasing realistic AI cinema imagery.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _items.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      widget.onDone();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? Brand.ink : const Color(0xFF0F0B18);

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _controller.previousPage(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: [
            // Ambient background glow tailored to the current slide accent
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.35),
                    radius: 1.1,
                    colors: [
                      _items[_page].accentColor.withValues(alpha: 0.22),
                      Brand.purple.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // Top Navigation Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 10, 18, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Wordmark(height: 24),
                        if (!_isLast)
                          TextButton(
                            onPressed: widget.onDone,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white.withValues(alpha: 0.65),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              backgroundColor: Colors.white.withValues(alpha: 0.06),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                            ),
                            child: const Text(
                              'Skip',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 36),
                      ],
                    ),
                  ),

                  // Carousel
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _items.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, i) => _OnboardingCard(
                        item: _items[i],
                        isActive: i == _page,
                      ),
                    ),
                  ),

                  // Bottom Controls (Indicators & Next/Get Started Button)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                    child: Row(
                      children: [
                        // Smooth glowing page indicators
                        Row(
                          children: List.generate(_items.length, (i) {
                            final selected = i == _page;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.only(right: 8),
                              width: selected ? 28 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: selected
                                    ? _items[_page].accentColor
                                    : Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: _items[_page].accentColor.withValues(alpha: 0.6),
                                          blurRadius: 8,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                            );
                          }),
                        ),

                        const Spacer(),

                        // Primary Action Button
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          child: ElevatedButton(
                            onPressed: _next,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Brand.violetHover,
                              foregroundColor: Colors.white,
                              elevation: 8,
                              shadowColor: Brand.violet.withValues(alpha: 0.6),
                              padding: EdgeInsets.symmetric(
                                horizontal: _isLast ? 28 : 22,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _isLast ? 'Get Started' : 'Next',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.item,
    required this.isActive,
  });

  final _OnboardingItem item;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenHeight = constraints.maxHeight;
        final imageHeight = (screenHeight * 0.44).clamp(180.0, 320.0);

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Image Card with Cinematic Aspect & Glow
              Center(
                child: Container(
                  height: imageHeight,
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: item.accentColor.withValues(alpha: 0.28),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.65),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // The realistic AI generated image
                        Image.asset(
                          item.imageAsset,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Brand.surface2,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.movie_creation_outlined,
                                color: Brand.violet,
                                size: 48,
                              ),
                            );
                          },
                        ),

                        // Soft cinematic vignette overlays
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.20),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.60),
                              ],
                              stops: const [0.0, 0.4, 1.0],
                            ),
                          ),
                        ),

                        // Step badge over image (top-left)
                        Positioned(
                          top: 14,
                          left: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: item.accentColor,
                                    boxShadow: [
                                      BoxShadow(
                                        color: item.accentColor,
                                        blurRadius: 6,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  item.step,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Tags
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: item.tags.map((tag) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        letterSpacing: 0.2,
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),

              // Title
              Text(
                item.title,
                style: const TextStyle(
                  fontFamily: Brand.display,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.22,
                  color: Colors.white,
                  letterSpacing: -0.4,
                ),
              ),

              const SizedBox(height: 12),

              // Subtitle
              Text(
                item.subtitle,
                style: TextStyle(
                  fontFamily: Brand.body,
                  fontSize: 15,
                  height: 1.55,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
