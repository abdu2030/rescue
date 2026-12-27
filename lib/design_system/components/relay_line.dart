import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';

/// One stop on the way from hand to hand.
class RelayStep {
  const RelayStep({
    required this.title,
    required this.details,
    this.time,
    required this.isProven,
  });

  final String title;
  final List<String> details;
  final String? time;

  /// False for a stop that has not been reached yet.
  final bool isProven;
}

/// The way from hand to hand. A solid line leads to what is proven, a dashed
/// line to what has not happened yet. The words of each step say the same.
class RelayLine extends StatelessWidget {
  const RelayLine(this.steps, {super.key});

  final List<RelayStep> steps;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, step) in steps.indexed)
        _Step(step, next: i + 1 < steps.length ? steps[i + 1] : null),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step(this.step, {required this.next});

  final RelayStep step;
  final RelayStep? next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = step.isProven ? colors.onSurface : colors.onSurfaceVariant;
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 13;
    final time = switch (step.time) {
      final time? => Text(time, style: theme.textTheme.titleSmall),
      null => null,
    };
    return MergeSemantics(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.m,
          children: [
            CustomPaint(
              size: const Size(_StepPainter.diameter, 0),
              painter: _StepPainter(
                proven: colors.onSurface,
                open: colors.onSurfaceVariant,
                isProven: step.isProven,
                isNextProven: next?.isProven,
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: next == null ? 0 : RescueSpace.edge,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: color,
                      ),
                    ),
                    for (final detail in step.details)
                      Text(detail, style: TextStyle(color: color)),
                    // Next to large words there is no room for it.
                    if (isLarge) ?time,
                  ],
                ),
              ),
            ),
            if (!isLarge && time != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: time,
              ),
          ],
        ),
      ),
    );
  }
}

class _StepPainter extends CustomPainter {
  const _StepPainter({
    required this.proven,
    required this.open,
    required this.isProven,
    required this.isNextProven,
  });

  static const diameter = 20.0;

  /// The middle of the first line of text.
  static const _centre = Offset(diameter / 2, 12);

  final Color proven;
  final Color open;
  final bool isProven;

  /// Null for the last step.
  final bool? isNextProven;

  @override
  void paint(Canvas canvas, Size size) {
    if (isNextProven case final isNextProven?) {
      final line = Paint()
        ..color = isNextProven ? proven : open
        ..strokeWidth = isNextProven ? 5 : 3;
      final top = _centre.dy + diameter / 2;
      // Reaches the sign of the next step.
      final bottom = size.height + _centre.dy - diameter / 2;
      final length = isNextProven ? bottom - top : 5.0;
      for (var y = top; y < bottom; y += length + 4) {
        canvas.drawLine(
          Offset(_centre.dx, y),
          Offset(_centre.dx, (y + length).clamp(top, bottom)),
          line,
        );
      }
    }
    canvas.drawCircle(
      _centre,
      isProven ? diameter / 2 : diameter / 2 - 1.5,
      Paint()
        ..color = isProven ? proven : open
        ..strokeWidth = 3
        ..style = isProven ? PaintingStyle.fill : PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_StepPainter old) =>
      proven != old.proven ||
      open != old.open ||
      isProven != old.isProven ||
      isNextProven != old.isNextProven;
}
