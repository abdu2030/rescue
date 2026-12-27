import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_tone.dart';

/// A solid sign, black on a calm screen. A colour says how serious the words
/// next to it are.
class ToneSign extends StatelessWidget {
  const ToneSign({
    super.key,
    required this.icon,
    required this.tone,
    this.extent = size,
  });

  static const size = 48.0;

  /// For the one thing that a whole page is about.
  static const largeSize = 56.0;

  final IconData icon;
  final RescueTone tone;
  final double extent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: extent,
      height: extent,
      color: tone.ground(colors),
      child: Icon(icon, color: tone.onGround(colors), size: extent * 0.6),
    );
  }
}
