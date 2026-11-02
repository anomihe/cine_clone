import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// The animated launch screen. Plays one cinematic intro (letterbox opens,
/// aurora blooms, the mark lands, the name writes itself in), then calls
/// [onFinished] as soon as the intro is over *and* the app is [ready].
///
/// Always dark, whatever the theme, so it continues the native launch screen
/// without a flash.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.ready,
    required this.onFinished,
  });

  /// Whether session restore and first-run checks are done.
  final bool ready;
  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _intro = Duration(milliseconds: 2400);
  static const _name = 'Televoris';

  late final AnimationController _c =
      AnimationController(vsync: this, duration: _intro)..addStatusListener((
        s,
      ) {
        if (s.isCompleted && mounted) setState(() {}); // show the waiting state
        _maybeFinish();
      });

  bool _finished = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    // With "reduce motion" on, skip straight to the settled frame.
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
      _maybeFinish();
    } else {
      _c.forward();
    }
  }

  @override
  void didUpdateWidget(SplashScreen old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _maybeFinish();
  }

  void _maybeFinish() {
    if (_finished || !_c.isCompleted || !widget.ready) return;
    _finished = true;
    // Let the frame that completed the intro paint before switching away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// [_c] remapped to the window [a]–[b], eased.
  double _seg(double a, double b, [Curve curve = Motion.enter]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Brand.launch,
      ),
      child: Semantics(
        label: 'Televoris is loading',
        child: Material(
          color: Brand.launch,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) =>
                LayoutBuilder(builder: (context, box) => _frame(box.biggest)),
          ),
        ),
      ),
    );
  }

  Widget _frame(Size size) {
    final bloom = _seg(0.0, 0.55, Curves.easeOutCubic);
    final tileIn = _seg(0.10, 0.46, Curves.easeOutBack);
    final tileFade = _seg(0.10, 0.28);
    final sweep = _seg(0.42, 0.74, Curves.easeInOutCubic);
    final tagline = _seg(0.66, 0.90);
    final progress = _seg(0.18, 0.96, Curves.easeInOutCubic);
    final bars = _seg(0.0, 0.40, Curves.easeInOutCubic);
    final barHeight = size.height * 0.11 * (1 - bars);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Aurora: three glows that bloom and settle.
        Opacity(
          opacity: bloom,
          child: Transform.scale(
            scale: 1.18 - 0.18 * bloom,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _glow(
                  const Alignment(0.85, -0.95),
                  1.15,
                  const Color(0xFF7C3AED),
                  0.55,
                ),
                _glow(const Alignment(-1.0, 0.95), 1.0, Brand.magenta, 0.22),
                _glow(Alignment.center, 0.55, const Color(0xFF8B5CF6), 0.30),
              ],
            ),
          ),
        ),
        // Light rings pulsing out from the mark, like a projector warming up.
        for (var i = 0; i < 3; i++) _ring(i),
        // Content.
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: tileFade,
                child: Transform.scale(
                  scale: 0.55 + 0.45 * tileIn,
                  child: _MarkWithSweep(size: 92, sweep: sweep),
                ),
              ),
              const SizedBox(height: 30),
              _wordmark(),
              const SizedBox(height: 14),
              Opacity(
                opacity: tagline,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - tagline)),
                  child: Text(
                    'IDEAS  ·  SCRIPTS  ·  CINEMA',
                    style: TextStyle(
                      fontFamily: Brand.body,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                      letterSpacing: 3.2,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Progress line near the bottom; turns indeterminate if we're still
        // waiting on the network once the intro is done.
        Positioned(
          left: 0,
          right: 0,
          bottom: math.max(56, MediaQuery.of(context).padding.bottom + 40),
          child: Center(
            child: SizedBox(
              width: 120,
              height: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: _c.isCompleted && !widget.ready
                    ? LinearProgressIndicator(
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        color: Brand.violet,
                      )
                    : Stack(
                        children: [
                          Container(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          FractionallySizedBox(
                            widthFactor: progress,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFF7C3AED), Brand.magenta],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        // Letterbox bars that open like a film starting.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: barHeight,
          child: const ColoredBox(color: Colors.black),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: barHeight,
          child: const ColoredBox(color: Colors.black),
        ),
      ],
    );
  }

  Widget _glow(Alignment at, double radius, Color c, double a) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: at,
        radius: radius,
        colors: [
          c.withValues(alpha: a),
          c.withValues(alpha: 0),
        ],
      ),
    ),
  );

  Widget _ring(int i) {
    final start = 0.14 + i * 0.12;
    final t = _seg(start, start + 0.55, Curves.easeOutCubic);
    if (t <= 0 || t >= 1) return const SizedBox.shrink();
    final d = 96 + 260 * t;
    return Center(
      child: Transform.translate(
        // Rings centre on the mark, which sits above the vertical centre.
        offset: const Offset(0, -58),
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Brand.violet.withValues(alpha: 0.45 * (1 - t)),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  /// "Televoris", each letter rising into place a beat after the last.
  Widget _wordmark() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _name.length; i++)
          Builder(
            builder: (context) {
              final start = 0.36 + i * 0.035;
              final t = _seg(start, start + 0.26);
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - t)),
                  child: Text(
                    _name[i],
                    style: const TextStyle(
                      fontFamily: Brand.display,
                      fontWeight: FontWeight.w800,
                      fontSize: 38,
                      letterSpacing: -0.8,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// The logo tile with a halo and a diagonal light sweep passing across it.
class _MarkWithSweep extends StatelessWidget {
  const _MarkWithSweep({required this.size, required this.sweep});
  final double size;
  final double sweep;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.55),
            blurRadius: 48,
            spreadRadius: 2,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Brand.magenta.withValues(alpha: 0.18),
            blurRadius: 80,
            spreadRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            LogoTile(size: size),
            if (sweep > 0 && sweep < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1 + 3 * sweep - 1, -1),
                        end: Alignment(1 + 3 * sweep - 1, 1),
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          const Color(0xFFE9D5FF).withValues(alpha: 0.75),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0.35, 0.5, 0.65],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
