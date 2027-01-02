import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/fake_phone_diagnostics.dart';
import '../support/fake_positions.dart';
import '../support/screen_picture.dart';
import '../support/tracking_fakes.dart';

void main() {
  // Local time, so that the pictures are the same in every time zone.
  final now = DateTime(2026, 8, 7, 14, 18);

  group('my reports', () {
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));

    IncidentUpdate update(ReceiptState state, {int minutes = 12}) =>
        trackedUpdate(
          state: state,
          savedAt: ago(minutes),
          receipts: [
            if (state == ReceiptState.relayed)
              for (var i = 0; i < 2; i++) (ReceiptState.relayed, ago(4))
            else if (state != ReceiptState.queued)
              (state, ago(2)),
          ],
        );

    TrackedIncident incident(
      String id,
      List<IncidentUpdate> updates, {
      String? type,
      List<TrackedFile> files = const [],
    }) => TrackedIncident(
      incidentId: id,
      isSos: type == null,
      isExercise: true,
      details: IncidentDetails(
        typeCode: type,
        urgency: type == null ? null : IncidentUrgency.high,
        place: ReportedPlace(
          words: 'Low crossing behind the school',
          position: pinAt(
            MapPoint(9.0123, 38.7612),
            accuracyMeters: 44,
            at: ago(13),
          ),
        ),
        description: 'The water rises fast.',
        peopleAffected: 3,
        hasInjuredOrTrapped: true,
        hasAccessibilityNeeds: false,
        hasImmediateHazard: true,
      ),
      updates: updates,
      files: files,
      canBeRemoved: updates.first.receipts.isEmpty,
    );

    Widget list(FakeIncidentTracking tracking) => Scaffold(
      body: ReportsScreen(
        openTracking: () async => tracking,
        onContinueReport: (_) {},
        position: positionTools(FakePositionReader(), clock: () => now),
        clock: () => now,
      ),
    );

    testWidgets(
      'list',
      (tester) => takePictures(
        tester,
        'reports',
        () => list(
          FakeIncidentTracking(
            [
              for (final (i, state) in ReceiptState.values.indexed)
                if (state != ReceiptState.draft &&
                    state != ReceiptState.cancelled)
                  incident('inc_$i', [
                    update(state),
                  ], type: _types[i % _types.length]),
            ],
            unfinished: [
              for (final (i, type) in ['fire', 'flood'].indexed)
                UnfinishedReport(
                  draftId: 'drf_$i',
                  typeCode: type,
                  changedAt: ago(i + 1),
                ),
            ],
          ),
        ),
      ),
    );

    testWidgets(
      'damaged storage',
      (tester) => takePictures(
        tester,
        'reports_damaged',
        () => list(FakeIncidentTracking([])..damagedAt = now),
      ),
    );

    Future<void> open(WidgetTester tester) async {
      final first = find.byType(InkWell, skipOffstage: false).first;
      await tester.ensureVisible(first);
      await tester.pump();
      await tester.tap(first);
      await tester.pumpAndSettle();
    }

    FakeIncidentTracking one(List<IncidentUpdate> updates) =>
        FakeIncidentTracking([incident('inc_one', updates, type: 'flood')]);

    testWidgets(
      'carried by two phones',
      (tester) => takePictures(
        tester,
        'report_page_carried',
        () => list(one([update(ReceiptState.relayed)])),
        act: () => open(tester),
      ),
    );

    testWidgets(
      'seen by a coordinator',
      (tester) => takePictures(
        tester,
        'report_page_seen',
        () => list(
          one([
            trackedUpdate(
              savedAt: ago(34),
              state: ReceiptState.acknowledged,
              receipts: [
                (ReceiptState.relayed, ago(31)),
                (ReceiptState.relayed, ago(26)),
                (ReceiptState.uploaded, ago(12)),
                (ReceiptState.received, ago(11)),
                (ReceiptState.acknowledged, ago(3)),
              ],
            ),
            trackedUpdate(
              kind: IncidentUpdateKind.corrected,
              savedAt: ago(9),
              state: ReceiptState.relayed,
              receipts: [(ReceiptState.relayed, ago(8))],
              changedFields: {IncidentField.peopleAffected},
            ),
          ]),
        ),
        act: () => open(tester),
        travel: ReportTravel.forReal,
      ),
    );

    testWidgets(
      'photos and recordings on their own way',
      (tester) => takePictures(
        tester,
        'report_page_files',
        () => list(
          FakeIncidentTracking([
            incident(
              'inc_one',
              [update(ReceiptState.relayed)],
              type: 'flood',
              files: [
                TrackedFile(
                  kind: 'photo',
                  bytes: 412000,
                  way: update(ReceiptState.relayed),
                ),
                TrackedFile(
                  kind: 'video',
                  bytes: 19400000,
                  way: update(ReceiptState.queued),
                ),
                const TrackedFile(kind: 'voiceNote', bytes: 88000),
              ],
            ),
          ]),
        ),
        act: () => open(tester),
        travel: ReportTravel.forReal,
      ),
    );

    testWidgets(
      'waits for its turn',
      (tester) => takePictures(
        tester,
        'report_page_waits',
        () => list(
          FakeIncidentTracking([
            waitingReport(
              waitsUntil: now.add(const Duration(hours: 5)),
              updates: [update(ReceiptState.queued)],
            ),
          ]),
        ),
        act: () => open(tester),
        travel: ReportTravel.forReal,
      ),
    );

    testWidgets(
      'cancelled',
      (tester) => takePictures(
        tester,
        'report_page_cancelled',
        () => list(
          one([
            update(ReceiptState.relayed),
            trackedUpdate(
              kind: IncidentUpdateKind.cancelled,
              savedAt: ago(1),
              cancellationReason: CancellationReason.noLongerNeeded,
            ),
          ]),
        ),
        act: () => open(tester),
      ),
    );

    testWidgets(
      'question before deleting',
      (tester) => takePictures(
        tester,
        'report_delete_question',
        () => list(one([update(ReceiptState.queued)])),
        act: () async {
          await open(tester);
          await _tap(tester, find.byType(OutlinedButton).last);
        },
      ),
    );

    testWidgets(
      'reasons for cancelling',
      (tester) => takePictures(
        tester,
        'report_cancel_reasons',
        () => list(one([update(ReceiptState.relayed)])),
        act: () async {
          await open(tester);
          await _tap(tester, find.byType(OutlinedButton).last);
        },
      ),
    );

    testWidgets(
      'correction',
      (tester) => takePictures(
        tester,
        'report_correction',
        () => list(one([update(ReceiptState.queued)])),
        act: () async {
          await open(tester);
          await _tap(tester, find.byType(OutlinedButton).at(1));
        },
      ),
    );

    testWidgets(
      'new SOS',
      (tester) => takePictures(
        tester,
        'report_page_sos',
        () => list(
          FakeIncidentTracking([
            trackedSos(updates: [update(ReceiptState.queued)]),
          ]),
        ),
        act: () => open(tester),
      ),
    );

    testWidgets(
      'more information for an SOS',
      (tester) => takePictures(
        tester,
        'report_addition',
        () => list(
          FakeIncidentTracking([
            trackedSos(updates: [update(ReceiptState.queued)]),
          ]),
        ),
        act: () async {
          await open(tester);
          await _tap(tester, find.byType(OutlinedButton).first);
        },
      ),
    );
  });

  group('phone', () {
    // The page shows local times, and the pictures must be the same everywhere.
    PhoneStatus ready() => phoneStatus(checkedAt: now);

    PhoneStatus troubled() => phoneStatus(
      checkedAt: now,
      device: const DeviceReading(
        freeBytes: 100 * 1024 * 1024,
        batteryPercent: 9,
        isCharging: false,
        internet: InternetAccess.none,
        position: PositionAccess.needsPermission,
        canRecordSound: false,
      ),
      stored: const StoredStatus(
        schemaVersion: 6,
        hasReserve: true,
        waitingReports: 2,
        unfinishedDrafts: 0,
        messages: {},
        refusedReceipts: 0,
        evidenceFiles: 3,
        evidenceBytes: 5 * 1024 * 1024,
      ),
    );

    Widget readiness(PhoneStatus status, {ServerProblem? problem}) =>
        ReportTravelScope(
          travel: ReportTravel.inPractice,
          child: ReadinessScreen(
            givesPosition: true,
            askForPosition: () async => PositionAccess.ready,
            controller: PhoneStatusController(FakePhoneDiagnostics(status)),
            readNearby: nearbyStatus,
            readServer: () => serverStatus(
              answeredAt: status.checkedAt.subtract(
                const Duration(minutes: 12),
              ),
              problem: problem,
              nextTryAt: problem == null
                  ? null
                  : status.checkedAt.add(const Duration(minutes: 4)),
            ),
            onMyReports: () {},
            onNearbyPhones: () {},
          ),
        );

    testWidgets(
      'ready',
      (tester) => takePictures(tester, 'phone_ready', () => readiness(ready())),
    );

    testWidgets(
      'not ready',
      (tester) => takePictures(
        tester,
        'phone_not_ready',
        () => readiness(troubled(), problem: ServerProblem.noAnswer),
      ),
    );

    testWidgets(
      'diagnostic report',
      (tester) => takePictures(
        tester,
        'phone_diagnostic_report',
        () => readiness(phoneStatus()),
        act: () async {
          await _tap(tester, find.byType(OutlinedButton).last);
        },
      ),
    );
  });
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
}

const _types = [
  'medical',
  'fire',
  'flood',
  'buildingCollapse',
  'violence',
  'missingOrTrapped',
  'road',
  'powerOrGas',
  'other',
];
