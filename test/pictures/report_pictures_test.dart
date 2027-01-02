import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue/features/incident_reporting/presentation/report_questions.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/evidence_fakes.dart';
import '../support/fake_positions.dart';
import '../support/screen_picture.dart';
import '../support/sos_presses.dart';
import '../support/tracking_fakes.dart';

void main() {
  // Local time, so that the pictures are the same in every time zone.
  final now = DateTime(2026, 8, 7, 14, 18);

  group('report', () {
    late FakeDraftStore drafts;

    /// [draft] is null for a report that begins now.
    Widget report({
      IncidentReportDraft? draft,
      IncidentType? type,
      FakePositionReader? reader,
    }) {
      drafts = FakeDraftStore();
      if (draft != null) drafts.saveDraft(draft);
      return ReportFlowScreen(
        sosKey: SosKey(testSosWords, onTap: () {}, onSos: () {}),
        draftId: draft?.draftId,
        type: type,
        clock: () => now,
        follow: followIn(FakeIncidentTracking([])),
        position: positionTools(
          reader ?? FakePositionReader(),
          clock: () => now,
        ),
        openServices: () async => IncidentReportingServices(
          drafts: drafts,
          evidence: EvidenceServices(
            repository: FakeEvidenceRepository(),
            capture: FakeCaptureSource(),
          ),
        ),
      );
    }

    IncidentReportDraft full() => IncidentReportDraft(
      draftId: 'drf_picture',
      type: IncidentType.flood,
      description: 'The water rises fast.',
      place: ReportedPlace(
        words: 'Low crossing behind the school',
        position: pinAt(
          addis,
          accuracyMeters: 44,
          at: now.subtract(const Duration(minutes: 12)),
        ),
      ),
      urgency: IncidentUrgency.high,
      peopleAffected: 3,
      hasInjuredOrTrapped: true,
      hasAccessibilityNeeds: false,
      hasImmediateHazard: true,
      reportedAt: now.subtract(const Duration(minutes: 12)),
    );

    Future<void> press(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'kind',
      (tester) => takePictures(tester, 'report_kind', report),
    );

    testWidgets(
      'place',
      (tester) => takePictures(
        tester,
        'report_place',
        () => report(type: IncidentType.flood),
      ),
    );

    Future<void> chooseExact(WidgetTester tester) async {
      await tester.tap(find.byIcon(RescueIcons.here));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'place with a position',
      (tester) => takePictures(
        tester,
        'report_place_position',
        () => report(
          type: IncidentType.flood,
          reader: FakePositionReader(
            last: [measured(age: const Duration(minutes: 4))],
          ),
        ),
        act: () => chooseExact(tester),
      ),
    );

    testWidgets(
      'place on a phone without location',
      (tester) => takePictures(
        tester,
        'report_place_off',
        () => report(
          type: IncidentType.flood,
          reader: FakePositionReader(access: PositionAccess.off),
        ),
        act: () => chooseExact(tester),
      ),
    );

    testWidgets(
      'review of a report with a kind only',
      (tester) => takePictures(
        tester,
        'report_review_short',
        () => report(type: IncidentType.flood),
        act: () => press(tester),
      ),
    );

    testWidgets(
      'review of a full report',
      (tester) => takePictures(
        tester,
        'report_review_full',
        () => report(draft: full()),
      ),
    );

    for (final question in [
      ReportQuestion.kind,
      ReportQuestion.urgency,
      ReportQuestion.people,
      ReportQuestion.needs,
      ReportQuestion.description,
      ReportQuestion.files,
    ]) {
      testWidgets(
        'question about ${question.name}',
        (tester) => takePictures(
          tester,
          'report_question_${question.name}',
          () => report(draft: full()),
          act: () async {
            // The full report has every answer but the files, in this order.
            final row = find
                .byType(SignRow, skipOffstage: false)
                .at(question.index);
            await tester.ensureVisible(row);
            await tester.pumpAndSettle();
            await tester.tap(row);
            await tester.pumpAndSettle();
          },
        ),
      );
    }

    testWidgets(
      'not saved',
      (tester) => takePictures(
        tester,
        'report_not_saved',
        () => report(draft: full()),
        act: () async {
          drafts.failWrites = true;
          await press(tester);
        },
      ),
    );

    testWidgets(
      'saved',
      (tester) => takePictures(
        tester,
        'report_saved',
        () => report(draft: full()),
        act: () => press(tester),
      ),
    );
  });
}
