import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

abstract final class Palette {
  static const bg = Color(0xFF070A12);
  static const text = Color(0xFFF4F6FB);
  static const textDim = Color(0xFF9AA4BF);

  static const teal = Color(0xFF2DE2C4);
  static const violet = Color(0xFF7C5CFF);
  static const pink = Color(0xFFFF5FA2);

  static const glassFill = Color(0x14FFFFFF);
  static const glassBorder = Color(0x1FFFFFFF);

  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, violet],
  );
}

/// Makes digits equal width so animated numbers don't jitter.
const tabularFigures = [FontFeature.tabularFigures()];