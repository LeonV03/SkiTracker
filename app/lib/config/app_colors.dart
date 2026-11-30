import 'package:flutter/widgets.dart';

/// Winter palette from docs/ONTWERP.md.
abstract final class AppColors {
  static const background = Color(0xFF0A1A2F);
  static const surface = Color(0xFF10263F);
  static const surface2 = Color(0xFF183552);
  static const border = Color(0xFF24466A);
  static const text = Color(0xFFEEF6FC);
  static const textSoft = Color(0xFFC3D6E6);
  static const textQuiet = Color(0xFF9FB8CF);
  static const accent = Color(0xFF7DD3FC);
  static const accentOnMap = Color(0xFF0284C7);
  static const map = Color(0xFFF4F8FB);
  static const hut = Color(0xFF7C4A1E);
  static const recording = Color(0xFFEF4444);
  static const good = Color(0xFF6EE7A0);
  static const goodBackground = Color(0xFF12351F);

  // Austrian piste standard.
  static const pisteBlue = Color(0xFF2563EB);
  static const pisteRed = Color(0xFFDC2626);
  static const pisteBlack = Color(0xFF111827);
}

/// `#RRGGBB` → [Color]; falls back to the accent for anything else.
Color colorFromHex(String hex) {
  final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return v == null || hex.length != 7 ? AppColors.accent : Color(0xFF000000 | v);
}
