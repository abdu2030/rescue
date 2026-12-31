import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens/rescue_colors.dart';
import '../../design_system/tokens/rescue_space.dart';
import '../../design_system/tokens/rescue_type.dart';

/// Both themes have a contrast of at least 7 to 1 for text, so there is no
/// separate one for high contrast.
abstract final class RescueTheme {
  static ThemeData light() => _theme(
    const ColorScheme.light(
      primary: RescueColors.deep,
      onPrimary: RescueColors.paper,
      primaryContainer: RescueColors.chosen,
      onPrimaryContainer: RescueColors.deep,
      secondary: RescueColors.deep,
      onSecondary: RescueColors.paper,
      secondaryContainer: RescueColors.tint,
      onSecondaryContainer: RescueColors.deep,
      error: RescueColors.red,
      onError: RescueColors.paper,
      surface: RescueColors.paper,
      onSurface: RescueColors.ink,
      onSurfaceVariant: RescueColors.quiet,
      surfaceContainerHighest: RescueColors.field,
      outline: RescueColors.line,
      outlineVariant: RescueColors.hairline,
      inverseSurface: RescueColors.ink,
      onInverseSurface: RescueColors.paper,
    ),
  );

  static ThemeData night() => _theme(
    const ColorScheme.dark(
      primary: RescueColors.nightAccent,
      onPrimary: RescueColors.night,
      primaryContainer: RescueColors.nightTint,
      onPrimaryContainer: RescueColors.nightAccent,
      secondary: RescueColors.nightAccent,
      onSecondary: RescueColors.night,
      secondaryContainer: RescueColors.nightTint,
      onSecondaryContainer: RescueColors.nightAccent,
      // Red cannot be read on the night ground.
      error: RescueColors.nightText,
      onError: RescueColors.night,
      surface: RescueColors.night,
      onSurface: RescueColors.nightText,
      onSurfaceVariant: RescueColors.nightQuiet,
      surfaceContainerHighest: RescueColors.nightField,
      outline: RescueColors.nightLine,
      outlineVariant: RescueColors.nightHairline,
      inverseSurface: RescueColors.nightText,
      onInverseSurface: RescueColors.night,
    ),
  );

  static ThemeData _theme(ColorScheme colors) {
    final text = RescueType.theme(
      text: colors.onSurface,
      quiet: colors.onSurfaceVariant,
    );
    const pressable = RoundedRectangleBorder(
      borderRadius: RescueCorner.pressable,
    );
    const button = EdgeInsets.symmetric(
      horizontal: RescueSpace.edge,
      vertical: RescueSpace.m,
    );
    OutlineInputBorder field(double width) => OutlineInputBorder(
      borderRadius: RescueCorner.pressable,
      borderSide: BorderSide(color: colors.outline, width: width),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: RescueType.family,
      fontFamilyFallback: RescueType.fallback,
      textTheme: text,
      scaffoldBackgroundColor: colors.surface,
      shadowColor: Colors.transparent,
      dividerColor: colors.outlineVariant,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // Room for two lines, also with large text.
        toolbarHeight: 64,
        titleTextStyle: text.titleLarge?.copyWith(height: 1.15),
        shape: Border(
          bottom: BorderSide(
            color: colors.outlineVariant,
            width: RescueRule.part,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 56),
          padding: button,
          textStyle: text.labelLarge,
          shape: pressable,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(48, 56),
          padding: button,
          textStyle: text.labelLarge,
          side: BorderSide(color: colors.outline, width: RescueRule.frame),
          shape: pressable,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
          shape: pressable,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        helperStyle: text.bodySmall,
        helperMaxLines: 10,
        hintMaxLines: 4,
        counterStyle: text.bodySmall,
        border: field(RescueRule.row),
        enabledBorder: field(RescueRule.row),
        focusedBorder: field(RescueRule.frame + 1),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.onSurface,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.outlineVariant,
        valueIndicatorTextStyle: text.titleMedium?.copyWith(
          color: colors.onInverseSurface,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.outlineVariant,
        linearMinHeight: 6,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? text.labelMedium?.copyWith(fontWeight: FontWeight.w700)
              : text.labelMedium,
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: const BorderRadius.all(RescueCorner.large),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: const BorderRadius.vertical(top: RescueCorner.large),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(text.bodyMedium),
          shape: const WidgetStatePropertyAll(pressable),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        contentTextStyle: text.bodyLarge?.copyWith(
          color: colors.onInverseSurface,
        ),
        shape: pressable,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        showDuration: const Duration(seconds: 4),
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: RescueCorner.pressable,
        ),
        textStyle: text.bodySmall?.copyWith(color: colors.onInverseSurface),
      ),
    );
  }
}
