import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../app/palette.dart';
import 'ai_orb.dart';

class _NavData {
  const _NavData(this.icon, this.activeIcon, this.label);
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

const _items = [
  _NavData(Icons.home_outlined, Icons.home_rounded, 'Home'),
  _NavData(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'History'),
  _NavData(
    Icons.pie_chart_outline_rounded,
    Icons.pie_chart_rounded,
    'Insights',
  ),
  _NavData(Icons.tune_rounded, Icons.tune_rounded, 'Settings'),
];

class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onAdd,
  });
  final int index;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    Widget item(int i) => _NavItem(
      data: _items[i],
      selected: index == i,
      onTap: () => onChanged(i),
    );

    return LiquidGlassLayer(
      settings: const LiquidGlassSettings(
        refractionHeight: 50, // wide bevel (nearly half of the 72px height)
        refractionAmount: 100, // heavy optical edge distortion
        frost: 1.8, // very light blur so the refraction stays crisp
        highlight: 2, // strong specular rim glint
      ),
      defaultAppearance: const LiquidGlassAppearance(
        tint: Color.fromARGB(101, 97, 97, 97), // ultra-clear glass tint
      ),
      child: LiquidGlass(
        shape:  LiquidRoundedSuperellipse(borderRadius: 36),
        child: SizedBox(
          height: 72,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                item(0),
                item(1),
                AiOrb(size: 54, onTap: onAdd),
                item(2),
                item(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.selected,
    required this.onTap,
  });
  final _NavData data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: 300.ms,
        curve: Curves.easeOutCubic,
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: selected ? const Color(0x26FFFFFF) : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? data.activeIcon : data.icon,
              size: 22,
              color: selected ? Palette.text : Palette.textDim,
            ),
            AnimatedSize(
              duration: 300.ms,
              curve: Curves.easeOutCubic,
              child: selected
                  ? Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        data.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidGlassRimPainter extends CustomPainter {
  const _LiquidGlassRimPainter({required this.radius});
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      Radius.circular(radius),
    );

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.65), // top-left specular catch
          Colors.white.withValues(alpha: 0.08),
          Colors.white.withValues(alpha: 0.05),
          Colors.white.withValues(alpha: 0.35), // bottom-right bounce light
        ],
        stops: const [0.0, 0.35, 0.7, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassRimPainter old) =>
      old.radius != radius;
}
