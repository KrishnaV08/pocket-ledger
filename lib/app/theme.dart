import 'package:flutter/material.dart';

import 'palette.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.violet,
    brightness: Brightness.dark,
  ).copyWith(surface: Palette.bg, primary: Palette.teal);

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: Brightness.dark,
  );

  return base.copyWith(
    scaffoldBackgroundColor: Palette.bg,
    textTheme: base.textTheme
        .apply(bodyColor: Palette.text, displayColor: Palette.text),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1B2233),
      contentTextStyle: const TextStyle(color: Palette.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}