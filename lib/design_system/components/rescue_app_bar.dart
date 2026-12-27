import 'package:material_ui/material_ui.dart';

/// Long titles continue on a second line instead of being cut off.
class RescueAppBar extends AppBar {
  RescueAppBar(String title, {super.key, super.actions})
    : super(title: Text(title, maxLines: 2, softWrap: true));
}
