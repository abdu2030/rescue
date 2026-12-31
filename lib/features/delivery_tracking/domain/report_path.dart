import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/receipt_state.dart';
import 'entities/tracked_incident.dart';

/// Everybody who can hold a report, in the order of the way.
enum ReportStop {
  thisPhone({ReceiptState.queued}),
  phonesNearby({ReceiptState.relayed}),
  phoneWithInternet({ReceiptState.uploaded}),
  coordinationCentre({ReceiptState.received}),
  coordinator({
    ReceiptState.acknowledged,
    ReceiptState.verified,
    ReceiptState.rejected,
  });

  const ReportStop(this.proofs);

  /// The states that prove that the report came this far.
  final Set<ReceiptState> proofs;
}

/// One stop, with its proof or without.
class ReportStep {
  const ReportStep(
    this.stop, {
    this.proof,
    this.at,
    this.phoneCount = 0,
    this.refusalReason,
    this.failure,
  });

  final ReportStop stop;

  /// Null until there is a proof on this phone.
  final ReceiptState? proof;

  /// When the proven thing, or the failed attempt, happened.
  final DateTime? at;
  final int phoneCount;
  final RefusalReason? refusalReason;

  /// Why the last attempt to get here did not work.
  final PassOnFailure? failure;
}

/// The way of the report: what is proven, then what can still happen.
///
/// Receipts can be lost, and a phone with internet needs no other phones. So a
/// stop without a proof is left out when a later one has a proof.
List<ReportStep> reportPathOf(TrackedIncident incident, DateTime now) {
  final report = incident.updates.first;
  final proven = [
    ReportStep(
      ReportStop.thisPhone,
      proof: ReceiptState.queued,
      at: report.savedAt,
    ),
    for (final stop in ReportStop.values.skip(1)) ?_proven(report, stop),
  ];
  final canContinue = switch (incident.stateAt(now)) {
    ReceiptState.cancelled ||
    ReceiptState.expired ||
    ReceiptState.rejected => false,
    _ => true,
  };
  if (!canContinue) return proven;

  final open = ReportStop.values.skip(proven.last.stop.index + 1);
  final failedAt = switch (report.failure) {
    _ when report.stateAt(now) != ReceiptState.failed => null,
    PassOnFailure.noAnswerOfServer ||
    PassOnFailure.refusedByServer => ReportStop.coordinationCentre,
    _ => open.firstOrNull,
  };
  return [
    ...proven,
    for (final stop in open)
      if (stop == failedAt)
        ReportStep(stop, at: report.failedAt, failure: report.failure)
      else
        ReportStep(stop),
  ];
}

ReportStep? _proven(IncidentUpdate report, ReportStop stop) {
  final receipts =
      [
        for (final receipt in report.receipts)
          if (stop.proofs.contains(receipt.state)) receipt,
      ]..sort(
        (a, b) => a
            .happenedAt(report.savedAt)
            .compareTo(b.happenedAt(report.savedAt)),
      );
  if (receipts.isEmpty) return null;
  // The first phone counts. Of a coordinator, the last word counts.
  final shown = stop == ReportStop.coordinator ? receipts.last : receipts.first;
  return ReportStep(
    stop,
    proof: shown.state,
    at: shown.happenedAt(report.savedAt),
    phoneCount: receipts.length,
    refusalReason: shown.reason,
  );
}

enum ReportEventKind { begun, added, corrected, cancelled, expired }

/// Something that happened to the report on this phone.
class ReportEvent {
  const ReportEvent(
    this.kind, {
    required this.at,
    this.update,
    this.changedFields = const {},
  });

  final ReportEventKind kind;
  final DateTime at;

  /// Set for an addition, a correction or a cancellation, which travels as its own message.
  final IncidentUpdate? update;
  final Set<IncidentField> changedFields;
}

/// What the person did, and when the report became too old. Oldest first.
List<ReportEvent> reportEventsOf(TrackedIncident incident, DateTime now) {
  final report = incident.updates.first;
  final events = [
    if (incident.startedAt case final startedAt?)
      ReportEvent(
        ReportEventKind.begun,
        at: startedAt.isAfter(report.savedAt) ? report.savedAt : startedAt,
      ),
    for (final update in incident.updates.skip(1))
      ReportEvent(
        switch (update.kind) {
          IncidentUpdateKind.cancelled => ReportEventKind.cancelled,
          IncidentUpdateKind.added => ReportEventKind.added,
          _ => ReportEventKind.corrected,
        },
        at: update.savedAt,
        update: update,
        changedFields: update.changedFields,
      ),
    if (report.stateAt(now) == ReceiptState.expired)
      ReportEvent(ReportEventKind.expired, at: report.expiresAt),
  ];

  // Dart's sort may swap events with the same time.
  final order = {for (final (i, event) in events.indexed) event: i};
  events.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
  });
  return _joinAdditions(events, now);
}

/// The answers to the questions after an SOS are one event, as long as the same
/// is proven about them.
List<ReportEvent> _joinAdditions(List<ReportEvent> events, DateTime now) {
  (ReceiptState, int) way(ReportEvent event) =>
      (event.update!.stateAt(now), event.update!.carrierCount);
  final joined = <ReportEvent>[];
  for (final event in events) {
    final last = joined.lastOrNull;
    if (event.kind == ReportEventKind.added &&
        last?.kind == ReportEventKind.added &&
        way(event) == way(last!)) {
      joined.last = ReportEvent(
        ReportEventKind.added,
        at: event.at,
        update: event.update,
        changedFields: {...last.changedFields, ...event.changedFields},
      );
    } else {
      joined.add(event);
    }
  }
  return joined;
}
