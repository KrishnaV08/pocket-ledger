import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:pocket_ledger/receipt_scanner.dart';
import 'package:pocket_ledger/screens/home_screens.dart';
import 'package:pocket_ledger/screens/settings_screen.dart';
import 'package:pocket_ledger/widgets/aurora.dart';
import 'add_sheet.dart';
import '../app/palette.dart';
import '../widgets/floating_nav.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _recoverLostCameraReceipt();
  }

  Future<void> _recoverLostCameraReceipt() async {
    final scanner = ReceiptScanner();
    try {
      final lost = await scanner.retrieveLostScan();
      if (lost == null || !mounted) return;
      setState(() => _showSplash = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (lost) {
          case LostScanText(:final text):
            showAddSheet(context, initialReceiptText: text);
          case LostScanError(:final message):
            showAddSheet(context, initialError: message);
        }
      });
    } finally {
      await scanner.dispose();
    }
  }

  static const _tabs = <Widget>[
    HomeScreen(),
    _Placeholder('History'),
    _Placeholder('Insights'),
    SettingsScreen(),
  ];
  void _onAdd() {
    HapticFeedback.mediumImpact();
    showAddSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),

          if (!_showSplash) ...[
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: 350.ms,
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .02),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_index),
                  child: _tabs[_index],
                ),
              ).animate().fadeIn(duration: 300.ms, curve: Curves.easeOut),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12 + bottomInset,
              child: FloatingNav(
                index: _index,
                onChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _index = i);
                },
                onAdd: _onAdd,
              )
                  .animate()
                  .fadeIn(delay: 100.ms, duration: 350.ms)
                  .slideY(
                    begin: 1,
                    duration: 450.ms,
                    curve: Curves.easeOutCubic,
                  ),
            ),
          ],

          if (_showSplash)
            Positioned.fill(
              child: _SplashLogo(
                onComplete: () {
                  if (mounted) setState(() => _showSplash = false);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SplashLogo extends StatefulWidget {
  const _SplashLogo({required this.onComplete});
  final VoidCallback onComplete;

  @override
  State<_SplashLogo> createState() => _SplashLogoState();
}

class _SplashLogoState extends State<_SplashLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );

    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.75, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 12.0)
            .chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 45,
      ),
    ]).animate(_ctrl);

    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 25,
      ),
    ]).animate(_ctrl);

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FadeTransition(
          opacity: _opacity,
          child: ScaleTransition(
            scale: _scale,
            child: Image.asset(
              'assets/logos/logo.png',
              width: 112,
              height: 112,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '$name\ncoming soon',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, color: Palette.textDim),
      ),
    );
  }
}
