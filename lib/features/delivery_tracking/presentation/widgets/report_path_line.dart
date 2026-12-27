import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/relay_line.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/report_path.dart';
import '../delivery_texts.dart';

/// The way of a report, from signed receipts only.
class ReportPathLine extends StatelessWidget {
  const ReportPathLine({super.key, required this.incident, required this.now});

  final TrackedIncident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RelayLine([
      for (final step in reportPathOf(incident, now))
        RelayStep(
          title: stopText(texts, step),
          details: [
            stepText(texts, step),
            if (step.refusalReason case final reason?)
              refusalText(texts, reason),
            if (step.failure case final failure?) failureText(texts, failure),
          ],
          time: switch (step.at) {
            final at? => timeText(context, at, now),
            null => null,
          },
          isProven: step.proof != null,
        ),
    ]);
  }
}

/// What the person changed, and how far each change came.
class ReportEventRows extends StatelessWidget {
  const ReportEventRows({
    super.key,
    required this.incident,
    required this.events,
    required this.now,
  });

  final TrackedIncident incident;
  final List<ReportEvent> events;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return SignRows(
      children: [
        for (final event in events)
          SignRow(
            icon: switch (event.kind) {
              ReportEventKind.begun => RescueIcons.write,
              ReportEventKind.added => RescueIcons.more,
              ReportEventKind.corrected => RescueIcons.edit,
              ReportEventKind.cancelled => stateIcon(ReceiptState.cancelled),
              ReportEventKind.expired => stateIcon(ReceiptState.expired),
            },
            tone: event.kind == ReportEventKind.expired
                ? stateTone(ReceiptState.expired)
                : RescueTone.info,
            title: switch (event.kind) {
              ReportEventKind.begun => texts.timelineBegan,
              ReportEventKind.added => texts.timelineAdded,
              ReportEventKind.corrected => texts.timelineCorrected,
              ReportEventKind.cancelled => texts.stateCancelled,
              ReportEventKind.expired => texts.stateExpired,
            },
            details: [
              if (event.update case final update?)
                ..._details(texts, event, update),
            ],
            note: timeText(context, event.at, now),
          ),
      ],
    );
  }

  List<String> _details(
    RescueLocalizations texts,
    ReportEvent event,
    IncidentUpdate update,
  ) => [
    if (update.cancellationReason case final reason?)
      texts.timelineReason(
        cancellationText(texts, reason, isSos: incident.isSos),
      ),
    if (event.changedFields.isNotEmpty)
      (event.kind == ReportEventKind.added
          ? texts.timelineAddedFields
          : texts.timelineChanged)(
        [
          for (final field in event.changedFields) fieldText(texts, field),
        ].join(', '),
      ),
    _wayOf(texts, update),
  ];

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
