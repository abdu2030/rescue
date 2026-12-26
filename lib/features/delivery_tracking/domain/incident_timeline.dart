import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/receipt_state.dart';
import 'entities/tracked_incident.dart';

/// Something that happened, with a proof on this phone.
class TimelineEntry {
  const TimelineEntry({
    required this.state,
    required this.at,
    this.update,
    this.phoneCount = 0,
    this.refusalReason,
    this.failure,
  });

  final ReceiptState state;
  final DateTime at;

  /// Set for a correction or cancellation, which travels as its own message.
  final IncidentUpdate? update;
  final int phoneCount;
  final RefusalReason? refusalReason;
  final PassOnFailure? failure;
}

/// Only what is proven, oldest first. What comes next is in [nextProof].
List<TimelineEntry> timelineOf(TrackedIncident incident, DateTime now) {
  final report = incident.updates.first;
  final entries = [
    if (incident.startedAt case final startedAt?)
      TimelineEntry(
        state: ReceiptState.draft,
        at: startedAt.isAfter(report.savedAt) ? report.savedAt : startedAt,
      ),
    TimelineEntry(state: ReceiptState.queued, at: report.savedAt),
    ..._proven(report),
    ..._current(report, now),
    for (final update in incident.updates.skip(1))
      TimelineEntry(
        state: update.kind == IncidentUpdateKind.cancelled
            ? ReceiptState.cancelled
            : ReceiptState.queued,
        at: update.savedAt,
        update: update,
      ),
  ];

  // Dart's sort may swap entries with the same time.
  final order = {for (final (i, entry) in entries.indexed) entry: i};
  return entries..sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
  });
}

/// The state that would be good news next, or null when there is none to wait
/// for.
ReceiptState? nextProof(TrackedIncident incident, DateTime now) =>
    switch (incident.stateAt(now)) {
      ReceiptState.queued || ReceiptState.failed => ReceiptState.relayed,
      ReceiptState.relayed || ReceiptState.uploaded => ReceiptState.received,
      ReceiptState.received => ReceiptState.acknowledged,
      _ => null,
    };

/// One entry per state. Several phones that carry the report are counted.
Iterable<TimelineEntry> _proven(IncidentUpdate report) sync* {
  for (final state in ReceiptState.values) {
    final receipts = [
      for (final receipt in report.receipts)
        if (receipt.state == state) receipt,
    ];
    if (receipts.isEmpty) continue;
    final times = [
      for (final receipt in receipts) receipt.happenedAt(report.savedAt),
    ]..sort();
    yield TimelineEntry(
      state: state,
      at: times.first,
      phoneCount: receipts.length,
      refusalReason: receipts.first.reason,
    );
  }
}

/// States that this phone knows by itself. A later one replaces them.
Iterable<TimelineEntry> _current(IncidentUpdate report, DateTime now) sync* {
  final state = report.stateAt(now);
  if (state == ReceiptState.expired) {
    yield TimelineEntry(state: state, at: report.expiresAt);
  } else if (state == ReceiptState.failed) {
    yield TimelineEntry(
      state: state,
      at: report.failedAt ?? report.savedAt,
      failure: report.failure,
    );
  }
}
