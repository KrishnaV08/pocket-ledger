import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/format.dart';

class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount(this.value, {super.key, this.style});
  final double value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: 1000.ms,
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(rupees.format(v), style: style),
    );
  }
}