import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../brand.dart';
import '../theme.dart';

/// Full-bleed brand gradient; the mark pops in, the name slides up after it.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onComplete});
  final VoidCallback? onComplete;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  late final Animation<double> _pop = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.5, curve: Curves.elasticOut),
  );
  late final Animation<double> _spin = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _text = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.35, 0.8, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _blobs = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutSine,
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().then((_) {
      if (mounted) widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Brand.accentStrong,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: scheme.heroGradient),
        child: Stack(
          children: [
            // Soft floating blobs for depth.
            AnimatedBuilder(
              animation: _blobs,
              builder: (context, _) {
                final t = _blobs.value;
                return Stack(
                  children: [
                    _Blob(
                      alignment: Alignment(-1.2 + 0.2 * t, -0.9),
                      size: 320,
                      color: Brand.pink.withValues(alpha: 0.55),
                    ),
                    _Blob(
                      alignment: Alignment(1.3 - 0.2 * t, 0.95),
                      size: 380,
                      color: Brand.sun.withValues(alpha: 0.35),
                    ),
                  ],
                );
              },
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => Transform.rotate(
                      angle: (1 - _spin.value) * -math.pi / 6,
                      child: Transform.scale(scale: _pop.value, child: child),
                    ),
                    child: Container(
                      width: 108,
                      height: 108,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1426),
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF6B0A2C,
                            ).withValues(alpha: 0.45),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/brand/mark.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  AnimatedBuilder(
                    animation: _text,
                    builder: (context, child) => Opacity(
                      opacity: _text.value,
                      child: Transform.translate(
                        offset: Offset(0, 24 * (1 - _text.value)),
                        child: child,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          AppBrand.name,
                          style: TextStyle(
                            fontFamily: Brand.display,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.4,
                            height: 1,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(40),
                          ),
                          child: const Text(
                            AppBrand.tagline,
                            style: TextStyle(
                              fontFamily: Brand.body,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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

class _Blob extends StatelessWidget {
  const _Blob({
    required this.alignment,
    required this.size,
    required this.color,
  });
  final Alignment alignment;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
