import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/palette.dart';

class AiOrb extends StatefulWidget {
  const AiOrb({
    super.key,
    required this.onTap,
    this.size = 56,
    this.busy = false,
  });
  final VoidCallback onTap;
  final double size;
  final bool busy;

  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))
        ..repeat();
  bool _down = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: 120.ms,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final pulse = (sin(_c.value * 2 * pi) + 1) / 2;
            final angle = _c.value * 2 * pi * (widget.busy ? 3 : 1);
            return SizedBox(
              width: s,
              height: s,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Palette.violet
                              .withAlpha((70 + pulse * 90).toInt()),
                          blurRadius: s * (.3 + pulse * .25),
                        ),
                      ],
                    ),
                  ),
                  Transform.rotate(
                    angle: angle,
                    child: Container(
                      width: s,
                      height: s,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(colors: [
                          Palette.teal,
                          Palette.violet,
                          Palette.pink,
                          Palette.teal,
                        ]),
                      ),
                    ),
                  ),
                  Container(
                    width: s - 6,
                    height: s - 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF0E1322),
                    ),
                  ),
                  Icon(Icons.auto_awesome_rounded,
                      size: s * .4, color: Palette.text),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}