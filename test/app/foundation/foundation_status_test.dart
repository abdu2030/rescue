import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/foundation/foundation_status.dart';
import 'package:rescue/app/foundation/foundation_status_bar.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/core/device/supply_level.dart';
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
    expect(controller.snapshot.phonesNearby, isNull);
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
    expect(controller.snapshot.phonesNearby, isNull);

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

  test(
    'controller reports a route when there is internet or a phone nearby',
    () {
      final controller = FoundationStatusController(
        clock: () => DateTime.utc(2026, 8, 6, 9),
      );
      addTearDown(controller.dispose);

      controller.update(phonesNearby: 0);
      expect(controller.hasAnyRoute, isFalse);
      controller.update(phonesNearby: 1);

      expect(controller.hasAnyRoute, isTrue);
      expect(controller.snapshot.lastUpdatedAt, DateTime.utc(2026, 8, 6, 9));
    },
  );

  test('forgets phones nearby when this phone does not look any more', () {
    final controller = FoundationStatusController();
    addTearDown(controller.dispose);
    var changes = 0;
    controller
      ..addListener(() => changes++)
      ..update(internet: InternetReachability.online)
      ..showNearby(2)
      ..showNearby(2)
      ..showNearby(null);
    expect(changes, 3);
    expect(controller.snapshot.phonesNearby, isNull);
    expect(controller.snapshot.internet, InternetReachability.online);
  });

  group('the line at the top', () {
    late FoundationStatusController controller;
    late int taps;

    Future<void> show(
      WidgetTester tester, {
      InternetReachability internet = InternetReachability.offline,
      int? phonesNearby,
      SyncActivity sync = SyncActivity.idle,
      int waiting = 0,
      bool isSpaceLow = false,
    }) async {
      taps = 0;
      controller = FoundationStatusController(
        initialSnapshot: FoundationStatusSnapshot(
          internet: internet,
          phonesNearby: phonesNearby,
          sync: sync,
          queuedOutboundCount: waiting,
          lastUpdatedAt: DateTime.utc(2026, 8, 6, 9),
          isSpaceLow: isSpaceLow,
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: RescueLocalizations.supportedLocales,
          localizationsDelegates: RescueLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Column(
              children: [
                FoundationStatusBar(
                  controller: controller,
                  onTap: () => taps++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final warning = find.byIcon(RescueIcons.warning);

    testWidgets('is calm without internet', (tester) async {
      await show(tester);
      // Nothing about other phones, because this one does not look for them.
      expect(find.text('No internet.'), findsOneWidget);
      expect(warning, findsNothing);
    });

    testWidgets('counts phones nearby and waiting reports', (tester) async {
      await show(
        tester,
        phonesNearby: 2,
        sync: SyncActivity.queued,
        waiting: 1,
      );
      expect(
        find.text(
          'No internet. 1 report waits on this phone. 2 phones nearby.',
        ),
        findsOneWidget,
      );
      expect(warning, findsNothing);
    });

    testWidgets('says the worst problem first', (tester) async {
      await show(tester, isSpaceLow: true);
      expect(
        find.text('This phone is almost full. No internet.'),
        findsOneWidget,
      );
      expect(warning, findsOneWidget);

      controller.update(sync: SyncActivity.incomplete);
      await tester.pump();
      expect(
        find.text('Older reports may be missing. No internet.'),
        findsOneWidget,
      );

      controller.update(sync: SyncActivity.blocked);
      await tester.pump();
      expect(
        find.text('This phone cannot save an SOS right now. No internet.'),
        findsOneWidget,
      );
    });

    testWidgets('is one button that announces changes', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester);
      expect(
        tester.getSemantics(find.text('No internet.')),
        matchesSemantics(
          label: 'No internet.',
          isButton: true,
          isLiveRegion: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
          onTapHint: 'check if this phone is ready',
        ),
      );
      semantics.dispose();
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await show(tester, sync: SyncActivity.blocked);
      expect(tester.takeException(), isNull);

      final bar = find.byType(FoundationStatusBar);
      expect(tester.getSize(bar).height, greaterThanOrEqualTo(48));
      await tester.tap(bar);
      expect(taps, 1);
    });
  });
}
