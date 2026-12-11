import 'package:flutter/material.dart';

import '../brand.dart';
import '../theme.dart';

/// Brand-pink launch: the mark settles in, the name fades up beneath it.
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
    duration: const Duration(milliseconds: 1400),
  );

  late final Animation<double> _mark = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.45, curve: Motion.enter),
  );
  late final Animation<double> _text = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.25, 0.7, curve: Motion.enter),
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
    return Scaffold(
      backgroundColor: Brand.launch,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _mark,
              builder: (context, child) => Opacity(
                opacity: _mark.value,
                child: Transform.scale(
                  scale: 0.92 + 0.08 * _mark.value,
                  child: child,
                ),
              ),
              child: Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1426),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Image.asset(
                  'assets/brand/mark.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedBuilder(
              animation: _text,
              builder: (context, child) => Opacity(
                opacity: _text.value,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - _text.value)),
                  child: child,
                ),
              ),
              child: const Column(
                children: [
                  Text(
                    AppBrand.name,
                    style: TextStyle(
                      fontFamily: Brand.display,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.6,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    AppBrand.tagline,
                    style: TextStyle(
                      fontFamily: Brand.body,
                      fontSize: 14,
                      color: Color(0xE6FFFFFF),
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
