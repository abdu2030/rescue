import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/domain/entities/tracked_incident.dart';
import 'package:rescue/features/delivery_tracking/domain/report_path.dart';

import '../../../support/tracking_fakes.dart';

void main() {
  final now = trackingNow;
  final savedAt = now.subtract(const Duration(hours: 1));
  DateTime minutes(int count) => savedAt.add(Duration(minutes: count));

  List<ReportStop> proven(TrackedIncident incident, [DateTime? at]) => [
    for (final step in reportPathOf(incident, at ?? now))
      if (step.proof != null) step.stop,
  ];
  List<ReportStop> open(TrackedIncident incident, [DateTime? at]) => [
    for (final step in reportPathOf(incident, at ?? now))
      if (step.proof == null) step.stop,
  ];

  test('a saved SOS is on this phone and nowhere else', () {
    final incident = trackedSos();

    expect(proven(incident), [ReportStop.thisPhone]);
    expect(open(incident), ReportStop.values.skip(1));
    expect(reportEventsOf(incident, now), isEmpty);
  });

  test('every proven state belongs to one stop', () {
    for (final state in [
      ReceiptState.queued,
      ReceiptState.relayed,
      ReceiptState.uploaded,
      ReceiptState.received,
      ReceiptState.acknowledged,
      ReceiptState.verified,
      ReceiptState.rejected,
    ]) {
      expect(
        ReportStop.values.where((stop) => stop.proofs.contains(state)),
        hasLength(1),
        reason: state.name,
      );
    }
  });

  test('counts phones and keeps corrections apart from the way', () {
    final incident = trackedSos(
      updates: [
        trackedUpdate(
          state: ReceiptState.received,
          receipts: [
            (ReceiptState.received, minutes(30)),
            (ReceiptState.relayed, minutes(12)),
            (ReceiptState.relayed, minutes(6)),
            (ReceiptState.uploaded, minutes(20)),
          ],
        ),
        trackedUpdate(kind: IncidentUpdateKind.corrected, savedAt: minutes(10)),
      ],
    );
    final path = reportPathOf(incident, now);

    expect(path.map((step) => step.stop), ReportStop.values);
    expect(open(incident), [ReportStop.coordinator]);
    expect(path[1].phoneCount, 2);
    expect(path[1].at, minutes(6));

    final event = reportEventsOf(incident, now).single;
    expect(event.kind, ReportEventKind.corrected);
    expect(event.at, minutes(10));
  });

  test('the answers after an SOS are one event until one is ahead', () {
    IncidentUpdate answer(
      IncidentField field,
      int minute, {
      List<(ReceiptState, DateTime)> receipts = const [],
    }) => trackedUpdate(
      kind: IncidentUpdateKind.added,
      changedFields: {field},
      savedAt: minutes(minute),
      state: receipts.isEmpty ? ReceiptState.queued : ReceiptState.relayed,
      receipts: receipts,
    );
    final events = reportEventsOf(
      trackedSos(
        updates: [
          trackedUpdate(),
          answer(IncidentField.type, 1),
          answer(IncidentField.mobility, 2),
          answer(
            IncidentField.place,
            3,
            receipts: [(ReceiptState.relayed, minutes(4))],
          ),
        ],
      ),
      now,
    );
    expect(events.map((event) => event.kind), [
      ReportEventKind.added,
      ReportEventKind.added,
    ]);
    expect(events.first.changedFields, {
      IncidentField.type,
      IncidentField.mobility,
    });
    expect(events.first.at, minutes(2));
    expect(events.last.changedFields, {IncidentField.place});
  });

  test('leaves out a stop without a proof before one with a proof', () {
    final incident = trackedSos(
      updates: [
        trackedUpdate(
          state: ReceiptState.received,
          receipts: [(ReceiptState.received, minutes(30))],
        ),
      ],
    );

    expect(proven(incident), [
      ReportStop.thisPhone,
      ReportStop.coordinationCentre,
    ]);
    expect(open(incident), [ReportStop.coordinator]);
  });

  test('the last word of a coordinator counts', () {
    TrackedIncident withReceipts(List<(ReceiptState, DateTime)> receipts) =>
        trackedSos(
          updates: [trackedUpdate(state: receipts.last.$1, receipts: receipts)],
        );

    final seen = (ReceiptState.acknowledged, minutes(20));
    final verified = withReceipts([seen, (ReceiptState.verified, minutes(25))]);
    expect(reportPathOf(verified, now).last.proof, ReceiptState.verified);
    expect(open(verified), isEmpty);

    final refused = withReceipts([seen, (ReceiptState.rejected, minutes(25))]);
    expect(reportPathOf(refused, now).last.proof, ReceiptState.rejected);
    expect(open(refused), isEmpty);
  });

  test('a failed attempt is not a proof', () {
    final incident = trackedSos(
      updates: [
        trackedUpdate(
          state: ReceiptState.failed,
          failure: PassOnFailure.connectionLost,
        ),
      ],
    );
    final path = reportPathOf(incident, now);

    expect(proven(incident), [ReportStop.thisPhone]);
    expect(path[1].failure, PassOnFailure.connectionLost);
    expect(path.skip(2).map((step) => step.failure), everyElement(isNull));
  });

  test('a problem with the server is shown where the server is', () {
    for (final failure in [
      PassOnFailure.noAnswerOfServer,
      PassOnFailure.refusedByServer,
    ]) {
      final incident = trackedSos(
        updates: [trackedUpdate(state: ReceiptState.failed, failure: failure)],
      );
      expect(
        {
          for (final step in reportPathOf(incident, now))
            if (step.failure != null) step.stop: step.failure,
        },
        {ReportStop.coordinationCentre: failure},
      );
    }
  });

  test('a wrong clock of the signer can not move the time far', () {
    CheckedReceipt signedAt(DateTime time) => CheckedReceipt(
      state: ReceiptState.received,
      signedAt: time,
      receivedAt: minutes(30),
    );

    expect(signedAt(minutes(20)).happenedAt(savedAt), minutes(20));
    expect(signedAt(DateTime.utc(1970)).happenedAt(savedAt), savedAt);
    expect(signedAt(DateTime.utc(2099)).happenedAt(savedAt), minutes(30));
  });

  group('expiry', () {
    final later = savedAt.add(const Duration(hours: 72));

    test('ends a report that nobody confirmed', () {
      for (final state in [
        ReceiptState.queued,
        ReceiptState.failed,
        ReceiptState.relayed,
        ReceiptState.uploaded,
      ]) {
        final incident = trackedSos(updates: [trackedUpdate(state: state)]);
        expect(incident.stateAt(later), ReceiptState.expired);
        expect(open(incident, later), isEmpty);
        expect(
          reportEventsOf(incident, later).single.kind,
          ReportEventKind.expired,
        );
      }
    });

    test('does not hide that the centre has it', () {
      final incident = trackedSos(
        updates: [
          trackedUpdate(
            state: ReceiptState.received,
            receipts: [(ReceiptState.received, minutes(5))],
          ),
        ],
      );
      expect(incident.stateAt(later), ReceiptState.received);
      expect(proven(incident, later), [
        ReportStop.thisPhone,
        ReportStop.coordinationCentre,
      ]);
      expect(reportEventsOf(incident, later), isEmpty);
    });
  });

  test('knows when a correction has not come as far as the report', () {
    bool isBehind(ReceiptState report, ReceiptState correction) => trackedSos(
      updates: [
        trackedUpdate(state: report),
        trackedUpdate(kind: IncidentUpdateKind.corrected, state: correction),
      ],
    ).isCorrectionBehind(now);

    expect(isBehind(ReceiptState.queued, ReceiptState.queued), isFalse);
    expect(isBehind(ReceiptState.relayed, ReceiptState.queued), isTrue);
    expect(isBehind(ReceiptState.relayed, ReceiptState.relayed), isFalse);
    expect(isBehind(ReceiptState.acknowledged, ReceiptState.relayed), isTrue);
    expect(isBehind(ReceiptState.verified, ReceiptState.received), isFalse);
  });

  test('a cancellation closes the report and keeps what happened before', () {
    final incident = trackedSos(
      updates: [
        trackedUpdate(
          state: ReceiptState.cancelled,
          receipts: [(ReceiptState.relayed, minutes(6))],
        ),
        trackedUpdate(kind: IncidentUpdateKind.cancelled, savedAt: minutes(9)),
      ],
    );

    expect(incident.stateAt(now), ReceiptState.cancelled);
    expect(incident.canBeChanged(now), isFalse);
    expect(proven(incident), [ReportStop.thisPhone, ReportStop.phonesNearby]);
    expect(open(incident), isEmpty);
    expect(
      reportEventsOf(incident, now).single.kind,
      ReportEventKind.cancelled,
    );
  });
}
