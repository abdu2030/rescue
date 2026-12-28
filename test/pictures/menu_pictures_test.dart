import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/settings/settings.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/fake_mesh_transport.dart';
import '../support/nearby_controller.dart';
import '../support/public_alerts.dart';
import '../support/screen_picture.dart';

void main() {
  final now = DateTime(2026, 8, 7, 14, 17);

  Widget menu({bool isNotKept = false}) => MenuScreen(
    display: ThemeMode.light,
    onDisplay: (_) {},
    isLeftHanded: false,
    onLeftHanded: (_) {},
    isNotKept: isNotKept,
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
        keepsDraftsFor: const Duration(days: 3),
        keepsFilesFor: const Duration(days: 30),
        onMyReports: () {},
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
              controller: lookNearby(transport, isOn: isOn),
              onSearch: (_) {},
              openPermissions: () async => true,
            );
          },
          act: () async {
            for (var i = 0; i < events; i++) {
              transport
                ..tell(PeerFound('$i', name: '$i'))
                ..tell(PeerAsks('$i', name: '$i'))
                ..tell(PeerConnected('$i'));
            }
          },
        );
      });
    }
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
          onMap: () {},
          clock: () => now,
        ),
      ),
    ),
  );
}
