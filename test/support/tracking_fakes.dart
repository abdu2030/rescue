import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';

final trackingNow = DateTime.utc(2026, 8, 7, 12);

IncidentUpdate trackedUpdate({
  IncidentUpdateKind kind = IncidentUpdateKind.created,
  ReceiptState state = ReceiptState.queued,
  DateTime? savedAt,
  List<(ReceiptState, DateTime)> receipts = const [],
  CancellationReason? cancellationReason,
  PassOnFailure? failure,
  Set<IncidentField> changedFields = const {},
}) {
  final time = savedAt ?? trackingNow.subtract(const Duration(hours: 1));
  return IncidentUpdate(
    kind: kind,
    savedAt: time,
    expiresAt: time.add(const Duration(hours: 72)),
    state: state,
    receipts: [
      for (final (state, at) in receipts)
        CheckedReceipt(state: state, signedAt: at, receivedAt: at),
    ],
    cancellationReason: cancellationReason,
    failure: failure,
    changedFields: changedFields,
  );
}

/// A report that came after too many others.
TrackedIncident waitingReport({
  required DateTime waitsUntil,
  List<IncidentUpdate>? updates,
}) => TrackedIncident(
  incidentId: 'inc_sos',
  isSos: false,
  isExercise: true,
  details: const IncidentDetails(typeCode: 'flood'),
  updates: updates ?? [trackedUpdate()],
  canBeRemoved: true,
  waitsUntil: waitsUntil,
);

TrackedIncident trackedSos({
  String incidentId = 'inc_sos',
  List<IncidentUpdate>? updates,
  bool canBeRemoved = true,
  IncidentDetails details = const IncidentDetails(),
}) => TrackedIncident(
  incidentId: incidentId,
  isSos: true,
  isExercise: true,
  details: details,
  updates: updates ?? [trackedUpdate()],
  canBeRemoved: canBeRemoved,
);

/// Follows a saved SOS or report as the app does.
Widget Function(
  String? incidentId,
  Widget Function(({String? proven, Widget way})? way) build,
)
followIn(FakeIncidentTracking tracking, {DateTime? now}) =>
    (incidentId, build) => IncidentFollower(
      openTracking: () async => tracking,
      incidentId: incidentId,
      build: build,
      clock: () => now ?? trackingNow,
    );

class FakeIncidentTracking implements IncidentTracking {
  FakeIncidentTracking(this.incidents, {this.unfinished = const []});

  List<TrackedIncident> incidents;
  List<UnfinishedReport> unfinished;
  DateTime? damagedAt;
  bool failWrites = false;

  /// True when the report is handed to another phone while the question is open.
  bool isPassedOnMeanwhile = false;
  final List<(String, IncidentDetails)> corrected = [];
  final List<(String, CancellationReason)> cancelled = [];
  final _changes = StreamController<void>.broadcast();

  void announce() => _changes.add(null);

  /// More is proven now.
  void say(TrackedIncident incident) {
    incidents = [incident];
    announce();
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<TrackedReports> load() async => (
    unfinished: unfinished,
    incidents: List.of(incidents),
    damagedAt: damagedAt,
  );

  @override
  Future<void> correct(
    TrackedIncident incident,
    IncidentDetails details,
  ) async {
    if (failWrites) throw StateError('write failed');
    corrected.add((incident.incidentId, details));
  }

  @override
  Future<bool> remove(String incidentId) async {
    if (isPassedOnMeanwhile) return false;
    if (failWrites) throw StateError('write failed');
    incidents = [
      for (final incident in incidents)
        if (incident.incidentId != incidentId) incident,
    ];
    return true;
  }

  @override
  Future<void> cancel(String incidentId, CancellationReason reason) async {
    if (failWrites) throw StateError('write failed');
    cancelled.add((incidentId, reason));
  }
}
