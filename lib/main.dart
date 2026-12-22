import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:pocket_ledger/llm/llm_settings.dart';

import 'app/theme.dart';
import 'config.dart';
import 'cubits/expenses_cubit.dart';
import 'cubits/model_cubit.dart';
import 'expense_store.dart';
import 'screens/app_shell.dart';
import 'screens/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlass.precache();
  await FlutterEdgeAi.initialize(
    inferenceEngines: const [LiteRtLmEngine()],
    huggingFaceToken: hfToken.isEmpty ? null : hfToken,
  );
  final store = await ExpenseStore.open();
  final settingsStore = LlmSettingsStore(FlutterSecretStore());

  runApp(MultiBlocProvider(
    providers: [
      RepositoryProvider<LlmSettingsStore>.value(value: settingsStore),
      BlocProvider(create: (_) => ModelCubit(settingsStore)..init()),
      BlocProvider(create: (_) => ExpensesCubit(store)),
    ],
    child: const PocketLedgerApp(),
  ));}

class PocketLedgerApp extends StatelessWidget {
  const PocketLedgerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PocketLedger',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.system,
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ModelCubit, ModelState>(
      builder: (context, state) {
                final Widget child = switch (state) {
          ModelChecking() => const _Splash(key: ValueKey('splash')),
          // Same key for both: switching engines in Settings keeps the shell
          // (and the current tab) alive.
          ModelReady() || ModelCloudReady() =>
            const AppShell(key: ValueKey('shell')),
          _ => SetupScreen(key: const ValueKey('setup'), state: state),
        };
        return AnimatedSwitcher(duration: 500.ms, child: child);
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Image.asset(
          'assets/logos/logo.png', // Update filename if yours differs
          width: 140,
          height: 140,
          fit: BoxFit.contain,
        )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .scale(
              begin: const Offset(0.9, 0.9),
              end: const Offset(1.1, 1.1),
              duration: 800.ms,
              curve: Curves.easeInOut,
            ),
      ),
    );
  }
}
