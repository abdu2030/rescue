import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';

/// A picture on its ground. The colour says what happened, or how serious the
/// words next to it are. Without either it is light and quiet.
class ToneSign extends StatelessWidget {
  const ToneSign({
    super.key,
    required this.icon,
    required this.tone,
    this.extent = size,
  }) : _isRound = false;

  /// How far something came, as a small mark in front of the words that say it.
  /// It is round, so that nobody takes it for what happened.
  const ToneSign.mark({super.key, required this.icon, required this.tone})
    : extent = 20,
      _isRound = true;

  static const size = 48.0;

  /// For the one thing that a whole page is about.
  static const largeSize = 56.0;

  final IconData icon;
  final RescueTone tone;
  final double extent;
  final bool _isRound;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // A mark belongs to a line of text, so it is as large as its letters.
    final extent = _isRound
        ? MediaQuery.textScalerOf(context).scale(this.extent)
        : this.extent;
    return Container(
      width: extent,
      height: extent,
      decoration: BoxDecoration(
        color: tone.ground(colors),
        shape: _isRound ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: _isRound ? null : RescueCorner.pressable,
      ),
      child: Icon(icon, color: tone.onGround(colors), size: extent * 0.6),
    );
  }
}
