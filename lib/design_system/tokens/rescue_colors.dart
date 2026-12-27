import 'package:material_ui/material_ui.dart';

/// The colours of safety signs. A calm screen is black and white, so a colour
/// always means something.
abstract final class RescueColors {
  static const ink = Color(0xFF14181B);
  static const paper = Color(0xFFFFFFFF);

  /// The ground of maps and notes.
  static const field = Color(0xFFE9ECE8);

  /// A second line of text, and what has not happened yet. Only on [paper],
  /// because on [field] it is too weak.
  static const quiet = Color(0xFF4C555B);

  /// The thin line between two rows.
  static const hairline = Color(0xFFC3C9C4);

  /// SOS and danger to life. Nothing else.
  static const red = Color(0xFFAC0F18);

  /// [red] under a finger. Darker, because a paler red looks switched off.
  static const redHeld = Color(0xFF7E1219);

  /// Warning and hazard. Only as a ground under [ink], never as text.
  static const yellow = Color(0xFFFFC800);

  /// A safe place, or something that is proven.
  static const green = Color(0xFF00633A);

  /// The exercise band and the person's own position.
  static const blue = Color(0xFF004F8F);

  static const night = Color(0xFF0B0E10);
  static const nightField = Color(0xFF1A2024);
  static const nightText = Color(0xFFF2F4F1);
  static const nightQuiet = Color(0xFFA9B3B8);
  static const nightHairline = Color(0xFF39434A);
}
