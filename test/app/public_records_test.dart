import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/emergency_numbers/emergency_numbers.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/fake_records.dart';
import '../support/fake_rescue_device.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';

/// What the server tells everybody, from its answer to the screen of a guest.
void main() {
  late RecordsOnPhone phone;
  late FakeRecordServer server;
  late FakeRescueDevice device;

  Future<void> openApp(WidgetTester tester) async {
    usePhone(tester);
    device = FakeRescueDevice();
    server = FakeRecordServer();
    phone = await RecordsOnPhone.open(tester.binding.clock.now);
    addTearDown(phone.database.close);
  }

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        services: guestServices(
          hasSos: false,
          device: device,
          records: (server: server, openStock: () async => phone.stock),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapRow(WidgetTester tester, String title) async {
    final row = find.widgetWithText(SignRow, title);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('alerts are on the first page, and all in the list', (
    tester,
  ) async {
    await openApp(tester);
    final now = DateTime.now();
    server.pages.add(
      recordsPage(
        'one',
        startsAgain: true,
        changes: [
          for (final id in ['alert_a', 'alert_b', 'alert_c'])
            await publishedAlert(
              id,
              headline: 'Rain $id',
              createdAt: now.subtract(const Duration(minutes: 5)),
              expiresAt: now.add(const Duration(hours: 1)),
            ),
        ],
      ),
    );
    await start(tester);
    expect(find.text('Alerts now'), findsOneWidget);
    expect(find.text('Practice, not a real alert'), findsNWidgets(2));
    expect(find.text('1 more alert'), findsOneWidget);

    await tapRow(tester, 'Rain alert_a');
    expect(find.byType(AlertPage), findsOneWidget);
    expect(find.text('Stay away from the river.'), findsOneWidget);
    final onMap = find.text('Show safe places on the map');
    await tester.ensureVisible(onMap);
    await tester.pumpAndSettle();
    await tester.tap(onMap);
    await tester.pumpAndSettle();
    expect(find.byType(MapScreen), findsOneWidget);
    expect(find.byType(AlertPage), findsNothing);
    await tester.tap(find.text('Help').last);
    await tester.pumpAndSettle();

    await tapRow(tester, '1 more alert');
    final list = tester.widget<AlertsScreen>(find.byType(AlertsScreen));
    expect(list.alerts.where((it) => !it.isExample), hasLength(3));
    expect(find.textContaining('This phone asked for alerts'), findsOneWidget);
  });

  testWidgets('what the phone knows is there without internet', (tester) async {
    await openApp(tester);
    await phone.stock.keepPage(
      recordsPage(
        'one',
        startsAgain: true,
        changes: [
          await published(
            'numbers/region_addis_ababa',
            PayloadType.emergencyNumbers,
            {
              'regionId': 'region_addis_ababa',
              'regionName': 'Addis Ababa',
              'numbers': [
                {
                  'service': 'ambulance',
                  'number': '+251111234567',
                  'source': 'A practice source',
                  'isConfirmedByService': true,
                  'checkedOn': '2030-01-01',
                },
              ],
            },
          ),
        ],
      ),
      after: null,
    );
    device.reading = const DeviceReading(internet: InternetAccess.none);
    await start(tester);
    expect(server.asked, isEmpty);

    final row = tester.widget<CallRow>(find.byType(CallRow));
    expect(row.list.numbers.single.number, '+251111234567');
    await tester.ensureVisible(find.text('Numbers for Addis Ababa'));
    await tester.tap(find.text('Numbers for Addis Ababa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A practice source'), findsOneWidget);
    expect(find.text('991'), findsNothing);
  });

  testWidgets('without a server, the app has its own numbers and no alerts', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(
      RescueMeshApp(services: guestServices(hasSos: false)),
    );
    await tester.pumpAndSettle();
    final row = tester.widget<CallRow>(find.byType(CallRow));
    expect(row.list, same(bundledEmergencyNumbers));
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SignRow, 'Alerts'), findsNothing);
  });
}
