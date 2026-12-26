import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens/rescue_colors.dart';

class RescueTheme {
  const RescueTheme._();

  static ThemeData light() => _base(
    Brightness.light,
    RescueColors.background,
    RescueColors.surface,
    RescueColors.text,
    RescueColors.border,
  );

  static ThemeData night() => _base(
    Brightness.dark,
    RescueColors.night,
    RescueColors.nightSurface,
    Colors.white,
    const Color(0xFF324452),
  );

  static ThemeData highContrast() => _base(
    Brightness.light,
    Colors.white,
    Colors.white,
    Colors.black,
    Colors.black,
  );

  static ThemeData _base(
    Brightness brightness,
    Color background,
    Color surface,
    Color text,
    Color outline,
  ) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: RescueColors.navy,
      brightness: brightness,
      primary: RescueColors.navy,
      secondary: RescueColors.blue,
      error: RescueColors.critical,
      surface: surface,
      outline: outline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Noto Sans',
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: background,
      dividerColor: outline,
      focusColor: RescueColors.blue.withAlpha(46),
      highlightColor: RescueColors.warning.withAlpha(24),
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: text,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
        titleLarge: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: TextStyle(
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: text, fontSize: 16, height: 1.45),
        bodyMedium: TextStyle(color: text, fontSize: 14, height: 1.4),
        labelLarge: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          side: BorderSide(color: outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: RescueColors.blue, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: RescueColors.blue.withAlpha(28),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: RescueColors.blue,
        selectionColor: Color(0x3327627E),
        selectionHandleColor: RescueColors.blue,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        showDuration: const Duration(seconds: 4),
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: TextStyle(color: colorScheme.onInverseSurface),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
