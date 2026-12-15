// import 'dart:math' as math;

// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_animate/flutter_animate.dart';

// import '../app/category_meta.dart';
// import '../app/format.dart';
// import '../app/palette.dart';

// /// Dark base with two slowly drifting glow orbs.
// class AmbientBackground extends StatelessWidget {
//   const AmbientBackground({super.key, required this.child});
//   final Widget child;

//   Widget _orb(Color c, double size) => IgnorePointer(
//         child: RepaintBoundary(
//           child: Container(
//             width: size,
//             height: size,
//             decoration: BoxDecoration(
//               shape: BoxShape.circle,
//               gradient: RadialGradient(colors: [c.o(0.30), c.o(0)]),
//             ),
//           ),
//         ),
//       );

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       color: P.bg,
//       child: Stack(
//         fit: StackFit.expand,
//         children: [
//           Positioned(
//             top: -140,
//             left: -110,
//             child: _orb(P.accent, 400)
//                 .animate(onPlay: (c) => c.repeat(reverse: true))
//                 .moveX(begin: -20, end: 50, duration: 9.seconds, curve: Curves.easeInOut)
//                 .moveY(begin: 0, end: 40, duration: 9.seconds, curve: Curves.easeInOut),
//           ),
//           Positioned(
//             bottom: -160,
//             right: -130,
//             child: _orb(P.accent2, 440)
//                 .animate(onPlay: (c) => c.repeat(reverse: true))
//                 .moveX(begin: 30, end: -40, duration: 11.seconds, curve: Curves.easeInOut)
//                 .moveY(begin: 20, end: -30, duration: 11.seconds, curve: Curves.easeInOut),
//           ),
//           child,
//         ],
//       ),
//     );
//   }
// }

// /// Shrinks slightly while pressed and gives a light haptic tap.
// class PressableScale extends StatefulWidget {
//   const PressableScale({
//     super.key,
//     required this.child,
//     this.onTap,
//     this.scale = 0.96,
//   });
//   final Widget child;
//   final VoidCallback? onTap;
//   final double scale;

//   @override
//   State<PressableScale> createState() => _PressableScaleState();
// }

// class _PressableScaleState extends State<PressableScale> {
//   bool _down = false;

//   void _set(bool v) {
//     if (widget.onTap != null && _down != v) setState(() => _down = v);
//   }

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       behavior: HitTestBehavior.opaque,
//       onTapDown: (_) => _set(true),
//       onTapUp: (_) => _set(false),
//       onTapCancel: () => _set(false),
//       onTap: widget.onTap == null
//           ? null
//           : () {
//               HapticFeedback.lightImpact();
//               widget.onTap!();
//             },
//       child: AnimatedScale(
//         scale: _down ? widget.scale : 1,
//         duration: 120.ms,
//         curve: Curves.easeOutCubic,
//         child: widget.child,
//       ),
//     );
//   }
// }

// /// Translucent dark card with a subtle hairline border and optional tap action.
// class GlassCard extends StatelessWidget {
//   const GlassCard({
//     super.key,
//     required this.child,
//     this.padding = const EdgeInsets.all(18),
//     this.radius = 22,
//     this.color,
//     this.borderColor,
//     this.highlight = false,
//     this.onTap,
//   });

//   final Widget child;
//   final EdgeInsetsGeometry padding;
//   final double radius;
//   final Color? color;
//   final Color? borderColor;
//   final bool highlight;
//   final VoidCallback? onTap;

//   @override
//   Widget build(BuildContext context) {
//     final shape = RoundedRectangleBorder(
//       borderRadius: BorderRadius.circular(radius),
//       side: BorderSide(
//         color: borderColor ??
//             (highlight ? P.accent.o(0.32) : Colors.white.o(0.07)),
//       ),
//     );

//     final card = Container(
//       padding: padding,
//       decoration: ShapeDecoration(
//         color: color ?? P.surface.o(0.78),
//         gradient: highlight
//             ? LinearGradient(
//                 begin: Alignment.topLeft,
//                 end: Alignment.bottomRight,
//                 colors: [P.accent.o(0.14), P.accent2.o(0.10)],
//               )
//             : null,
//         shape: shape,
//       ),
//       child: child,
//     );

//     if (onTap == null) return card;
//     return PressableScale(onTap: onTap, child: card);
//   }
// }

// /// Primary gradient pill button with press feedback and optional loading state.
// class GradientButton extends StatelessWidget {
//   const GradientButton({
//     super.key,
//     required this.label,
//     this.icon,
//     this.onTap,
//     this.loading = false,
//     this.height = 52,
//   });

//   final String label;
//   final IconData? icon;
//   final VoidCallback? onTap;
//   final bool loading;
//   final double height;

//   @override
//   Widget build(BuildContext context) {
//     final enabled = onTap != null && !loading;

//     return PressableScale(
//       onTap: enabled ? onTap : null,
//       child: AnimatedOpacity(
//         opacity: enabled ? 1 : 0.55,
//         duration: 180.ms,
//         child: Container(
//           height: height,
//           padding: const EdgeInsets.symmetric(horizontal: 22),
//           decoration: BoxDecoration(
//             gradient: P.gradient,
//             borderRadius: BorderRadius.circular(height / 2),
//             boxShadow: [
//               BoxShadow(
//                 color: P.accent.o(0.26),
//                 blurRadius: 20,
//                 offset: const Offset(0, 8),
//               ),
//             ],
//           ),
//           child: Row(
//             mainAxisSize: MainAxisSize.min,
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               if (loading)
//                 const SizedBox(
//                   width: 18,
//                   height: 18,
//                   child: CircularProgressIndicator(
//                     strokeWidth: 2.2,
//                     color: P.bg,
//                   ),
//                 )
//               else if (icon != null)
//                 Icon(icon, size: 20, color: P.bg),
//               if (loading || icon != null) const SizedBox(width: 8),
//               Text(
//                 label,
//                 style: const TextStyle(
//                   color: P.bg,
//                   fontSize: 15,
//                   fontWeight: FontWeight.w700,
//                   letterSpacing: 0.1,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }

// /// Smoothly counts to [amount] formatted in Indian rupees.
// class AnimatedRupees extends StatelessWidget {
//   const AnimatedRupees({
//     super.key,
//     required this.amount,
//     this.style,
//     this.duration = const Duration(milliseconds: 550),
//     this.prefix = '',
//   });

//   final double amount;
//   final TextStyle? style;
//   final Duration duration;
//   final String prefix;

//   @override
//   Widget build(BuildContext context) {
//     final baseStyle = (style ?? Theme.of(context).textTheme.headlineLarge)
//         ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

//     return TweenAnimationBuilder<double>(
//       tween: Tween<double>(end: amount),
//       duration: duration,
//       curve: Curves.easeOutCubic,
//       builder: (context, value, _) => Text(
//         '$prefix${rupees.format(value.round())}',
//         style: baseStyle,
//       ),
//     );
//   }
// }

// /// Rounded tinted badge showing a category's icon and accent color.
// class CategoryIcon extends StatelessWidget {
//   const CategoryIcon({
//     super.key,
//     required this.category,
//     this.size = 42,
//     this.iconSize = 20,
//     this.radius = 14,
//   });

//   final String category;
//   final double size;
//   final double iconSize;
//   final double radius;

//   @override
//   Widget build(BuildContext context) {
//     final meta = metaFor(category);
//     return Container(
//       width: size,
//       height: size,
//       decoration: BoxDecoration(
//         color: meta.color.o(0.15),
//         borderRadius: BorderRadius.circular(radius),
//         border: Border.all(color: meta.color.o(0.28)),
//       ),
//       child: Icon(meta.icon, size: iconSize, color: meta.color),
//     );
//   }
// }

// /// Compact pill for displaying or selecting an expense category.
// class CategoryChip extends StatelessWidget {
//   const CategoryChip({
//     super.key,
//     required this.category,
//     this.selected = false,
//     this.onTap,
//   });

//   final String category;
//   final bool selected;
//   final VoidCallback? onTap;

//   @override
//   Widget build(BuildContext context) {
//     final meta = metaFor(category);
//     final pill = AnimatedContainer(
//       duration: 180.ms,
//       curve: Curves.easeOutCubic,
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
//       decoration: BoxDecoration(
//         color: selected ? meta.color.o(0.22) : P.surface.o(0.75),
//         borderRadius: BorderRadius.circular(20),
//         border: Border.all(
//           color: selected ? meta.color.o(0.70) : Colors.white.o(0.08),
//         ),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Icon(
//             meta.icon,
//             size: 16,
//             color: selected ? meta.color : P.textDim,
//           ),
//           const SizedBox(width: 6),
//           Text(
//             meta.label,
//             style: TextStyle(
//               fontSize: 13,
//               fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
//               color: selected ? P.text : P.textDim,
//             ),
//           ),
//         ],
//       ),
//     );

//     if (onTap == null) return pill;
//     return PressableScale(onTap: onTap, child: pill);
//   }
// }

// /// Standard expense row with category badge, relative date, and formatted amount.
// class ExpenseRow extends StatelessWidget {
//   const ExpenseRow({
//     super.key,
//     required this.amount,
//     required this.category,
//     required this.description,
//     required this.date,
//     this.onTap,
//     this.now,
//   });

//   final double amount;
//   final String category;
//   final String description;
//   final DateTime date;
//   final VoidCallback? onTap;
//   final DateTime? now;

//   @override
//   Widget build(BuildContext context) {
//     final meta = metaFor(category);

//     return GlassCard(
//       padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
//       radius: 18,
//       onTap: onTap,
//       child: Row(
//         children: [
//           CategoryIcon(category: category),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   capitalize(description),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                   style: const TextStyle(
//                     color: P.text,
//                     fontSize: 15,
//                     fontWeight: FontWeight.w600,
//                   ),
//                 ),
//                 const SizedBox(height: 3),
//                 Text(
//                   '${meta.label} · ${relativeDay(date, now)}',
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                   style: const TextStyle(
//                     color: P.textDim,
//                     fontSize: 12.5,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 12),
//           Text(
//             rupees.format(amount.round()),
//             style: const TextStyle(
//               color: P.text,
//               fontSize: 15.5,
//               fontWeight: FontWeight.w700,
//               fontFeatures: [FontFeature.tabularFigures()],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// /// Circular gradient progress ring with optional centered content.
// class GradientRing extends StatelessWidget {
//   const GradientRing({
//     super.key,
//     required this.progress,
//     this.size = 112,
//     this.strokeWidth = 8,
//     this.child,
//   });

//   final double progress;
//   final double size;
//   final double strokeWidth;
//   final Widget? child;

//   @override
//   Widget build(BuildContext context) {
//     final clamped = progress.clamp(0.0, 1.0);
//     return SizedBox(
//       width: size,
//       height: size,
//       child: TweenAnimationBuilder<double>(
//         tween: Tween<double>(end: clamped),
//         duration: 450.ms,
//         curve: Curves.easeOutCubic,
//         builder: (context, value, child) => CustomPaint(
//           painter: _GradientRingPainter(value, strokeWidth),
//           child: Center(child: child),
//         ),
//         child: child,
//       ),
//     );
//   }
// }

// class _GradientRingPainter extends CustomPainter {
//   _GradientRingPainter(this.progress, this.strokeWidth);

//   final double progress;
//   final double strokeWidth;

//   @override
//   void paint(Canvas canvas, Size size) {
//     final center = size.center(Offset.zero);
//     final radius = math.max(0.0, (size.shortestSide - strokeWidth) / 2);
//     final rect = Rect.fromCircle(center: center, radius: radius);

//     final track = Paint()
//       ..color = Colors.white.o(0.08)
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = strokeWidth;
//     canvas.drawCircle(center, radius, track);

//     if (progress <= 0) return;

//     final sweep = 2 * math.pi * progress;
//     final arc = Paint()
//       ..shader = const SweepGradient(
//         startAngle: -math.pi / 2,
//         endAngle: 3 * math.pi / 2,
//         colors: [P.accent, P.accent2, P.accent],
//         stops: [0.0, 0.65, 1.0],
//       ).createShader(rect)
//       ..style = PaintingStyle.stroke
//       ..strokeCap = StrokeCap.round
//       ..strokeWidth = strokeWidth;

//     canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
//   }

//   @override
//   bool shouldRepaint(_GradientRingPainter old) =>
//       old.progress != progress || old.strokeWidth != strokeWidth;
// }

// /// Section heading with an optional trailing action button.
// class SectionHeader extends StatelessWidget {
//   const SectionHeader({
//     super.key,
//     required this.title,
//     this.actionLabel,
//     this.onAction,
//   });

//   final String title;
//   final String? actionLabel;
//   final VoidCallback? onAction;

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         Expanded(
//           child: Text(
//             title,
//             style: const TextStyle(
//               color: P.text,
//               fontSize: 16,
//               fontWeight: FontWeight.w700,
//               letterSpacing: -0.2,
//             ),
//           ),
//         ),
//         if (actionLabel != null && onAction != null)
//           PressableScale(
//             onTap: onAction,
//             child: Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
//               child: Text(
//                 actionLabel!,
//                 style: const TextStyle(
//                   color: P.accent,
//                   fontSize: 13.5,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ),
//           ),
//       ],
//     );
//   }
// }

// /// Centered placeholder for empty lists or zero-data states.
// class EmptyState extends StatelessWidget {
//   const EmptyState({
//     super.key,
//     required this.icon,
//     required this.title,
//     required this.subtitle,
//     this.action,
//   });

//   final IconData icon;
//   final String title;
//   final String subtitle;
//   final Widget? action;

//   @override
//   Widget build(BuildContext context) {
//     return Center(
//       child: Padding(
//         padding: const EdgeInsets.all(28),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Container(
//               width: 72,
//               height: 72,
//               decoration: BoxDecoration(
//                 shape: BoxShape.circle,
//                 gradient: LinearGradient(
//                   begin: Alignment.topLeft,
//                   end: Alignment.bottomRight,
//                   colors: [P.accent.o(0.18), P.accent2.o(0.18)],
//                 ),
//                 border: Border.all(color: Colors.white.o(0.08)),
//               ),
//               child: Icon(icon, size: 32, color: P.accent),
//             ),
//             const SizedBox(height: 18),
//             Text(
//               title,
//               textAlign: TextAlign.center,
//               style: const TextStyle(
//                 color: P.text,
//                 fontSize: 18,
//                 fontWeight: FontWeight.w700,
//               ),
//             ),
//             const SizedBox(height: 8),
//             Text(
//               subtitle,
//               textAlign: TextAlign.center,
//               style: const TextStyle(
//                 color: P.textDim,
//                 fontSize: 14,
//                 height: 1.45,
//               ),
//             ),
//             if (action != null) ...[
//               const SizedBox(height: 20),
//               action!,
//             ],
//           ],
//         ),
//       ),
//     );
//   }
// }
