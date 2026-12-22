import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:pocket_ledger/draft.dart';
import 'package:pocket_ledger/llm/engine_wiring.dart';
import 'package:pocket_ledger/llm/local_llm_backend.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../app/category_meta.dart';
import '../app/format.dart';
import '../app/palette.dart';
import '../cubits/add_cubit.dart';
import '../cubits/expenses_cubit.dart';
import '../cubits/model_cubit.dart';
import '../expense_extractor.dart';
import '../expense_parser.dart' show expenseCategories;
import '../receipt_scanner.dart';
import '../widgets/ai_orb.dart';
import '../widgets/animated_amount.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';

Future<void> showAddSheet(
  BuildContext context, {
  String? initialReceiptText,
  String? initialError,
}) async {
  final models = context.read<ModelCubit>();
  // Works with either engine: on-device or your own API key.
  if (models.state is! ModelReady && models.state is! ModelCloudReady) return;
  final expenses = context.read<ExpensesCubit>();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible:
        false, // closing is explicit, so a running model call is never orphaned
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => BlocProvider(
      create: (_) {
        final cubit = createAddCubit(models, expenses);
        if (initialReceiptText != null) {
          cubit.submitReceipt(initialReceiptText);
        }
        return cubit;
      },
      child: AddSheet(initialError: initialError),
    ),
  );
}

class AddSheet extends StatefulWidget {
  const AddSheet({super.key, this.initialError});
  final String? initialError;
  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  final _controller = TextEditingController();
  final _speech = SpeechToText();
  final _scanner = ReceiptScanner();

  bool _speechReady = false;
  bool _isListening = false;
  bool _isScanning = false;
  String? _inputError;

  @override
  void initState() {
    super.initState();
    _inputError = widget.initialError;
  }

  @override
  void dispose() {
    _speech.stop();
    _scanner.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    HapticFeedback.mediumImpact();

    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _inputError = null);

    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isListening = false;
            _inputError = err.errorMsg == 'error_no_match'
                ? 'Didn’t catch that. Try speaking again.'
                : 'Voice input unavailable (${err.errorMsg}).';
          });
        },
      );
    }

    if (!_speechReady) {
      if (mounted) {
        setState(() {
          _inputError = 'Allow microphone permission to use voice input.';
        });
      }
      return;
    }

    if (mounted) setState(() => _isListening = true);

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        _controller.text = result.recognizedWords;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
      },
      pauseFor: const Duration(seconds: 3),
      listenFor: const Duration(seconds: 30),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  Future<void> _scanReceipt() async {
    HapticFeedback.mediumImpact();

    if (_isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() => _isListening = false);
      }
    }

    if (!mounted) return;
    FocusScope.of(context).unfocus();

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ReceiptSourceSheet(
        onSelected: (source) {
          HapticFeedback.selectionClick();
          Navigator.pop(ctx, source);
        },
      ),
    );

    if (source == null || !mounted) return;

    final modelCubit = context.read<ModelCubit>();
    setState(() {
      _isScanning = true;
      _inputError = null;
    });

    try {
      if (source == ImageSource.camera) {
        // Free GPU/native LLM memory before Android opens the heavy camera app.
        await modelCubit.releaseForCamera();
      }
      final text = await _scanner.scan(source);

      if (!mounted) return;

      if (text == null) {
        setState(() => _isScanning = false);
        return;
      }

      if (text.trim().isEmpty) {
        setState(() {
          _isScanning = false;
          _inputError = 'Could not read any text from that receipt.';
        });
        return;
      }

      setState(() => _isScanning = false);

      debugPrint('OCR:\n$text'); // real receipts become test cases
      context.read<AddCubit>().submitReceipt(text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _inputError = 'Failed to scan receipt. Try a clearer photo.';
        });
      }
    } finally {
      if (source == ImageSource.camera) {
        modelCubit.warmUp();
      }
    }
  }

  Future<void> _submit() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    }
    if (_controller.text.trim().isEmpty) {
      HapticFeedback.lightImpact();
      return;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    context.read<AddCubit>().submit(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = (MediaQuery.sizeOf(context).height * .92 - inset).clamp(
      240.0,
      2000.0,
    );

    return BlocConsumer<AddCubit, AddState>(
      listener: (ctx, s) {
        if (s is AddSaved) {
          HapticFeedback.mediumImpact();
          Future.delayed(1100.ms, () {
            if (ctx.mounted) Navigator.of(ctx).pop();
          });
        }
      },
      builder: (ctx, s) {
        final Widget view = switch (s) {
          AddIdle(:final error) => _IdleView(
            key: const ValueKey('idle'),
            controller: _controller,
            error: _inputError ?? error,
            isListening: _isListening,
            isScanning: _isScanning,
            onToggleVoice: _toggleVoice,
            onScanReceipt: _scanReceipt,
            onSubmit: _submit,
          ),
          AddThinking(:final text, :final providerLabel) => _ThinkingView(
            key: const ValueKey('thinking'),
            text: text,
            providerLabel: providerLabel,
          ),
          AddReview r => _ReviewView(key: const ValueKey('review'), state: r),
          AddSaved(:final count) => _SavedView(
            key: const ValueKey('saved'),
            count: count,
          ),
        };
        final canClose = !_isScanning && s is! AddThinking && s is! AddSaved;

        return PopScope(
          canPop: !_isScanning && s is! AddThinking,
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xF2090D18),
                    border: Border(top: BorderSide(color: Palette.glassBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxH),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const SizedBox(width: 48),
                              Expanded(
                                child: Center(
                                  child: Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: const Color(0x33FFFFFF),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 48,
                                child: canClose
                                    ? IconButton(
                                        onPressed: () {
                                          _speech.stop();
                                          Navigator.of(context).pop();
                                        },
                                        icon: const Icon(Icons.close_rounded),
                                        color: Palette.textDim,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                          Flexible(
                            child: AnimatedSize(
                              duration: 350.ms,
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.topCenter,
                              child: AnimatedSwitcher(
                                duration: 300.ms,
                                layoutBuilder: (current, previous) => Stack(
                                  alignment: Alignment.topCenter,
                                  children: [
                                    ...previous,
                                    if (current != null) current,
                                  ],
                                ),
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(opacity: anim, child: child),
                                child: view,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- idle

const _examples = [
  '450 groceries and 200 cab yesterday',
  'netflix 649 3 days ago',
  'lunch 180 today, dinner 320 two days ago',
];

class _IdleView extends StatelessWidget {
  const _IdleView({
    super.key,
    required this.controller,
    required this.error,
    required this.isListening,
    required this.isScanning,
    required this.onToggleVoice,
    required this.onScanReceipt,
    required this.onSubmit,
  });
  final TextEditingController controller;
  final String? error;
  final bool isListening;
  final bool isScanning;
  final VoidCallback onToggleVoice;
  final VoidCallback onScanReceipt;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final subtitle = isScanning
        ? 'Reading receipt text on-device…'
        : isListening
        ? 'Listening… tap the mic when done.'
        : 'Type, speak, or scan a receipt.';

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What did you spend?',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: 200.ms,
              child: Text(
                subtitle,
                key: ValueKey(subtitle),
                style: TextStyle(
                  color: (isListening || isScanning)
                      ? Palette.teal
                      : Palette.textDim,
                ),
              ),
            ),
            const SizedBox(height: 16),
            GlassCard(
              radius: 22,
              glow: isListening ? Palette.teal : null,
              padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      autofocus: false,
                      minLines: 2,
                      maxLines: 4,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => onSubmit(),
                      cursorColor: Palette.teal,
                      style: const TextStyle(fontSize: 18),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: '450 groceries and 200 cab yesterday',
                        hintStyle: TextStyle(
                          color: Palette.textDim.withAlpha(120),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, left: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ScanButton(scanning: isScanning, onTap: onScanReceipt),
                        const SizedBox(width: 8),
                        _MicButton(
                          listening: isListening,
                          onTap: onToggleVoice,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _examples.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    controller.text = _examples[i];
                    controller.selection = TextSelection.collapsed(
                      offset: controller.text.length,
                    );
                  },
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Palette.glassFill,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Palette.glassBorder),
                    ),
                    child: Text(
                      _examples[i],
                      style: const TextStyle(
                        fontSize: 13,
                        color: Palette.textDim,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: const TextStyle(color: Color(0xFFFF8A80)),
              ).animate().fadeIn(duration: 250.ms).shakeX(hz: 4, amount: 4),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => context.read<AddCubit>().startManual(),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Add manually'),
                  style: TextButton.styleFrom(foregroundColor: Palette.textDim),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GradientButton(
                    label: 'Understand',
                    icon: Icons.auto_awesome_rounded,
                    onPressed: onSubmit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.scanning, required this.onTap});
  final bool scanning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: scanning ? null : onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Palette.glassFill,
          border: Border.all(color: Palette.glassBorder),
        ),
        child: scanning
            ? const Padding(
                padding: EdgeInsets.all(11),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Palette.teal,
                ),
              )
            : const Icon(
                Icons.document_scanner_rounded,
                size: 20,
                color: Palette.textDim,
              ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({required this.listening, required this.onTap});
  final bool listening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 250.ms,
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: listening ? Palette.brand : null,
          color: listening ? null : Palette.glassFill,
          border: Border.all(
            color: listening ? Palette.teal : Palette.glassBorder,
          ),
          boxShadow: [
            if (listening)
              BoxShadow(
                color: Palette.teal.withAlpha(110),
                blurRadius: 16,
                spreadRadius: 1,
              ),
          ],
        ),
        child: Icon(
          listening ? Icons.stop_rounded : Icons.mic_rounded,
          size: 20,
          color: listening ? Colors.white : Palette.teal,
        ),
      ),
    );

    if (!listening) return button;

    return button
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scale(
          begin: const Offset(0.94, 0.94),
          end: const Offset(1.08, 1.08),
          duration: 650.ms,
          curve: Curves.easeInOut,
        );
  }
}

// ------------------------------------------------------------ thinking

class _ThinkingView extends StatefulWidget {
  const _ThinkingView({super.key, required this.text, this.providerLabel});
  final String text;

  /// Null means the on-device model is running.
  final String? providerLabel;

  @override
  State<_ThinkingView> createState() => _ThinkingViewState();
}

class _ThinkingViewState extends State<_ThinkingView> {
  static const _steps = [
    'Reading your sentence',
    'Finding amounts and dates',
    'Sorting into categories',
    'Double-checking the numbers',
  ];
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(1600.ms, (_) {
      if (mounted) setState(() => _i = (_i + 1) % _steps.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cloud = widget.providerLabel != null;
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AiOrb(size: 96, busy: true, onTap: () {}),
            const SizedBox(height: 22),
            AnimatedSwitcher(
              duration: 350.ms,
              child: Text(
                _steps[_i],
                key: ValueKey(_i),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  cloud ? Icons.cloud_upload_outlined : Icons.lock_rounded,
                  size: 13,
                  color: cloud ? Palette.violet : Palette.teal,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    cloud
                        ? 'Sent to ${widget.providerLabel} with your own API key.'
                        : 'Running on this phone. Nothing is sent anywhere.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Palette.textDim,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            GlassCard(
              radius: 18,
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  '“${widget.text}”',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Palette.textDim,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const _SkeletonCard(),
          ],
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  Widget _bar(double w, double h) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(8),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(140, 14),
                    const SizedBox(height: 8),
                    _bar(90, 10),
                  ],
                ),
              ),
              _bar(60, 16),
            ],
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 1500.ms, color: const Color(0x33FFFFFF));
  }
}

// -------------------------------------------------------------- review

class _Enter extends StatelessWidget {
  const _Enter({
    required this.index,
    required this.child,
    required ValueKey<String> key,
  });
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = 380 + 90 * index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(90 * index / total, 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({super.key, required this.state});
  final AddReview state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AddCubit>();
    final drafts = state.drafts;
    final total = drafts.fold<double>(0, (s, d) => s + d.amount);
    final paise = (total * 100).round();
    final cleanTotal = paise / 100;
    final totalFormatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: paise % 100 != 0 ? 2 : 0,
    );
    final allValid = drafts.every((d) => d.valid);

    final subtitle = state.fromAi
        ? 'Understood on-device in '
              '${((state.latencyMs ?? 0) / 1000).toStringAsFixed(1)}s. '
              'Tap anything to fix it.'
        : 'Fill in the details.';

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.fromAi ? 'Does this look right?' : 'New expense',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Palette.textDim),
                  ),
                  if (state.notice != null) _FallbackNotice(state.notice!),
                  const SizedBox(height: 16),
                  for (var i = 0; i < drafts.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _Enter(
                        key: ValueKey('enter-${drafts[i].id}'),
                        index: i,
                        child: _DraftCard(
                          key: ValueKey(drafts[i].id),
                          draft: drafts[i],
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: cubit.addBlank,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add another'),
                        style: TextButton.styleFrom(
                          foregroundColor: Palette.teal,
                        ),
                      ),
                      if (state.fromAi)
                        TextButton.icon(
                          onPressed: cubit.backToInput,
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: const Text('Edit sentence'),
                          style: TextButton.styleFrom(
                            foregroundColor: Palette.textDim,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(fontSize: 12, color: Palette.textDim),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: cleanTotal, end: cleanTotal),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => Text(
                        totalFormatter.format(value),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Opacity(
                    opacity: allValid ? 1 : .4,
                    child: GradientButton(
                      label: drafts.length == 1
                          ? 'Save expense'
                          : 'Save ${drafts.length} expenses',
                      icon: Icons.check_rounded,
                      onPressed: allValid
                          ? cubit.save
                          : () => HapticFeedback.lightImpact(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends StatefulWidget {
  const _DraftCard({super.key, required this.draft});
  final Draft draft;
  @override
  State<_DraftCard> createState() => _DraftCardState();
}

class _DraftCardState extends State<_DraftCard> {
  late final TextEditingController _desc = TextEditingController(
    text: widget.draft.description,
  );
  late final TextEditingController _amount = TextEditingController(
    text: _amountText(widget.draft.amount),
  );

  static String _amountText(double a) => a <= 0
      ? ''
      : (a == a.roundToDouble() ? a.toInt().toString() : a.toStringAsFixed(2));
  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.draft.date,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      context.read<AddCubit>().edit(
        widget.draft.id,
        (d) => d.copyWith(date: picked),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final meta = metaFor(d.category);
    final cubit = context.read<AddCubit>();

    return GlassCard(
      radius: 24,
      glow: meta.color,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              AnimatedContainer(
                duration: 300.ms,
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: meta.color.withAlpha(50),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: AnimatedSwitcher(
                  duration: 250.ms,
                  child: Icon(
                    meta.icon,
                    key: ValueKey(d.category),
                    color: meta.color,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                flex: 5,
                child: TextField(
                  controller: _desc,
                  onChanged: (v) =>
                      cubit.edit(d.id, (x) => x.copyWith(description: v)),
                  cursorColor: Palette.teal,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'What was it?',
                    hintStyle: TextStyle(color: Palette.textDim.withAlpha(120)),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Expanded(
                flex: 3,
                child: TextField(
                  controller: _amount,
                  autofocus: d.amount <= 0,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  textAlign: TextAlign.end,
                  onChanged: (v) => cubit.edit(
                    d.id,
                    (x) => x.copyWith(amount: double.tryParse(v) ?? 0),
                  ),
                  cursorColor: Palette.teal,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFeatures: tabularFigures,
                    color: d.valid ? Palette.text : const Color(0xFFFF8A80),
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: '0',
                    prefixText: '₹',
                    prefixStyle: TextStyle(
                      fontSize: 22,
                      color: Palette.textDim,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final c in expenseCategories)
                _CategoryChip(
                  category: c,
                  selected: c == d.category,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    cubit.edit(d.id, (x) => x.copyWith(category: c));
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Palette.glassBorder),
          const SizedBox(height: 8),
          Row(
            children: [
              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.glassFill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Palette.glassBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 14,
                        color: Color.fromARGB(195, 154, 164, 191),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        friendlyDate(d.date),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => cubit.remove(d.id),
                icon: const Icon(Icons.delete_outline_rounded),
                color: Palette.textDim,
                tooltip: 'Remove',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });
  final String category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = metaFor(category);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 250.ms,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? meta.color.withAlpha(55) : Palette.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? meta.color : Palette.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              meta.icon,
              size: 16,
              color: selected ? meta.color : Palette.textDim,
            ),
            const SizedBox(width: 6),
            Text(
              meta.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Palette.text : Palette.textDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- saved

class _SavedView extends StatelessWidget {
  const _SavedView({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: Palette.brand,
                    boxShadow: [
                      BoxShadow(
                        color: Palette.teal.withAlpha(110),
                        blurRadius: 36,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 48,
                    color: Colors.white,
                  ),
                )
                .animate()
                .scale(
                  begin: const Offset(.3, .3),
                  duration: 700.ms,
                  curve: Curves.elasticOut,
                )
                .fadeIn(duration: 200.ms),
            const SizedBox(height: 20),
            const Text(
              'Saved',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ).animate().fadeIn(delay: 200.ms),
            const SizedBox(height: 4),
            Text(
              '$count expense${count == 1 ? '' : 's'} added',
              style: const TextStyle(color: Palette.textDim),
            ).animate().fadeIn(delay: 300.ms),
          ],
        ),
      ),
    );
  }
}

class _ReceiptSourceSheet extends StatefulWidget {
  final ValueChanged<ImageSource> onSelected;

  const _ReceiptSourceSheet({required this.onSelected});

  @override
  State<_ReceiptSourceSheet> createState() => _ReceiptSourceSheetState();
}

class _ReceiptSourceSheetState extends State<_ReceiptSourceSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _slide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF101522);
    const surface = Color(0xFF1A2232);

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Container(
          decoration: const BoxDecoration(
            color: background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(
              top: BorderSide(color: Color(0xFF30394A), width: 0.8),
            ),
          ),
          child: Stack(
            children: [
              // Ambient teal glow
              Positioned(
                top: -100,
                right: -80,
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Palette.teal.withValues(alpha: 0.13),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),

                      // Header
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Palette.teal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Palette.teal.withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Icon(
                              Icons.document_scanner_rounded,
                              color: Palette.teal,
                              size: 24,
                            ),
                          ),

                          const SizedBox(width: 14),

                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Scan a receipt',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Choose how you want to import it',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF929BAD),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // Camera option
                      _SourceOption(
                        icon: Icons.camera_alt_rounded,
                        title: 'Take a photo',
                        subtitle: 'Capture a receipt using your camera',
                        accent: Palette.teal,
                        background: surface,
                        onTap: () => widget.onSelected(ImageSource.camera),
                      ),

                      const SizedBox(height: 13),

                      // Gallery option
                      _SourceOption(
                        icon: Icons.photo_library_rounded,
                        title: 'Choose from gallery',
                        subtitle: 'Import an existing receipt image',
                        accent: Palette.violet,
                        background: surface,
                        onTap: () => widget.onSelected(ImageSource.gallery),
                      ),

                      const SizedBox(height: 26),

                      // Footer
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'TEXT EXTRACTED AUTOMATICALLY',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SOURCE SELECTION CARD
// ============================================================

class _SourceOption extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Color background;
  final VoidCallback onTap;

  const _SourceOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.background,
    required this.onTap,
  });

  @override
  State<_SourceOption> createState() => _SourceOptionState();
}

class _SourceOptionState extends State<_SourceOption> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOut,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            setState(() => _pressed = value);
          },
          borderRadius: BorderRadius.circular(22),
          splashColor: widget.accent.withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: widget.background,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: widget.accent.withValues(alpha: 0.17)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Row(
                children: [
                  // Icon
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          widget.accent.withValues(alpha: 0.24),
                          widget.accent.withValues(alpha: 0.07),
                        ],
                      ),
                    ),
                    child: Icon(widget.icon, color: widget.accent, size: 25),
                  ),

                  const SizedBox(width: 15),

                  // Title and subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.subtitle,
                          style: const TextStyle(
                            color: Color(0xFF929BAD),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Arrow
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: widget.accent.withValues(alpha: 0.8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FallbackNotice extends StatelessWidget {
  const _FallbackNotice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Palette.violet.withAlpha(40),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.phone_android_rounded,
              size: 14,
              color: Palette.violet,
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: const TextStyle(fontSize: 12))),
          ],
        ),
      ),
    );
  }
}
