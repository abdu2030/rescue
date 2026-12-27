import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';

import '../support/evidence_fakes.dart';
import '../support/screen_picture.dart';
import '../support/sos_presses.dart';

void main() {
  // Local time, so that the pictures are the same in every time zone.
  final now = DateTime(2026, 8, 7, 14, 18);

  group('report', () {
    late FakeDraftStore drafts;

    Widget report() {
      drafts = FakeDraftStore()
        ..draft = IncidentReportDraft(
          draftId: 'drf_picture',
          type: IncidentType.flood,
          description: 'The water rises fast.',
          placeDescription: 'Low crossing behind the school',
          reportedAt: now,
        );
      return ReportFlowScreen(
        sosKey: SosKey(testSosWords, onTap: () {}, onSos: () {}),
        openServices: () async => IncidentReportingServices(
          drafts: drafts,
          evidence: EvidenceServices(
            repository: FakeEvidenceRepository(),
            capture: FakeCaptureSource(),
          ),
        ),
      );
    }

    Future<void> next(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(find.byType(FilledButton).last);
        await tester.pumpAndSettle();
      }
    }

    for (final (step, name) in [
      'type',
      'place',
      'details',
      'evidence',
      'review',
    ].indexed) {
      testWidgets(
        name,
        (tester) => takePictures(
          tester,
          'report_${step + 1}_$name',
          report,
          act: () => next(tester, step),
        ),
      );
    }

    testWidgets(
      'not saved',
      (tester) => takePictures(
        tester,
        'report_not_saved',
        report,
        act: () async {
          await next(tester, 4);
          drafts.failWrites = true;
          await next(tester, 1);
        },
      ),
    );

    testWidgets(
      'saved',
      (tester) => takePictures(
        tester,
        'report_saved',
        report,
        act: () => next(tester, 5),
      ),
    );
  });
}
