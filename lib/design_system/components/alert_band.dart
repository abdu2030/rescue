import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import '../tokens/rescue_type.dart';

/// The top of an alert, from edge to edge.
class AlertBand extends StatelessWidget {
  const AlertBand({
    super.key,
    required this.mark,
    required this.title,
    required this.note,
    required this.tone,
    this.hasStripes = false,
  });

  /// Who it is from, and if that was checked.
  final String mark;
  final String title;

  /// Where, and until when.
  final String note;
  final RescueTone tone;

  /// The stripes of a danger sign. Only for a proven danger to life.
  final bool hasStripes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = tone.onGround(colors);
    return ColoredBox(
      color: tone.ground(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasStripes)
            const SizedBox(
              height: 28,
              child: CustomPaint(painter: _StripesPainter()),
            ),
          Padding(
            padding: const EdgeInsets.all(RescueSpace.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: RescueSpace.xs,
              children: [
                Text(mark, style: text.titleSmall?.copyWith(color: color)),
                Semantics(
                  header: true,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: RescueType.maxScaleOfLargeText,
                    child: Text(
                      title,
                      style: text.displaySmall?.copyWith(color: color),
                    ),
                  ),
                ),
                Text(note, style: text.titleSmall?.copyWith(color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StripesPainter extends CustomPainter {
  const _StripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(RescueColors.yellow, BlendMode.src);
    final ink = Paint()..color = RescueColors.ink;
    const width = 20.0;
    for (var x = -size.height; x < size.width; x += 2 * width) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + size.height, 0)
          ..lineTo(x + size.height + width, 0)
          ..lineTo(x + width, size.height)
          ..close(),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => false;
}
