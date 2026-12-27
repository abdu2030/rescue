import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/app_services.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue_device/device_reading.dart';

import 'support/evidence_fakes.dart';
import 'support/fake_phone_diagnostics.dart';
import 'support/tracking_fakes.dart';

void main() {
  late FakeSosOutbox sos;
  late FakePhoneDiagnostics diagnostics;
  setUp(() {
    sos = FakeSosOutbox();
    diagnostics = FakePhoneDiagnostics();
  });

  // Keeps tests away from the real storage of the computer they run on.
  RescueMeshApp createApp() => RescueMeshApp(
    services: AppServices(
      reportingStorage: IncidentReportingStorage(
        openEncrypted: () async =>
            IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
      ),
      openTracking: () async => FakeIncidentTracking([
        trackedSos(updates: [trackedUpdate(savedAt: DateTime.now())]),
      ]),
      diagnostics: diagnostics,
    ),
  );

  testWidgets('shows guest emergency home without protected tabs', (
    tester,
  ) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    expect(find.text('Emergency help'), findsOneWidget);
    expect(find.text('Save SOS now'), findsOneWidget);
    expect(find.text('Report an emergency'), findsOneWidget);
    expect(find.text('Internet online'), findsOneWidget);
    expect(find.text('Mesh unavailable'), findsOneWidget);
    expect(find.text('No reports waiting'), findsOneWidget);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Report'), findsWidgets);
    expect(find.text('Safety'), findsWidgets);
    expect(find.text('Assignments'), findsNothing);
    expect(find.text('Field map'), findsNothing);
    expect(find.text('Teams'), findsNothing);
  });

  testWidgets('measures the phone only while the app is visible', (
    tester,
  ) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();
    expect(diagnostics.reads, 1);

    diagnostics.status = phoneStatus(
      device: const DeviceReading(internet: InternetAccess.none),
    );
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('Internet offline'), findsOneWidget);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    final reads = diagnostics.reads;
    await tester.pump(const Duration(minutes: 5));
    expect(diagnostics.reads, reads);

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(diagnostics.reads, greaterThan(reads));
  });

  testWidgets('a guest can check if the phone is ready', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('No reports waiting'));
    await tester.pumpAndSettle();
    expect(find.text('Is this phone ready?'), findsOneWidget);
    expect(find.text('This phone is ready'), findsOneWidget);
  });

  testWidgets('one tap saves exactly one SOS', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    // Stressed people tap more than once. The screen saves as it opens.
    await tester.tap(find.text('Save SOS now'));
    await tester.tap(find.text('Save SOS now'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Save SOS now'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(sos.saved, hasLength(1));
    expect(find.text('SOS saved on this phone'), findsOneWidget);

    await tester.pump(const Duration(seconds: 11));
    await tester.tap(find.text('Return home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save SOS now'));
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(2));
  });

  testWidgets('a guest can follow the reports of this phone', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    final myReports = find.text('See what happened to your SOS and reports');
    await tester.scrollUntilVisible(
      myReports,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(myReports);
    await tester.pumpAndSettle();
    await tester.tap(myReports);
    await tester.pumpAndSettle();

    expect(find.text('1 report is only on this phone'), findsOneWidget);
    expect(find.textContaining(trackedSos().shortCode), findsOneWidget);
  });

  testWidgets('opens structured emergency report wizard', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: ReportFlowScreen(
          openServices: () async =>
              IncidentReportingServices(drafts: FakeDraftStore()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Emergency report'), findsOneWidget);
    expect(find.text('Select the emergency'), findsOneWidget);

    await tester.tap(find.text('Flood'));
    await tester.pumpAndSettle();

    expect(find.text('Where is it?'), findsOneWidget);
    expect(find.text('Place or landmark'), findsOneWidget);
    expect(find.textContaining('Accuracy'), findsNothing);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Essential details'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    expect(find.text('People affected: 2'), findsOneWidget);
    expect(find.text('Accessibility or medical needs'), findsOneWidget);
    expect(find.text('Timestamp and visibility'), findsOneWidget);
  });
}
