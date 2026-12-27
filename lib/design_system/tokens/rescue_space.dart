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

/// Lines keep parts apart. There are no shadows and no tinted boxes.
abstract final class RescueRule {
  static const part = 2.0;
  static const row = 1.0;
}

/// Things that can be pressed have slightly round corners, bands have none.
abstract final class RescueCorner {
  static const pressable = BorderRadius.all(Radius.circular(4));
}
