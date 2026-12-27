import 'package:material_ui/material_ui.dart';

/// Distances, in steps of 4.
abstract final class RescueSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;

  /// The edge of the screen.
  static const edge = 16.0;
  static const l = 24.0;
}

/// Lines keep parts apart. There are no shadows.
abstract final class RescueRule {
  static const part = 1.0;
  static const row = 1.0;

  /// The frame of a button or field.
  static const frame = 1.5;
}

/// Signs and things that can be pressed have round corners, bands have none.
abstract final class RescueCorner {
  static const pressable = BorderRadius.all(Radius.circular(10));

  /// For the SOS field and for what opens above a page.
  static const large = Radius.circular(18);
}
