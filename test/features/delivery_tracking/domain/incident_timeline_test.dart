import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/domain/entities/tracked_incident.dart';
import 'package:rescue/features/delivery_tracking/domain/incident_timeline.dart';

import '../../../support/tracking_fakes.dart';

void main() {
  final now = trackingNow;
  final savedAt = now.subtract(const Duration(hours: 1));
  DateTime minutes(int count) => savedAt.add(Duration(minutes: count));

  List<ReceiptState> states(TrackedIncident incident, [DateTime? at]) => [
    for (final entry in timelineOf(incident, at ?? now)) entry.state,
  ];

  test('a saved SOS has one entry and waits for another phone', () {
    final incident = trackedSos();

    expect(states(incident), [ReceiptState.queued]);
    expect(incident.stateAt(now), ReceiptState.queued);
    expect(nextProof(incident, now), ReceiptState.relayed);
  });

  test('shows receipts in the order in which things happened', () {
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
    final entries = timelineOf(incident, now);

    expect(states(incident), [
      ReceiptState.queued,
      ReceiptState.relayed,
      ReceiptState.queued,
      ReceiptState.uploaded,
      ReceiptState.received,
    ]);
    expect(entries[1].phoneCount, 2);
    expect(entries[1].at, minutes(6));
    expect(entries[2].update?.kind, IncidentUpdateKind.corrected);
    expect(nextProof(incident, now), ReceiptState.acknowledged);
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
        expect(states(incident, later).last, ReceiptState.expired);
        expect(nextProof(incident, later), isNull);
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
      expect(states(incident, later), [
        ReceiptState.queued,
        ReceiptState.received,
      ]);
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
    expect(nextProof(incident, now), isNull);
    expect(states(incident), [
      ReceiptState.queued,
      ReceiptState.relayed,
      ReceiptState.cancelled,
    ]);
  });
}
