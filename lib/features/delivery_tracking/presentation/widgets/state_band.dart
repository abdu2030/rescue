import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../core/protocol/sender_quota.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/entities/tracked_incident.dart';
import '../delivery_texts.dart';

/// How far an SOS or report has come, and what that does and does not mean.
class StateBand extends StatelessWidget {
  const StateBand({super.key, required this.incident, required this.now});

  final TrackedIncident incident;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final state = incident.stateAt(now);
    return InfoBand(
      icon: stateIcon(state),
      title: currentStateText(context.texts, incident, now),
      body: _note(context, state),
      tone: stateTone(state),
      isLive: true,
    );
  }

  String _note(BuildContext context, ReceiptState state) {
    final texts = context.texts;
    if (state == ReceiptState.cancelled) {
      final cancellation = incident.cancellation!;
      return switch (cancellation.stateAt(now)) {
        ReceiptState.queued => texts.reportCancellationWaits,
        final way => texts.cancellationState(
          stateText(texts, way, phoneCount: cancellation.carrierCount),
        ),
      };
    }
    if (state == ReceiptState.rejected) {
      for (final receipt in incident.updates.first.receipts) {
        if (receipt.reason case final reason?) {
          return refusalText(texts, reason);
        }
      }
    }
    final travel = ReportTravel.of(context);
    return [
      stateNote(texts, state, travel),
      if (incident.waitsUntil case final time?
          when time.isAfter(now) &&
              state == ReceiptState.queued &&
              travel.works)
        texts.reportWaitsTurn(
          SenderQuota.reportsPerDay,
          clockText(context, time, now),
        ),
      if (incident.isCorrectionBehind(now)) texts.reportCorrectionBehind,
    ].join(' ');
  }
}
