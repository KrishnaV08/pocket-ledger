import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/palette.dart';
import '../cubits/cloud_form_cubit.dart';
import '../cubits/model_cubit.dart';
import '../llm/llm_settings.dart';
import '../widgets/cloud_key_form.dart';
import '../widgets/glass_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _showCloud = context.read<ModelCubit>().state is ModelCloudReady;

  @override
  Widget build(BuildContext context) {
    final models = context.read<ModelCubit>();
    return BlocListener<ModelCubit, ModelState>(
      // e.g. the key was removed, so the app dropped back to on-device
      listenWhen: (a, b) => a is ModelCloudReady && b is! ModelCloudReady,
      listener: (_, __) => setState(() => _showCloud = false),
      child: BlocBuilder<ModelCubit, ModelState>(
        builder: (context, state) {
          final cloudActive = state is ModelCloudReady;
          return SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
              children: [
                const Text('Settings',
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.8)),
                const SizedBox(height: 20),
                if (models.settings.keyUnreadable) ...[
                  const _Notice(
                      'Your saved API key couldn’t be read and was removed. '
                      'This can happen after restoring a phone backup. '
                      'Enter it again below.'),
                  const SizedBox(height: 14),
                ],
                const _Title('AI engine'),
                const SizedBox(height: 10),
                _EngineSwitch(
                  cloud: _showCloud,
                  onChanged: (cloud) async {
                    setState(() => _showCloud = cloud);
                    if (!cloud && cloudActive) await models.useOnDevice();
                  },
                ).animate().fadeIn(duration: 350.ms),
                const SizedBox(height: 10),
                Text('Active: ${_activeLabel(state)}',
                    style: const TextStyle(color: Palette.textDim, fontSize: 13)),
                const SizedBox(height: 14),
                GlassCard(
                  child: AnimatedSize(
                    duration: 300.ms,
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _showCloud
                        ? BlocProvider(
                            key: const ValueKey('cloud-form'),
                            create: (c) => CloudFormCubit(
                                models, c.read<LlmSettingsStore>()),
                            child: const CloudKeyForm(showRemove: true),
                          )
                        : _OnDeviceInfo(state: state),
                  ),
                ),
                if (_showCloud) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Use on-device when offline',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15)),
                              const SizedBox(height: 2),
                              Text(
                                cloudActive
                                    ? 'Only works if the model is downloaded on this phone.'
                                    : 'Save a key above to turn this on.',
                                style: const TextStyle(
                                    fontSize: 12, color: Palette.textDim),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: cloudActive
                              ? state.fallbackToLocal
                              : models.settings.fallbackToLocal,
                          onChanged: cloudActive ? models.setFallback : null,
                          activeTrackColor: Palette.teal,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                const _Title('Privacy'),
                const SizedBox(height: 10),
                GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    cloudActive
                        ? 'Typed and spoken sentences are sent to '
                            '${state.config.provider.label} using your key. '
                            'Receipts are read on this phone and never sent. '
                            'Your key is stored encrypted on this device.'
                        : 'Expenses and AI processing stay on this phone. '
                            'Voice dictation uses Android’s speech service, '
                            'which may use the network.',
                    style: const TextStyle(
                        fontSize: 13, height: 1.45, color: Palette.textDim),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _activeLabel(ModelState s) => switch (s) {
        ModelCloudReady(:final config) =>
          '${config.provider.label} · ${config.model}',
        ModelReady() => 'On-device · Gemma 3 1B',
        _ => 'Starting…',
      };
}

class _OnDeviceInfo extends StatelessWidget {
  const _OnDeviceInfo({required this.state});
  final ModelState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final loadNote = s is ModelReady && s.loadMs > 0
        ? 'Loaded in ${(s.loadMs / 1000).toStringAsFixed(1)}s. '
        : '';
    return SizedBox(
      width: double.infinity,
      child: Row(
        children: [
          const Icon(Icons.phone_android_rounded, color: Palette.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$loadNote''Runs fully on this phone. Free and works offline.',
              style: const TextStyle(color: Palette.textDim, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.2));
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => GlassCard(
        radius: 18,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Palette.pink),
            const SizedBox(width: 12),
            Expanded(
                child: Text(text,
                    style: const TextStyle(fontSize: 13, height: 1.4))),
          ],
        ),
      );
}

class _EngineSwitch extends StatelessWidget {
  const _EngineSwitch({required this.cloud, required this.onChanged});
  final bool cloud;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, IconData icon, bool selected, VoidCallback tap) =>
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: AnimatedContainer(
              duration: 250.ms,
              curve: Curves.easeOutCubic,
              height: 44,
              decoration: BoxDecoration(
                gradient: selected ? Palette.brand : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 18,
                      color: selected ? Colors.white : Palette.textDim),
                  const SizedBox(width: 8),
                  Text(label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : Palette.textDim,
                      )),
                ],
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Palette.glassFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.glassBorder),
      ),
      child: Row(
        children: [
          seg('On-device', Icons.phone_android_rounded, !cloud,
              () => onChanged(false)),
          seg('Cloud · your key', Icons.cloud_outlined, cloud,
              () => onChanged(true)),
        ],
      ),
    );
  }
}