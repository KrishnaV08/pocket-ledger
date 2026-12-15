import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pocket_ledger/widgets/aurora.dart';

import '../app/palette.dart';
import '../cubits/model_cubit.dart';
import '../widgets/ai_orb.dart';

import '../widgets/gradient_button.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key, required this.state});
  final ModelState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final downloading = s is ModelDownloading;
    final progress = downloading ? s.progress / 100 : 0.0;
    final error = s is ModelMissing ? s.error : null;

    return Scaffold(
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  SizedBox(
                        width: 200,
                        height: 200,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: progress),
                              duration: 500.ms,
                              curve: Curves.easeOut,
                              builder: (_, v, __) => CustomPaint(
                                size: const Size(200, 200),
                                painter: _RingPainter(v),
                              ),
                            ),
                            AiOrb(size: 128, busy: downloading, onTap: () {}),
                          ],
                        ),
                      )
                      .animate()
                      .fadeIn(duration: 700.ms)
                      .scale(
                        begin: const Offset(.7, .7),
                        duration: 800.ms,
                        curve: Curves.easeOutBack,
                      ),
                  const SizedBox(height: 36),
                  ShaderMask(
                        shaderCallback: (r) => Palette.brand.createShader(r),
                        child: const Text(
                          'Your private AI,\nright on this phone',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            letterSpacing: -.5,
                            color: Colors.white,
                          ),
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 250.ms, duration: 600.ms)
                      .slideY(begin: .2, curve: Curves.easeOutCubic),
                  const SizedBox(height: 14),
                  const Text(
                    'Type "450 groceries and 200 cab yesterday" and a small AI '
                    'model running entirely on your device organizes it for you.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Palette.textDim,
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ).animate().fadeIn(delay: 400.ms, duration: 600.ms),
                  const SizedBox(height: 22),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _Pill(Icons.lock_rounded, 'Private'),
                      _Pill(Icons.wifi_off_rounded, 'Works offline'),
                      _Pill(Icons.bolt_rounded, 'No account'),
                    ],
                  ).animate().fadeIn(delay: 550.ms, duration: 600.ms),
                  const Spacer(flex: 3),
                  AnimatedSwitcher(
                    duration: 350.ms,
                    child: downloading
                        ? Column(
                            key: const ValueKey('dl'),
                            children: [
                              Text(
                                '${s.progress.toStringAsFixed(0)}%',
                                style: const TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: tabularFigures,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Downloading your AI model. Keep the app open.',
                                style: TextStyle(color: Palette.textDim),
                              ),
                            ],
                          )
                        : Column(
                            key: const ValueKey('idle'),
                            children: [
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Text(
                                    error,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFFF8A80),
                                    ),
                                  ),
                                ),
                              GradientButton(
                                label: 'Download AI model',
                                icon: Icons.download_rounded,
                                onPressed: () =>
                                    context.read<ModelCubit>().download(),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'One-time download, about 0.5 GB. Use Wi-Fi.',
                                style: TextStyle(
                                  color: Palette.textDim,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                  ).animate().fadeIn(delay: 700.ms, duration: 600.ms),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.glassFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Palette.teal),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);

    canvas.drawArc(
      arc,
      0,
      2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0x1AFFFFFF),
    );

    if (progress <= 0) return;
    canvas.drawArc(
      arc,
      -pi / 2,
      2 * pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          colors: [Palette.teal, Palette.violet, Palette.pink, Palette.teal],
          transform: GradientRotation(-pi / 2),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
