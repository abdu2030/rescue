import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../support/fake_phone_diagnostics.dart';

void main() {
  late FakePhoneDiagnostics diagnostics;
  late PhoneStatusController controller;
  var openedReports = 0;
  var openedNearby = 0;

  Future<void> open(
    WidgetTester tester, [
    PhoneStatus? status,
    ReportTravel travel = ReportTravel.staysHere,
  ]) async {
    openedReports = 0;
    openedNearby = 0;
    diagnostics = FakePhoneDiagnostics(status);
    controller = PhoneStatusController(diagnostics);
    addTearDown(controller.dispose);
    // Tall enough to show every question.
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: ReportTravelScope(
          travel: travel,
          child: ReadinessScreen(
            controller: controller,
            readNearby: nearbyStatus,
            onMyReports: () => openedReports++,
            onNearbyPhones: () => openedNearby++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('says yes to everything on a ready phone', (tester) async {
    await open(tester);
    expect(find.text('This phone is ready'), findsOneWidget);
    expect(find.text('Yes'), findsNWidgets(ReadinessTopic.values.length));
    expect(find.text('No'), findsNothing);
    expect(find.text('12.0 GB free.'), findsOneWidget);
  });

  testWidgets('gives every no a button to the right place', (tester) async {
    await open(
      tester,
      phoneStatus(
        device: const DeviceReading(
          freeBytes: 100 * 1024 * 1024,
          batteryPercent: 9,
          isCharging: false,
          internet: InternetAccess.none,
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
      ),
    );
    expect(find.text('5 things to look at'), findsOneWidget);
    expect(find.text('No'), findsNWidgets(5));
    expect(
      find.textContaining('Some space is kept for an SOS'),
      findsOneWidget,
    );
    expect(find.textContaining('3 files with 5.0 MB'), findsOneWidget);
    expect(
      find.textContaining('9 %. Photos and recordings stay on this phone'),
      findsOne,
    );
    expect(find.textContaining('2 reports are only on this phone'), findsOne);

    for (final label in [
      'Free up space',
      'Open battery saver',
      'Open internet settings',
      'Open app permissions',
    ]) {
      final button = find.widgetWithText(OutlinedButton, label);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await tester.tap(button);
    }
    expect(diagnostics.opened, [
      SettingsPage.storage,
      SettingsPage.batterySaver,
      SettingsPage.internet,
      SettingsPage.app,
    ]);
    await tester.tap(find.text('Open my reports'));
    expect(openedReports, 1);
  });

  testWidgets('says what phones nearby can do in this version', (tester) async {
    const stored = StoredStatus(
      schemaVersion: 8,
      hasReserve: true,
      waitingReports: 1,
      unfinishedDrafts: 0,
      messages: {},
      refusedReceipts: 0,
      carriedReports: 2,
      evidenceFiles: 0,
      evidenceBytes: 0,
    );
    await open(tester, phoneStatus(stored: stored), ReportTravel.inPractice);
    expect(find.textContaining('No other phone has confirmed it'), findsOne);
    expect(find.textContaining('carry locked reports'), findsOne);
    expect(
      find.text('This phone carries 2 locked reports for other people.'),
      findsOne,
    );
    expect(find.textContaining('cannot pass reports on'), findsNothing);

    await open(tester);
    expect(find.textContaining('Reports stay on this phone'), findsOne);
    expect(find.textContaining('This phone carries'), findsNothing);
  });

  testWidgets('says what an almost empty phone still passes on', (
    tester,
  ) async {
    for (final (percent, isSaid) in [(9, true), (12, false)]) {
      final device = DeviceReading(batteryPercent: percent, isCharging: false);
      await open(tester, phoneStatus(device: device), ReportTravel.forReal);
      expect(
        find.textContaining('only SOS and life-threatening reports now'),
        isSaid ? findsOne : findsNothing,
      );
      expect(
        find.textContaining('Battery saver makes'),
        isSaid ? findsNothing : findsOne,
      );
    }
  });

  testWidgets('leads to the page about phones nearby', (tester) async {
    await open(tester);
    await tester.tap(find.text('Nearby phones'));
    expect(openedNearby, 1);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await open(tester, phoneStatus(device: const DeviceReading()));
    tester.view.physicalSize = const Size(320, 9000);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Not known'), findsNWidgets(4));
    expect(find.text('Not everything could be checked'), findsOneWidget);
    expect(find.text('This phone is ready'), findsNothing);
  });

  testWidgets('says so when a settings page does not open', (tester) async {
    await open(
      tester,
      phoneStatus(device: const DeviceReading(internet: InternetAccess.none)),
    );
    diagnostics.canOpenSettings = false;
    await tester.tap(find.text('Open internet settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('did not open'), findsOneWidget);
  });

  testWidgets('is clear when nothing can be saved, and tries again', (
    tester,
  ) async {
    await open(tester, phoneStatus(stored: null));
    expect(
      find.text('This phone cannot save an SOS right now'),
      findsOneWidget,
    );
    diagnostics.status = phoneStatus();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('This phone is ready'), findsOneWidget);
  });

  testWidgets('shows the whole report before it is shared', (tester) async {
    await open(tester);
    await tester.tap(find.text('Create a diagnostic report'));
    await tester.pumpAndSettle();
    expect(diagnostics.shared, isEmpty);

    final shown = tester.widget<SelectableText>(find.byType(SelectableText));
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(diagnostics.shared, [shown.data]);

    await tester.tap(find.text('Save as file'));
    await tester.pumpAndSettle();
    expect(find.text('The report is saved as a file.'), findsOneWidget);
  });
}
