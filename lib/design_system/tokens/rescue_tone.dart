import 'package:material_ui/material_ui.dart';

import 'rescue_colors.dart';

enum RescueTone {
  // How serious it is.
  critical,
  warning,
  safe,
  info,
  exercise,

  // What happened. Only for the ground of a sign with its picture.
  medical,
  fire,
  flood,
  collapse,
  violence,
  missing,
  road,
  power;

  /// The colour that people know an emergency by, from its code in a report.
  static RescueTone forIncident(String? type) => switch (type) {
    'medical' => medical,
    'fire' => fire,
    'flood' => flood,
    'buildingCollapse' => collapse,
    'violence' => violence,
    'missingOrTrapped' => missing,
    'road' => road,
    'powerOrGas' => power,
    _ => info,
  };
}

/// A tone is a ground with something readable on it. It never colours text,
/// because yellow cannot be read on paper and red not at night.
extension RescueToneColors on RescueTone {
  Color ground(ColorScheme colors) => switch (this) {
    RescueTone.critical => RescueColors.red,
    RescueTone.warning || RescueTone.power => RescueColors.yellow,
    RescueTone.safe => RescueColors.green,
    RescueTone.exercise => RescueColors.blue,
    RescueTone.info => colors.secondaryContainer,
    RescueTone.medical => RescueColors.medical,
    RescueTone.fire => RescueColors.fire,
    RescueTone.flood => RescueColors.flood,
    RescueTone.collapse => RescueColors.collapse,
    RescueTone.violence => RescueColors.violence,
    RescueTone.missing => RescueColors.missing,
    RescueTone.road => RescueColors.road,
  };

  Color onGround(ColorScheme colors) => switch (this) {
    RescueTone.warning || RescueTone.power => RescueColors.ink,
    RescueTone.info => colors.onSecondaryContainer,
    _ => RescueColors.paper,
  };
}
