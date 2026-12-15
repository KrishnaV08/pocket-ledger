import 'package:flutter/material.dart';

import '../app/palette.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 24,
    this.glow,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromARGB(63, 79, 24, 217),
            Color.fromARGB(9, 255, 255, 255),
          ],
        ),
        border: Border.all(color: const Color.fromARGB(47, 255, 255, 255)),
        boxShadow: glow == null
            ? null
            : [
                BoxShadow(
                  color: glow!.withAlpha(50),
                  blurRadius: 40,
                  spreadRadius: -12,
                  offset: const Offset(0, 16),
                ),
              ],
      ),
      child: child,
    );
  }
}
