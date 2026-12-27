import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/foundation/foundation_status.dart';
import 'package:rescue/app/foundation/foundation_status_bar.dart';
import 'package:rescue/app/localization/rescue_localizations.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_phone_diagnostics.dart';

void main() {
  test('controller claims nothing before the first measurement', () {
    final controller = FoundationStatusController(
      clock: () => DateTime.utc(2026, 8, 6, 9),
    );
    addTearDown(controller.dispose);

    expect(controller.snapshot.internet, InternetReachability.unknown);
    expect(controller.snapshot.mesh, MeshReachability.unavailable);
    expect(controller.snapshot.sync, SyncActivity.unknown);
    expect(controller.snapshot.queuedOutboundCount, 0);
    expect(controller.hasAnyRoute, isFalse);
  });

  test('controller shows what was measured on the phone', () {
    final controller = FoundationStatusController();
    addTearDown(controller.dispose);

    controller.showPhone(phoneStatus());
    expect(controller.snapshot.internet, InternetReachability.online);
    expect(controller.snapshot.sync, SyncActivity.idle);
    expect(controller.snapshot.isSpaceLow, isFalse);
    expect(controller.snapshot.mesh, MeshReachability.unavailable);

    controller.showPhone(
      phoneStatus(
        device: const DeviceReading(
          freeBytes: lowSpaceBytes - 1,
          internet: InternetAccess.unconfirmed,
        ),
        stored: null,
      ),
    );
    expect(controller.snapshot.internet, InternetReachability.limited);
    expect(controller.snapshot.sync, SyncActivity.blocked);
    expect(controller.snapshot.isSpaceLow, isTrue);
  });

  test('controller never says "no reports" when some may be lost', () {
    final controller = FoundationStatusController();
    addTearDown(controller.dispose);

    controller.showPhone(
      phoneStatus(
        stored: StoredStatus(
          schemaVersion: 6,
          hasReserve: true,
          waitingReports: 0,
          unfinishedDrafts: 0,
          messages: const {},
          refusedReceipts: 0,
          evidenceFiles: 0,
          evidenceBytes: 0,
          damagedAt: phoneStatus().checkedAt,
        ),
      ),
    );
    expect(controller.snapshot.sync, SyncActivity.incomplete);
  });

  test('controller reports a route when internet or mesh is connected', () {
    final controller = FoundationStatusController(
      clock: () => DateTime.utc(2026, 8, 6, 9),
    );
    addTearDown(controller.dispose);

    controller.update(mesh: MeshReachability.connected);

    expect(controller.hasAnyRoute, isTrue);
    expect(controller.snapshot.lastUpdatedAt, DateTime.utc(2026, 8, 6, 9));
  });

  testWidgets('status bar exposes internet mesh and sync states', (
    tester,
  ) async {
    final controller = FoundationStatusController(
      initialSnapshot: FoundationStatusSnapshot(
        internet: InternetReachability.limited,
        mesh: MeshReachability.connected,
        sync: SyncActivity.queued,
        queuedOutboundCount: 2,
        lastUpdatedAt: DateTime.utc(2026, 8, 6, 9),
        isSpaceLow: true,
      ),
    );
    addTearDown(controller.dispose);
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: RescueLocalizations.supportedLocales,
        localizationsDelegates: const [
          RescueLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Column(
            children: [
              FoundationStatusBar(controller: controller, onTap: () => taps++),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Internet limited'), findsOneWidget);
    expect(find.text('Mesh connected'), findsOneWidget);
    expect(find.text('2 reports waiting'), findsOneWidget);
    expect(find.text('Phone almost full'), findsOneWidget);
    controller.update(sync: SyncActivity.blocked);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final bar = find.byType(FoundationStatusBar);
    expect(tester.getSize(bar).height, greaterThanOrEqualTo(48));
    await tester.tap(bar);
    expect(taps, 1);
  });
}
