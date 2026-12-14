import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Fonts are bundled in assets/fonts (OFL): the app never downloads fonts, so it is fully offline.
abstract final class AppFonts {
  static const ui = 'Tajawal'; // interface
  static const display = 'Amiri'; // headings, welcome, Quranic references
}

abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.emerald,
      onPrimary: AppColors.ivory,
      primaryContainer: AppColors.beige,
      onPrimaryContainer: AppColors.deepGreen,
      secondary: AppColors.gold,
      onSecondary: AppColors.deepGreen,
      secondaryContainer: Color(0xFFF1E3C0),
      onSecondaryContainer: AppColors.deepGreen,
      error: AppColors.danger,
      onError: Colors.white,
      surface: AppColors.ivory,
      onSurface: AppColors.ink,
      surfaceContainerHighest: AppColors.beige,
      onSurfaceVariant: AppColors.muted,
      outline: Color(0xFFB9AE95),
      outlineVariant: Color(0xFFD9CFB8),
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppFonts.ui,
      scaffoldBackgroundColor: AppColors.ivory,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.emerald,
          foregroundColor: AppColors.ivory,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontFamily: AppFonts.ui, fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.card,
        indicatorColor: AppColors.beige,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: AppFonts.ui,
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: states.contains(WidgetState.selected) ? AppColors.emerald : AppColors.muted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? AppColors.emerald : AppColors.muted,
            )),
      ),
      dividerColor: AppColors.beige,
    );
  }

  /// Input style used by every form field (set per field, so no dependency on theme-class renames).
  static InputDecoration input(String label, {String? hint, String? helper, Widget? suffixIcon}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.card,
      border: border(const Color(0xFFD9CFB8)),
      enabledBorder: border(const Color(0xFFD9CFB8)),
      focusedBorder: border(AppColors.emerald, 2),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 2),
    );
  }
}

/// Text styles that go beyond the Material scale.
abstract final class AppText {
  /// Headings and the welcome line: Amiri (calligraphic naskh) reads as "Quranic" without clutter.
  static const welcome = TextStyle(
      fontFamily: AppFonts.display, fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.ivory, height: 1.5);
  static const pageTitle = TextStyle(
      fontFamily: AppFonts.display, fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.emerald, height: 1.4);
  static const sectionTitle = TextStyle(
      fontFamily: AppFonts.ui, fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.emerald);

  /// For displaying ayahs / surah names (generous line height for tashkeel).
  static const quranic = TextStyle(
      fontFamily: AppFonts.display, fontSize: 22, fontWeight: FontWeight.w400, color: AppColors.ink, height: 2.0);

  static const statNumber =
      TextStyle(fontFamily: AppFonts.ui, fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.emerald, height: 1.1);
  static const statLabel =
      TextStyle(fontFamily: AppFonts.ui, fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.muted, height: 1.3);
}
