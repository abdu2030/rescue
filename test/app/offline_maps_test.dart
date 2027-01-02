import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/fake_map_stock.dart';
import '../support/fake_records.dart';
import '../support/fake_rescue_device.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/maps_on_phone.dart';

/// From what the server signed to the saved map, on the screen of a guest.
void main() {
  late FakeRecordServer server;
  late FakeRescueDevice device;
  late FakeMapSource source;
  late FakeMapStock stock;

  Future<void> start(WidgetTester tester, {required int version}) async {
    usePhone(tester);
    final phone = await RecordsOnPhone.open(tester.binding.clock.now);
    addTearDown(phone.database.close);
    final file = mapWith(200000, seed: version);
    final edition = editionOf(
      file,
      version: version,
      madeOn: DateUtils.dateOnly(
        DateTime.now(),
      ).subtract(const Duration(days: 2)),
      endsOn: DateTime.utc(2099),
    );
    source.offer(edition, file);
    server.pages.add(
      recordsPage(
        'one',
        startsAgain: true,
        changes: [
          await published(
            'download/${edition.areaId}',
            PayloadType.download,
            edition.toJson(),
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        services: guestServices(
          hasSos: false,
          device: device,
          records: (server: server, openStock: () async => phone.stock),
          maps: (source: source, openStock: () async => stock),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    server = FakeRecordServer();
    device = FakeRescueDevice()
      ..reading = const DeviceReading(
        internet: InternetAccess.working,
        isMetered: false,
        batteryPercent: 84,
        freeBytes: 12 * 1024 * 1024 * 1024,
      );
    source = FakeMapSource();
    stock = FakeMapStock();
  });

  Future<Map<MapState, int>> versions() async => {
    for (final it in await stock.load()) it.state: it.edition.version,
  };

  testWidgets('a guest saves the map that the server signed', (tester) async {
    await start(tester, version: 1);
    expect(source.asked, isEmpty);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    final row = find.widgetWithText(SignRow, 'Offline maps');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(SavedMapsScreen), findsOneWidget);
    expect(find.text('No map is saved'), findsOneWidget);

    final save = find.text('Save this map');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(await versions(), {MapState.active: 1});
    expect(find.text('Saved on this phone'), findsOneWidget);
  });

  group('a newer map', () {
    setUp(() {
      stock = FakeMapStock([
        StoredMap(
          edition: editionOf(smallestMap, endsOn: DateTime.utc(2099)),
          state: MapState.active,
          since: DateTime.now(),
        ),
      ]);
    });

    testWidgets('comes as soon as the server tells of it', (tester) async {
      final answering = server.answering = Completer();
      await start(tester, version: 2);
      expect(await versions(), {MapState.active: 1});

      answering.complete();
      await tester.pumpAndSettle();
      expect(await versions(), {MapState.active: 2, MapState.earlier: 1});
    });

    testWidgets('waits while the app is closed', (tester) async {
      device.changeInternet(InternetAccess.working, isMetered: true);
      await start(tester, version: 2);
      expect(await versions(), {MapState.active: 1});

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      device.changeInternet(InternetAccess.working);
      await tester.pumpAndSettle(const Duration(minutes: 1));
      expect(source.asked, isEmpty);

      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(await versions(), {MapState.active: 2, MapState.earlier: 1});
    });
  });
}
