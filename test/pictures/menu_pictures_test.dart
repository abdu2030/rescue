import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/settings/settings.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/fake_mesh_transport.dart';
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
    for (final (name, transport) in [
      ('nearby_ask', FakeMeshTransport()),
      ('nearby_ask_location', FakeMeshTransport(asksForLocation: true)),
      (
        'nearby_blocked',
        FakeMeshTransport(state: TransportState.permissionBlocked),
      ),
      (
        'nearby_bluetooth',
        FakeMeshTransport(state: TransportState.bluetoothOff),
      ),
      ('nearby_allowed', FakeMeshTransport(state: TransportState.ready)),
      (
        'nearby_missing',
        FakeMeshTransport(state: TransportState.missingService),
      ),
    ]) {
      testWidgets(
        name,
        (tester) => takePictures(
          tester,
          name,
          () => NearbyPhonesPage(
            transport: transport,
            openPermissions: () async => true,
          ),
        ),
      );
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
