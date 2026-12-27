import 'package:material_ui/material_ui.dart';

/// Long titles continue on a second line instead of being cut off.
class RescueAppBar extends AppBar {
  RescueAppBar(String title, {super.key, super.actions, String? semanticsLabel})
    : super(
        title: Text(
          title,
          maxLines: 2,
          softWrap: true,
          semanticsLabel: semanticsLabel,
        ),
      );
}

/// A word to press in the bar at the top. It leaves room for the title, and
/// grows only as far as the title does.
class AppBarAction extends StatelessWidget {
  const AppBarAction(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.widthOf(context) * 0.45,
      minHeight: 48,
    ),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.34,
      child: TextButton(
        onPressed: onPressed,
        child: Text(label, maxLines: 2, textAlign: TextAlign.center),
      ),
    ),
  );
}
