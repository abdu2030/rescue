import 'package:material_ui/material_ui.dart';

import 'rescue_colors.dart';

enum RescueTone { critical, warning, safe, info, exercise }

/// A tone is a ground with something readable on it. It never colours text,
/// because yellow cannot be read on paper and red not at night.
extension RescueToneColors on RescueTone {
  Color ground(ColorScheme colors) => switch (this) {
    RescueTone.critical => RescueColors.red,
    RescueTone.warning => RescueColors.yellow,
    RescueTone.safe => RescueColors.green,
    RescueTone.exercise => RescueColors.blue,
    RescueTone.info => colors.surfaceContainerHighest,
  };

  Color onGround(ColorScheme colors) => switch (this) {
    RescueTone.warning => RescueColors.ink,
    RescueTone.info => colors.onSurface,
    RescueTone.critical ||
    RescueTone.safe ||
    RescueTone.exercise => RescueColors.paper,
  };
}
