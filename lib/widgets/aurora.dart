import 'dart:math';

import 'package:flutter/material.dart';

import '../app/palette.dart';

/// Slow-drifting colour glows behind everything.
/// Plain radial gradients (no blur filter), so it stays cheap on mid-range phones.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key});
  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _blob(BoxConstraints box, Alignment a, Color c, double size) {
    return Positioned(
      left: box.maxWidth / 2 * (1 + a.x) - size / 2,
      top: box.maxHeight / 2 * (1 + a.y) - size / 2,
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [c.withAlpha(75), c.withAlpha(0)]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Palette.bg),
          LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: _c,
              builder: (_, __) {
                final t = _c.value * 2 * pi;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    _blob(
                      box,
                      Alignment(sin(t) * .9, -.8 + cos(t) * .2),
                      Palette.violet,
                      560,
                    ),
                    _blob(
                      box,
                      Alignment(cos(t + 2) * .9, .2 + sin(t + 1) * .3),
                      Palette.teal,
                      500,
                    ),
                    _blob(
                      box,
                      Alignment(sin(t + 4) * .8, .95 + cos(t + 3) * .1),
                      Palette.pink,
                      460,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
