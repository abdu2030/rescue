import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_type.dart';

/// The one question or answer of a screen.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: RescueType.maxScaleOfLargeText,
      child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
    ),
  );
}
