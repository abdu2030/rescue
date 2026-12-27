import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'words_fit.dart';

/// Two or three buttons next to each other. They stand below each other with
/// large text, and when a word would break.
class SideBySide extends StatelessWidget {
  const SideBySide({super.key, required this.words, required this.children});

  /// What is written on the buttons.
  final List<String> words;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = children.length;
      final forWords =
          (constraints.maxWidth - (count - 1) * RescueSpace.s) / count -
          2 * RescueSpace.edge -
          2 * RescueRule.frame;
      final style = Theme.of(context).textTheme.labelLarge;
      if (isLargeText(context) || !wordsFit(context, words, forWords, style)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.s,
          children: children,
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.s,
          children: [for (final child in children) Expanded(child: child)],
        ),
      );
    },
  );
}
