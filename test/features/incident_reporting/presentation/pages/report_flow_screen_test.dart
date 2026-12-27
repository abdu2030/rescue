import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/core/identifiers/short_code.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/offline_confirmation_screen.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/report_flow_screen.dart';

import '../../../../support/evidence_fakes.dart';
import '../../../../support/sos_presses.dart';

void main() {
  late FakeDraftStore drafts;
  late FakeEvidenceRepository repository;
  late FakeCaptureSource capture;

  setUp(() {
    drafts = FakeDraftStore();
    repository = FakeEvidenceRepository();
    capture = FakeCaptureSource();
  });

  Future<void> openWizard(
    WidgetTester tester, {
    required int step,
    bool withEvidence = true,
  }) async {
    // Tall enough to build every row of the evidence step.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: ReportFlowScreen(
          sosKey: SosKey(testSosWords, onTap: () {}, onSos: () {}),
          openServices: () async => IncidentReportingServices(
            drafts: drafts,
            evidence: withEvidence
                ? EvidenceServices(repository: repository, capture: capture)
                : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flood'));
    await tester.pumpAndSettle();
    for (var current = 1; current < step; current++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('adds, lists, reviews, and removes a photo', (tester) async {
    await openWizard(tester, step: 3);
    expect(find.text('Optional evidence'), findsOneWidget);

    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(find.text('Added to this report (1 of 10)'), findsOneWidget);
    expect(find.textContaining('Photo, 2.0 MB'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Photo, 2.0 MB'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(repository.removed, isEmpty);

    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(repository.removed, ['att_1']);
    expect(find.textContaining('Added to this report'), findsNothing);
  });

  testWidgets('explains a refused permission and stays usable', (tester) async {
    capture.failure = EvidenceFailureReason.permissionDenied;
    await openWizard(tester, step: 3);

    await tester.tap(find.text('Record a voice note'));
    await tester.pumpAndSettle();

    expect(find.text('Evidence was not added'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Save report'), findsOneWidget);
  });

  testWidgets('leaving the step keeps the voice note', (tester) async {
    await openWizard(tester, step: 3);
    await tester.tap(find.text('Record a voice note'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Recording voice note'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(capture.isRecording, isFalse);
    expect(repository.stored, hasLength(1));
  });

  testWidgets('sending the app to the background keeps the voice note', (
    tester,
  ) async {
    await openWizard(tester, step: 3);
    await tester.tap(find.text('Record a voice note'));
    await tester.pump();
    await tester.pump();

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(repository.stored, hasLength(1));
  });

  testWidgets('continues without evidence when it cannot be encrypted', (
    tester,
  ) async {
    await openWizard(tester, step: 3, withEvidence: false);

    expect(find.text('Evidence is unavailable'), findsOneWidget);
    expect(find.text('Take a photo'), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('saves what was entered in the details step', (tester) async {
    await openWizard(tester, step: 2);
    await tester.tap(find.text('Life-threatening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High urgency').last);
    await tester.pumpAndSettle();
    for (final answer in [
      'Someone is injured or trapped',
      'Accessibility or medical needs',
      'Immediate hazard nearby',
    ]) {
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }
    for (var step = 2; step < 4; step++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Save report'));
    await tester.pumpAndSettle();

    final report = drafts.completed.single;
    expect(report.urgency, IncidentUrgency.high);
    expect(report.hasInjuredOrTrapped, isFalse);
    expect(report.hasAccessibilityNeeds, isTrue);
    expect(report.hasImmediateHazard, isFalse);
  });

  testWidgets('confirms only after the report is saved', (tester) async {
    await openWizard(tester, step: 4);
    drafts.failWrites = true;

    await tester.tap(find.text('Save report'));
    await tester.pumpAndSettle();
    expect(find.byType(OfflineConfirmationScreen), findsNothing);
    expect(find.text('Not saved on this phone'), findsOneWidget);

    drafts.failWrites = false;
    await tester.tap(find.text('Save report'));
    await tester.pumpAndSettle();
    expect(find.byType(OfflineConfirmationScreen), findsOneWidget);
    expect(find.text(shortCodeFor('inc_report')), findsOneWidget);
    expect(find.text('Not passed on yet'), findsOneWidget);
    expect(find.text('Practice version'), findsOneWidget);
    expect(drafts.completed.single.type, IncidentType.flood);
  });
}
