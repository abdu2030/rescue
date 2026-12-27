import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/design_system/tokens/rescue_colors.dart';
import 'package:rescue/design_system/tokens/rescue_tone.dart';

void main() {
  double contrast(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    return (max(first, second) + 0.05) / (min(first, second) + 0.05);
  }

  final whatHappened = {
    for (final type in IncidentType.values)
      if (type != IncidentType.other) RescueTone.forIncident(type.name),
  };

  test('each kind of emergency has its own colour, and none is red', () {
    expect(whatHappened, hasLength(IncidentType.values.length - 1));
    final colors = RescueTheme.light().colorScheme;
    final grounds = {for (final tone in whatHappened) tone.ground(colors)};
    expect(grounds, hasLength(whatHappened.length));
    expect(grounds, isNot(contains(RescueColors.red)));
    expect(RescueTone.forIncident(null), RescueTone.info);
    expect(RescueTone.forIncident('from a newer app'), RescueTone.info);
  });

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
        'button with a frame': (colors.primary, colors.surface),
        'chosen place': (colors.onPrimaryContainer, colors.primaryContainer),
        'quiet key': (colors.onSurface, colors.secondaryContainer),
        'status line': (RescueColors.paper, RescueColors.deep),
        'status line at night': (RescueColors.paper, RescueColors.nightDeep),
        'problem on the status line': (RescueColors.yellow, RescueColors.deep),
        'SOS': (RescueColors.paper, RescueColors.red),
        'SOS while held': (RescueColors.paper, RescueColors.redHeld),
        for (final tone in RescueTone.values)
          if (!whatHappened.contains(tone))
            tone.name: (tone.onGround(colors), tone.ground(colors)),
      };
      for (final MapEntry(:key, value: (a, b)) in pairs.entries) {
        expect(contrast(a, b), greaterThanOrEqualTo(7), reason: key);
      }
    });

    // Pictures, never text. Their word is next to them.
    test('what happened has a contrast of 4.5 to 1, $name', () {
      final colors = theme.colorScheme;
      for (final tone in whatHappened) {
        expect(
          contrast(tone.onGround(colors), tone.ground(colors)),
          greaterThanOrEqualTo(4.5),
          reason: tone.name,
        );
      }
    });
  }
}
