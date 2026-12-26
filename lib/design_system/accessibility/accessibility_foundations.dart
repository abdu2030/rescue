import 'package:material_ui/material_ui.dart';

class AccessibilityTouchTarget extends StatelessWidget {
  const AccessibilityTouchTarget({
    super.key,
    required this.child,
    this.minSize = 48,
  });

  final Widget child;
  final double minSize;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
      child: child,
    );
  }
}

class ScreenReaderOnly extends StatelessWidget {
  const ScreenReaderOnly(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      child: const SizedBox.shrink(),
    );
  }
}
