import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';

import 'support/evidence_fakes.dart';

void main() {
  // Keeps tests away from the real storage of the computer they run on.
  RescueMeshApp createApp() => RescueMeshApp(
    reportingStorage: IncidentReportingStorage(
      openEncrypted: () async =>
          IncidentReportingServices(drafts: FakeDraftStore()),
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
    expect(find.text('Internet offline'), findsOneWidget);
    expect(find.text('Mesh searching'), findsOneWidget);
    expect(find.text('Sync queued'), findsOneWidget);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Report'), findsWidgets);
    expect(find.text('Safety'), findsWidgets);
    expect(find.text('Assignments'), findsNothing);
    expect(find.text('Field map'), findsNothing);
    expect(find.text('Teams'), findsNothing);
  });

  testWidgets('saves one tap guest SOS offline', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save SOS now'));
    await tester.pumpAndSettle();

    expect(find.text('SOS saved'), findsOneWidget);
    expect(find.text('Guest SOS saved on this phone'), findsOneWidget);
    expect(find.text('Waiting for delivery route'), findsOneWidget);
    expect(find.text('Minimal guest report'), findsOneWidget);
    expect(find.text('Emergency SOS'), findsOneWidget);
    expect(find.text('Guest reporter'), findsOneWidget);
  });

  testWidgets('opens structured emergency report wizard', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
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

    expect(find.text('Confirm location'), findsOneWidget);
    expect(find.text('Location source and accuracy'), findsOneWidget);
    expect(find.textContaining('Accuracy:'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Essential details'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    expect(find.text('People affected: 2'), findsOneWidget);
    expect(find.text('Accessibility or medical needs'), findsOneWidget);
    expect(find.text('Timestamp and visibility'), findsOneWidget);
  });
}
