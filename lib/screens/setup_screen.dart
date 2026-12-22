import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pocket_ledger/widgets/aurora.dart';

import '../app/palette.dart';
import '../cubits/cloud_form_cubit.dart';
import '../cubits/model_cubit.dart';
import '../llm/llm_settings.dart';
import '../widgets/ai_orb.dart';
import '../widgets/cloud_key_form.dart';
import '../widgets/gradient_button.dart';

enum _Choice { device, cloud }

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.state});
  final ModelState state;
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  _Choice? _choice;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final downloading = s is ModelDownloading;
    final error = s is ModelMissing ? s.error : null;
    final choice =
        downloading ? _Choice.device : (_choice ?? (error != null ? _Choice.device : null));
    final progress = downloading ? s.progress / 100 : 0.0;

    return Scaffold(
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                children: [
                  SizedBox(
                    width: 150,
                    height: 150,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: 500.ms,
                          curve: Curves.easeOut,
                          builder: (_, v, __) => CustomPaint(
                            size: const Size(150, 150),
                            painter: _RingPainter(v),
                          ),
                        ),
                        AiOrb(size: 96, busy: downloading, onTap: () {}),
                      ],
                    ),
                  ).animate().fadeIn(duration: 600.ms).scale(
                        begin: const Offset(.8, .8),
                        curve: Curves.easeOutBack,
                      ),
                  const SizedBox(height: 22),
                  const Text(
                    'How should your\nAI run?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -.5,
                      color: Colors.white,
                    ),
                  ).animate().fadeIn(delay: 150.ms).slideY(begin: .15),
                  const SizedBox(height: 18),
                  _ChoiceCard(
                    icon: Icons.phone_android_rounded,
                    title: 'Download On-Device AI',
                    subtitle: 'Offline & free · fully private · about 0.5 GB',
                    selected: choice == _Choice.device,
                    onTap: downloading
                        ? null
                        : () => setState(() => _choice = _Choice.device),
                  ),
                  const SizedBox(height: 12),
                  _ChoiceCard(
                    icon: Icons.key_rounded,
                    title: 'Use Your Own API Key',
                    subtitle: 'Instant setup · Gemini, OpenAI or OpenRouter · needs internet',
                    selected: choice == _Choice.cloud,
                    onTap: downloading
                        ? null
                        : () => setState(() => _choice = _Choice.cloud),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSize(
                    duration: 300.ms,
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: switch (choice) {
                      _Choice.device => _DevicePanel(state: s, error: error),
                      _Choice.cloud => BlocProvider(
                          create: (c) => CloudFormCubit(
                            c.read<ModelCubit>(),
                            c.read<LlmSettingsStore>(),
                          ),
                          child: const CloudKeyForm(),
                        ),
                      null => const SizedBox(width: double.infinity),
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DevicePanel extends StatelessWidget {
  const _DevicePanel({required this.state, required this.error});
  final ModelState state;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (s is ModelDownloading) {
      return Column(
        children: [
          Text('${s.progress.toStringAsFixed(0)}%',
              style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabularFigures)),
          const SizedBox(height: 4),
          const Text('Downloading your AI model. Keep the app open.',
              style: TextStyle(color: Palette.textDim)),
        ],
      );
    }
    return Column(
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFF8A80))),
          ),
        GradientButton(
          label: 'Download AI model',
          icon: Icons.download_rounded,
          onPressed: () => context.read<ModelCubit>().download(),
        ),
        const SizedBox(height: 10),
        const Text('One-time download, about 0.5 GB. Use Wi-Fi.',
            style: TextStyle(color: Palette.textDim, fontSize: 12)),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 250.ms,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: selected ? const Color(0x1FFFFFFF) : Palette.glassFill,
          border: Border.all(
            color: selected ? Palette.teal : Palette.glassBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: selected ? Palette.brand : null,
                color: selected ? null : const Color(0x1AFFFFFF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12.5, color: Palette.textDim, height: 1.3)),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: Palette.teal),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);

    canvas.drawArc(
      arc, 0, 2 * pi, false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0x1AFFFFFF),
    );
    if (progress <= 0) return;
    canvas.drawArc(
      arc, -pi / 2, 2 * pi * progress, false,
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