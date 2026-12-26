import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/report_flow_screen.dart';

void main() {
  testWidgets('shows guest emergency home without protected tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const RescueMeshApp());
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
    await tester.pumpWidget(const RescueMeshApp());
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
    final controller = IncidentReportController(
      autosaveStore: MemoryIncidentDraftAutosaveStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: ReportFlowScreen(controller: controller)),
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
