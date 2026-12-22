import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/palette.dart';
import '../cubits/cloud_form_cubit.dart';
import '../llm/cloud_providers.dart';
import '../llm/key_mask.dart';
import 'glass_card.dart';
import 'gradient_button.dart';

class CloudKeyForm extends StatefulWidget {
  const CloudKeyForm({super.key, this.showRemove = false});
  final bool showRemove;
  @override
  State<CloudKeyForm> createState() => _CloudKeyFormState();
}

class _CloudKeyFormState extends State<CloudKeyForm> {
  late final TextEditingController _model;
  final _key = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _model =
        TextEditingController(text: context.read<CloudFormCubit>().state.model);
  }

  @override
  void dispose() {
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim();
    if (t == null || t.isEmpty || !mounted) return;
    _key.text = t;
    context.read<CloudFormCubit>().setKey(t);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CloudFormCubit>();
    return BlocConsumer<CloudFormCubit, CloudFormState>(
      listenWhen: (a, b) =>
          a.model != b.model || (b.typedKey.isEmpty && a.typedKey.isNotEmpty),
      listener: (_, s) {
        if (_model.text != s.model) {
          _model.value = TextEditingValue(
            text: s.model,
            selection: TextSelection.collapsed(offset: s.model.length),
          );
        }
        if (s.typedKey.isEmpty && _key.text.isNotEmpty) _key.clear();
      },
      builder: (context, s) {
        final label = s.provider.label;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in CloudProvider.values)
                  _Pick(
                    label: p.label,
                    selected: p == s.provider,
                    onTap: () => cubit.selectProvider(p),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const _Label('Model'),
            _Field(
              controller: _model,
              enabled: !s.busy,
              hint: s.provider.defaultModel,
              onChanged: cubit.setModel,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in s.provider.suggestedModels)
                  _Pick(
                    label: m,
                    small: true,
                    selected: m == s.model.trim(),
                    onTap: () => cubit.setModel(m),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const _Label('API key'),
            _Field(
              controller: _key,
              enabled: !s.busy,
              obscure: _obscure,
              hint: s.hasSavedKey
                  ? 'Saved: ${maskKey(s.savedKey!)} (paste to replace)'
                  : 'Paste your $label key',
              onChanged: cubit.setKey,
              suffix: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded),
                    color: Palette.textDim,
                    iconSize: 20,
                  ),
                  IconButton(
                    onPressed: s.busy ? null : _paste,
                    icon: const Icon(Icons.content_paste_rounded),
                    color: Palette.textDim,
                    iconSize: 20,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text('Get a key at ${s.provider.keyHelp}',
                style: const TextStyle(fontSize: 12, color: Palette.textDim)),
            if (s.error != null) ...[
              const SizedBox(height: 12),
              Text(s.error!, style: const TextStyle(color: Color(0xFFFF8A80))),
              if (s.canSaveAnyway)
                TextButton(
                  onPressed: () => cubit.testAndSave(skipTest: true),
                  child: const Text('Save anyway'),
                ),
            ],
            if (s.justSaved) ...[
              const SizedBox(height: 12),
              const Row(children: [
                Icon(Icons.check_circle_rounded, size: 18, color: Palette.teal),
                SizedBox(width: 8),
                Text('Saved. Cloud AI is active.'),
              ]),
            ],
            const SizedBox(height: 16),
            Opacity(
              opacity: s.busy ? .6 : 1,
              child: AbsorbPointer(
                absorbing: s.busy,
                child: GradientButton(
                  label: s.busy ? 'Testing…' : 'Test & save',
                  icon: s.busy
                      ? Icons.hourglass_top_rounded
                      : Icons.verified_rounded,
                  onPressed: () => cubit.testAndSave(),
                ),
              ),
            ),
            if (widget.showRemove && s.hasSavedKey)
              TextButton.icon(
                onPressed: s.busy ? null : cubit.removeKey,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove key'),
                style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF8A80)),
              ),
            const SizedBox(height: 12),
            GlassCard(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Typed and spoken sentences are sent to $label using your key. '
                'Receipts are always read on this phone. Your key is stored '
                'encrypted on this device and only ever sent to $label. '
                'Free tiers may let providers use prompts to improve their '
                'products, so check their terms.',
                style: const TextStyle(
                    fontSize: 12, height: 1.4, color: Palette.textDim),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Palette.textDim)),
      );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.onChanged,
    required this.hint,
    this.enabled = true,
    this.obscure = false,
    this.suffix,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;
  final bool enabled;
  final bool obscure;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: TextField(
        controller: controller,
        enabled: enabled,
        obscureText: obscure,
        enableSuggestions: false,
        autocorrect: false,
        onChanged: onChanged,
        cursorColor: Palette.teal,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,
          hintStyle: TextStyle(color: Palette.textDim.withAlpha(120)),
          suffixIcon: suffix,
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.label,
    required this.selected,
    required this.onTap,
    this.small = false,
  });
  final String label;
  final bool selected;
  final bool small;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
            horizontal: small ? 10 : 14, vertical: small ? 6 : 9),
        decoration: BoxDecoration(
          color: selected ? Palette.teal.withAlpha(40) : Palette.glassFill,
          borderRadius: BorderRadius.circular(small ? 12 : 16),
          border:
              Border.all(color: selected ? Palette.teal : Palette.glassBorder),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: small ? 12 : 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Palette.text : Palette.textDim,
            )),
      ),
    );
  }
}