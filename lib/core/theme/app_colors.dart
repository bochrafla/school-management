import 'package:flutter/material.dart';

/// School palette. Gold on ivory has low contrast (about 2:1): use [gold] on the dark greens and for
/// decoration only; use [goldDeep] for icons/outlines on light surfaces and [emerald]/[ink] for text.
abstract final class AppColors {
  static const emerald = Color(0xFF123D2D);
  static const deepGreen = Color(0xFF0B2B20);
  static const gold = Color(0xFFD4AF62);
  static const ivory = Color(0xFFF8F4E9);
  static const beige = Color(0xFFEDE4D2);

  static const goldDeep = Color(0xFF8A6A22); // gold darkened for light backgrounds
  static const ink = Color(0xFF1B2A24); // body text
  static const muted = Color(0xFF5B685F); // secondary text (>= 4.5:1 on ivory)
  static const card = Color(0xFFFFFCF5); // slightly lighter than ivory
  static const success = Color(0xFF2E7D5B);
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFB3261E);
}
