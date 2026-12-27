import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/design_system/tokens/rescue_colors.dart';
import 'package:rescue/design_system/tokens/rescue_tone.dart';

void main() {
  double contrast(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    return (max(first, second) + 0.05) / (min(first, second) + 0.05);
  }

  for (final (name, theme) in [
    ('light', RescueTheme.light()),
    ('night', RescueTheme.night()),
  ]) {
    test('every text has a contrast of 7 to 1, $name', () {
      final colors = theme.colorScheme;
      final pairs = {
        'text': (colors.onSurface, colors.surface),
        'text on a field': (colors.onSurface, colors.surfaceContainerHighest),
        // Not used on a field, where it has only 6.4 to 1 by day.
        'quiet text': (colors.onSurfaceVariant, colors.surface),
        'button': (colors.onPrimary, colors.primary),
        'problem': (colors.error, colors.surface),
        'message': (colors.onInverseSurface, colors.inverseSurface),
        'status line': (RescueColors.paper, RescueColors.ink),
        'status line at night': (RescueColors.paper, RescueColors.nightField),
        'problem on the status line': (RescueColors.yellow, RescueColors.ink),
        'SOS': (RescueColors.paper, RescueColors.red),
        'SOS while held': (RescueColors.paper, RescueColors.redHeld),
        for (final tone in RescueTone.values)
          tone.name: (tone.onGround(colors), tone.ground(colors)),
      };
      for (final MapEntry(:key, value: (a, b)) in pairs.entries) {
        expect(contrast(a, b), greaterThanOrEqualTo(7), reason: key);
      }
    });
  }
}
