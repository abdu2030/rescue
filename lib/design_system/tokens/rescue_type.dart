import 'package:material_ui/material_ui.dart';

/// Barlow, after road signs, with Noto Sans Ethiopic for Amharic and Tigrinya.
abstract final class RescueType {
  static const family = 'Barlow';
  static const fallback = ['Noto Sans Ethiopic'];

  /// How much text of 24 and more may grow. It is large already, and at 200 %
  /// its longer words would break.
  static const maxScaleOfLargeText = 1.5;

  static const _row = FontWeight.w700;

  /// - display: SOS, the title of an alert, a key figure
  /// - headline: the one question of a screen
  /// - title: names, choices and steps
  /// - body: everything else
  /// - small: labels only, never a warning
  static TextTheme theme({required Color text, required Color quiet}) {
    TextStyle style(
      double size, {
      FontWeight weight = FontWeight.w400,
      double height = 1.35,
      Color? color,
    }) => TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      // Flutter adds this to the text theme only. Without it, a line in a row,
      // button or dialog gets another height, which differs between systems.
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: 0,
      color: color ?? text,
    );

    return TextTheme(
      displayLarge: style(70, weight: _row, height: 1),
      displayMedium: style(56, weight: _row, height: 1),
      displaySmall: style(44, weight: _row, height: 1.05),
      headlineLarge: style(34, weight: _row, height: 1.1),
      headlineMedium: style(31, weight: _row, height: 1.15),
      headlineSmall: style(24, weight: _row, height: 1.15),
      titleLarge: style(20, weight: _row, height: 1.2),
      titleMedium: style(18, weight: _row, height: 1.25),
      titleSmall: style(16, weight: _row, height: 1.25),
      bodyLarge: style(16),
      bodyMedium: style(16),
      bodySmall: style(14, color: quiet),
      labelLarge: style(18, weight: _row, height: 1.2),
      labelMedium: style(14),
      labelSmall: style(14),
    );
  }
}
