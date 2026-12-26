import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/incident_timeline.dart';
import '../delivery_texts.dart';

/// The way of a report. A solid line leads to what is proven, a dashed line to
/// what has not happened yet.
class DeliveryStatusTimeline extends StatelessWidget {
  const DeliveryStatusTimeline({
    super.key,
    required this.incident,
    required this.now,
  });

  final TrackedIncident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final entries = timelineOf(incident, now);
    final next = nextProof(incident, now);
    return Column(
      children: [
        for (final (i, entry) in entries.indexed)
          _TimelineRow(
            icon: _icon(entry),
            color: stateTone(entry.state).color,
            title: _title(entry),
            details: [timeText(context, entry.at, now), ..._notes(entry)],
            line: i < entries.length - 1
                ? _Line.solid
                : next == null
                ? _Line.none
                : _Line.dashed,
          ),
        if (next != null)
          _TimelineRow(
            icon: Icons.more_horiz_outlined,
            color: null,
            title: missingText(next),
            details: const [],
            line: _Line.none,
          ),
      ],
    );
  }

  bool _isCorrection(TimelineEntry entry) =>
      entry.update?.kind == IncidentUpdateKind.corrected;

  IconData _icon(TimelineEntry entry) =>
      _isCorrection(entry) ? Icons.edit_outlined : stateIcon(entry.state);

  String _title(TimelineEntry entry) => switch (entry.state) {
    ReceiptState.draft => 'You began to write it',
    _ when _isCorrection(entry) => 'You corrected it',
    final state => stateText(state, phoneCount: entry.phoneCount),
  };

  List<String> _notes(TimelineEntry entry) {
    final update = entry.update;
    return [
      if (entry.refusalReason case final reason?) refusalText(reason),
      if (entry.failure case final failure?) failureText(failure),
      if (update != null) ...[
        if (update.cancellationReason case final reason?)
          '${cancellationText(reason, isSos: incident.isSos)}.',
        if (update.changedFields.isNotEmpty)
          'Changed: ${update.changedFields.map(fieldText).join(', ')}.',
        _wayOf(update),
      ],
    ];
  }

  /// A correction or cancellation travels by itself, so it can be behind.
  String _wayOf(IncidentUpdate update) {
    final name = update.kind == IncidentUpdateKind.cancelled
        ? 'cancellation'
        : 'correction';
    return switch (update.stateAt(now)) {
      ReceiptState.queued => 'The $name has not been passed on yet.',
      ReceiptState.cancelled => 'The $name was not needed any more.',
      final state =>
        'The $name: ${stateText(state, phoneCount: update.carrierCount)}',
    };
  }
}

enum _Line { solid, dashed, none }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.details,
    required this.line,
  });

  final IconData icon;

  /// Null for something that has not happened.
  final Color? color;
  final String title;
  final List<String> details;
  final _Line line;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final color = this.color;
    return MergeSemantics(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color,
                    border: color == null ? Border.all(color: outline) : null,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: color == null ? null : Colors.white,
                    size: 20,
                  ),
                ),
                if (line != _Line.none)
                  Expanded(
                    child: CustomPaint(
                      size: const Size(3, double.infinity),
                      painter: _LinePainter(
                        color: line == _Line.solid
                            ? RescueTone.info.color
                            : outline,
                        isDashed: line == _Line.dashed,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    for (final detail in details) Text(detail),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({required this.color, required this.isDashed});

  final Color color;
  final bool isDashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width;
    final x = size.width / 2;
    if (!isDashed) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      return;
    }
    for (var y = 4.0; y + 5 <= size.height; y += 10) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      color != oldDelegate.color || isDashed != oldDelegate.isDashed;
}
