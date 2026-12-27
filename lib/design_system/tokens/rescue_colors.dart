import 'package:material_ui/material_ui.dart';

/// Deep blue is the colour of the app. Every other strong colour means
/// something: how serious it is, or what happened.
abstract final class RescueColors {
  static const ink = Color(0xFF14181B);
  static const paper = Color(0xFFFFFFFF);

  /// The bar at the top, buttons, and what is chosen.
  static const deep = Color(0xFF123A5C);

  /// The ground of a sign that has no meaning of its own, and of quiet keys.
  static const tint = Color(0xFFE1EAF1);

  /// Behind the place in the bar at the bottom where the person is.
  static const chosen = Color(0xFFCFE0EE);

  /// The ground of maps and notes.
  static const field = Color(0xFFE9ECE8);

  /// A second line of text, and what has not happened yet. Only on [paper],
  /// because on [field] it is too weak.
  static const quiet = Color(0xFF4C555B);

  /// The line between two parts, and the frame of what can be pressed.
  static const line = Color(0xFF6F7C84);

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

  // What happened, in the colour that people know it by. Red is only for SOS.
  static const fire = Color(0xFFCC4A0A);
  static const flood = Color(0xFF1767B5);

  /// First aid. Not a red cross, because that emblem is protected by law.
  static const medical = Color(0xFF00796B);
  static const collapse = Color(0xFF7A4E2D);
  static const violence = Color(0xFF6D3FA8);
  static const missing = Color(0xFFA3256B);
  static const road = Color(0xFF4A5B66);

  static const night = Color(0xFF0B0E10);

  /// The bar at the top at night.
  static const nightDeep = Color(0xFF1B2B38);

  /// Buttons at night. White ones would glare.
  static const nightAccent = Color(0xFFB9D6EC);
  static const nightTint = Color(0xFF24333F);
  static const nightLine = Color(0xFF8895A0);
  static const nightField = Color(0xFF1A2024);
  static const nightText = Color(0xFFF2F4F1);
  static const nightQuiet = Color(0xFFA9B3B8);
  static const nightHairline = Color(0xFF39434A);
}
