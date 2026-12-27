import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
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
    final texts = context.texts;
    final entries = timelineOf(incident, now);
    final next = nextProof(incident, now);
    return Column(
      children: [
        for (final (i, entry) in entries.indexed)
          _TimelineRow(
            icon: _icon(entry),
            tone: stateTone(entry.state),
            title: _title(texts, entry),
            details: [
              timeText(context, entry.at, now),
              ..._notes(texts, entry),
            ],
            line: i < entries.length - 1
                ? _Line.solid
                : next == null
                ? _Line.none
                : _Line.dashed,
          ),
        if (next != null)
          _TimelineRow(
            icon: RescueIcons.notYet,
            tone: null,
            title: missingText(texts, next),
            details: const [],
            line: _Line.none,
          ),
      ],
    );
  }

  bool _isCorrection(TimelineEntry entry) =>
      entry.update?.kind == IncidentUpdateKind.corrected;

  IconData _icon(TimelineEntry entry) =>
      _isCorrection(entry) ? RescueIcons.edit : stateIcon(entry.state);

  String _title(RescueLocalizations texts, TimelineEntry entry) =>
      switch (entry.state) {
        ReceiptState.draft => texts.timelineBegan,
        _ when _isCorrection(entry) => texts.timelineCorrected,
        final state => stateText(texts, state, phoneCount: entry.phoneCount),
      };

  List<String> _notes(RescueLocalizations texts, TimelineEntry entry) {
    final update = entry.update;
    return [
      if (entry.refusalReason case final reason?) refusalText(texts, reason),
      if (entry.failure case final failure?) failureText(texts, failure),
      if (update != null) ...[
        if (update.cancellationReason case final reason?)
          texts.timelineReason(
            cancellationText(texts, reason, isSos: incident.isSos),
          ),
        if (update.changedFields.isNotEmpty)
          texts.timelineChanged(
            [
              for (final field in update.changedFields) fieldText(texts, field),
            ].join(', '),
          ),
        _wayOf(texts, update),
      ],
    ];
  }

  /// A correction or cancellation travels by itself, so it can be behind.
  String _wayOf(RescueLocalizations texts, IncidentUpdate update) {
    final isCancellation = update.kind == IncidentUpdateKind.cancelled;
    final state = update.stateAt(now);
    final way = stateText(texts, state, phoneCount: update.carrierCount);
    return switch (state) {
      ReceiptState.queued when isCancellation => texts.cancellationQueued,
      ReceiptState.queued => texts.correctionQueued,
      ReceiptState.cancelled when isCancellation => texts.cancellationNotNeeded,
      ReceiptState.cancelled => texts.correctionNotNeeded,
      _ when isCancellation => texts.cancellationState(way),
      _ => texts.correctionState(way),
    };
  }
}

enum _Line { solid, dashed, none }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.icon,
    required this.tone,
    required this.title,
    required this.details,
    required this.line,
  });

  final IconData icon;

  /// Null for something that has not happened.
  final RescueTone? tone;
  final String title;
  final List<String> details;
  final _Line line;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = this.tone;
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
                    color: tone?.ground(colors),
                    border: Border.all(
                      color: colors.outline,
                      width: RescueRule.part,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: tone?.onGround(colors), size: 20),
                ),
                if (line != _Line.none)
                  Expanded(
                    child: CustomPaint(
                      size: const Size(3, double.infinity),
                      painter: _LinePainter(
                        color: colors.outline,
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
