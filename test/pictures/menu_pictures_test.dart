import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue/features/settings/settings.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/fake_known_phones.dart';
import '../support/fake_mesh_transport.dart';
import '../support/nearby_controller.dart';
import '../support/nearby_phone.dart';
import '../support/public_alerts.dart';
import '../support/screen_picture.dart';

void main() {
  final now = DateTime(2026, 8, 7, 14, 17);

  /// Twelve minutes after the pretended decisions about other phones.
  final clock = DateTime(2026, 12, 28, 11, 12);

  Widget menu({bool isNotKept = false}) => MenuScreen(
    display: ThemeMode.light,
    onDisplay: (_) {},
    isLeftHanded: false,
    onLeftHanded: (_) {},
    isNotKept: isNotKept,
    onAlerts: () {},
    onMaps: () {},
    onPrivacy: () {},
    onReadiness: () {},
    onAccess: () {},
  );

  testWidgets('menu', (tester) => takePictures(tester, 'menu', menu));

  testWidgets(
    'menu with a choice that was not kept',
    (tester) =>
        takePictures(tester, 'menu_not_kept', () => menu(isNotKept: true)),
  );

  testWidgets(
    'what this phone keeps',
    (tester) => takePictures(
      tester,
      'privacy',
      () => PrivacyPage(
        sosPosition: PositionChoice.exact,
        onSosPosition: () {},
        keepsDraftsFor: const Duration(days: 3),
        keepsFilesFor: const Duration(days: 30),
        hasAlerts: false,
        hasAccounts: false,
        onMyReports: () {},
      ),
    ),
  );

  testWidgets(
    'position in an SOS',
    (tester) => takePictures(
      tester,
      'sos_position',
      () => SosPositionPage(choice: PositionChoice.exact, onChoice: (_) {}),
    ),
  );

  testWidgets(
    'what this phone keeps, when reports can leave it',
    (tester) => takePictures(
      tester,
      'privacy_locked',
      () => ReportTravelScope(
        travel: ReportTravel.forReal,
        child: PrivacyPage(
          sosPosition: PositionChoice.exact,
          onSosPosition: () {},
          keepsDraftsFor: const Duration(days: 3),
          keepsFilesFor: const Duration(days: 30),
          hasAlerts: true,
          hasAccounts: true,
          onMyReports: () {},
        ),
      ),
    ),
  );

  group('phones nearby:', () {
    const ready = TransportState.ready;
    for (final (name, state, isOn, asksForLocation, problem, events) in [
      ('ask', TransportState.needsPermission, true, false, null, 0),
      ('ask_location', TransportState.needsPermission, true, true, null, 0),
      ('blocked', TransportState.permissionBlocked, true, false, null, 0),
      ('bluetooth', TransportState.bluetoothOff, true, false, null, 0),
      ('missing', TransportState.missingService, true, false, null, 0),
      ('looking', ready, true, false, null, 0),
      ('connected', ready, true, false, null, 4),
      ('failed', ready, true, false, 8007, 0),
      ('off', ready, false, false, null, 0),
    ]) {
      testWidgets(name, (tester) async {
        late FakeMeshTransport transport;
        await takePictures(
          tester,
          'nearby_$name',
          () {
            transport = FakeMeshTransport(
              state: state,
              asksForLocation: asksForLocation,
              problem: problem,
            );
            return NearbyPhonesPage(
              controller: lookNearby(transport, isOn: isOn, random: Random(1)),
              onSearch: (_) {},
              openPermissions: () async => true,
            );
          },
          act: () async {
            for (var i = 0; i < events; i++) {
              transport.tell(PeerFound('$i', name: '$i'));
              // A fourth phone waits.
              if (i == 3) continue;
              await NearbyPhone(
                '$i',
                seed: i,
                capabilities: PhoneCapabilities.ofThisVersion(
                  battery: i == 1 ? SupplyLevel.critical : SupplyLevel.enough,
                  space: i == 1 ? SupplyLevel.low : SupplyLevel.enough,
                ),
              ).connectTo(transport);
            }
          },
        );
      });
    }
  });

  group('comparing numbers:', () {
    final other = NearbyPhone('a', seed: 1);

    for (final (name, trust) in [
      ('open', null),
      ('known', PhoneTrust.compared),
      ('away', PhoneTrust.blocked),
    ]) {
      testWidgets(name, (tester) async {
        final deviceId = await other.deviceId;
        late FakeMeshTransport transport;
        await takePictures(tester, 'compare_$name', () {
          transport = FakeMeshTransport(state: TransportState.ready);
          return ComparePage(
            controller: lookNearby(
              transport,
              clock: () => clock,
              known: FakeKnownPhones({deviceId: ?trust}),
              random: Random(1),
            ),
            deviceId: deviceId,
          );
        }, act: () => NearbyPhone('a', seed: 1).connectTo(transport));
      });
    }

    testWidgets(
      'practice version',
      (tester) => takePictures(
        tester,
        'nearby_practice',
        () => ReportTravelScope(
          travel: ReportTravel.inPractice,
          child: NearbyPhonesPage(
            controller: lookNearby(
              FakeMeshTransport(state: TransportState.ready),
              random: Random(1),
            ),
            onSearch: (_) {},
            openPermissions: () async => true,
          ),
        ),
      ),
    );

    testWidgets('known phones', (tester) async {
      final deviceId = await other.deviceId;
      late FakeMeshTransport transport;
      await takePictures(
        tester,
        'nearby_known',
        () {
          transport = FakeMeshTransport(state: TransportState.ready);
          return NearbyPhonesPage(
            controller: lookNearby(
              transport,
              clock: () => clock,
              known: FakeKnownPhones({
                deviceId: PhoneTrust.compared,
                'dev_away': PhoneTrust.blocked,
              }),
              random: Random(1),
            ),
            onSearch: (_) {},
            openPermissions: () async => true,
          );
        },
        act: () async {
          await NearbyPhone('a', seed: 1).connectTo(transport);
          // A phone that does not prove anything.
          transport
            ..tell(const PeerAsks('b', name: 'b'))
            ..tell(const PeerConnected('b'));
          await tester.pump(const Duration(seconds: 10));
        },
      );
    });
  });

  Widget page(PublicAlert alert) =>
      AlertPage(alert: alert, onMap: () {}, clock: () => now);

  testWidgets(
    'alert that is proven to be official',
    (tester) =>
        takePictures(tester, 'alert_official', () => page(floodAlert(now))),
  );

  testWidgets(
    'alert that nobody checked',
    (tester) => takePictures(
      tester,
      'alert_unchecked',
      () => page(floodAlert(now, isSignatureChecked: false)),
    ),
  );

  testWidgets(
    'alert of an exercise, without a map',
    (tester) => takePictures(
      tester,
      'alert_practice',
      () => AlertPage(
        alert: floodAlert(now, isPractice: true),
        onMap: null,
        clock: () => now,
      ),
    ),
  );

  testWidgets(
    'example of an alert',
    (tester) => takePictures(
      tester,
      'alert_example',
      () => page(floodAlert(now, isExample: true)),
    ),
  );

  testWidgets(
    'list of alerts',
    (tester) => takePictures(
      tester,
      'alerts',
      () => Scaffold(
        body: AlertsScreen(
          alerts: [
            floodAlert(now),
            floodAlert(
              now,
              title: 'Road closed',
              source: AlertSource.person,
              isSignatureChecked: false,
            ),
            floodAlert(
              now,
              title: 'Flood watch',
              replacedAt: now.subtract(const Duration(minutes: 22)),
            ),
          ],
          canReceive: true,
          checkedAt: now.subtract(const Duration(minutes: 5)),
          onMap: () {},
          clock: () => now,
        ),
      ),
    ),
  );

  testWidgets(
    'no alert, and not asked yet',
    (tester) => takePictures(
      tester,
      'alerts_none',
      () => Scaffold(
        body: AlertsScreen(
          alerts: const [],
          canReceive: true,
          checkedAt: null,
          onMap: null,
          clock: () => now,
        ),
      ),
    ),
  );
}
