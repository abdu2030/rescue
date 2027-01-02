import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/drawn_map.dart';
import '../support/fake_map_stock.dart';
import '../support/fake_records.dart';
import '../support/fake_rescue_device.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/map_on_screen.dart';
import '../support/maps_on_phone.dart';

/// From what the server signed to the saved map, on the screen of a guest.
void main() {
  late FakeRecordServer server;
  late FakeRescueDevice device;
  late FakeMapSource source;
  late FakeMapStock stock;

  Future<void> start(
    WidgetTester tester, {
    required int version,
    List<RecordChange> places = const [],
  }) async {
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
          ...places,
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

  FakeMapStock savedMap() => FakeMapStock([
    StoredMap(
      edition: editionOf(smallestMap, endsOn: DateTime.utc(2099)),
      state: MapState.active,
      since: DateTime.now(),
    ),
  ]);

  Future<void> tap(WidgetTester tester, String text) async {
    final button = find.text(text).last;
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  group('on the map,', () {
    setUp(() => stock = savedMap());

    testWidgets('a guest finds the nearest shelter, and shares it', (
      tester,
    ) async {
      final school = addisFrame.middle.moved(900, 0);
      await start(
        tester,
        version: 1,
        places: [
          await publishedPlace({
            'latitudeE7': school.latitudeE7,
            'longitudeE7': school.longitudeE7,
          }),
        ],
      );
      await tap(tester, 'Map');
      expect(
        // The others are examples for people who build the app.
        drawnMap(tester)
            .featuresOf('safe')
            .where(
              (it) =>
                  (it['properties']! as Map)['id'] == 'place_meskel_shelter',
            ),
        hasLength(1),
      );
      // A map does not work behind another page.
      await tap(tester, 'Help');
      expect(find.byType(DrawnMap, skipOffstage: false), findsNothing);
      await tap(tester, 'Map');

      await tap(tester, 'Mark where I am');
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.byTooltip('Closer').last);
        await tester.pumpAndSettle();
      }
      await tap(tester, 'Use this point');
      expect(find.text('Nearest safe place'), findsOneWidget);
      expect(find.text('900 m to the north'), findsOneWidget);

      await tap(tester, 'Meskel Square shelter');
      await tap(tester, 'Share this place');
      expect(device.shared.single, contains('geo:'));
      expect(pointIn(device.shared.single)!.distanceTo(school), lessThan(1));
      // Where the person is went nowhere.
      expect(pointIn(device.shared.single), isNot(addisFrame.middle));
    });

    testWidgets('the sign of a map that was just saved is there at once', (
      tester,
    ) async {
      stock = FakeMapStock();
      await start(tester, version: 1);
      await tap(tester, 'Map');
      expect(find.byType(DrawnMap), findsNothing);
      await tap(tester, 'Choose a map');
      await tap(tester, 'Save this map');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DrawnMap), findsOneWidget);
      expect(find.text('Map of Addis Ababa, 2 days old'), findsOneWidget);
    });

    testWidgets('a link of another app shows its point, and no more', (
      tester,
    ) async {
      await start(tester, version: 1);
      await tap(tester, 'Other');
      expect(find.text('New report'), findsOneWidget);
      device.links.add('geo:9.0105,38.7613?q=9.0105,38.7613(Come+here)');
      await tester.pumpAndSettle();
      expect(find.text('A position from another app'), findsOneWidget);
      expect(find.textContaining('Come'), findsNothing);
      expectSosInReach(tester, 'above a report');

      // Everything that opens from it lies above the report too.
      await tap(tester, 'Show on the map');
      expect(find.byType(DrawnMap), findsOneWidget);
      expect(drawnMap(tester).camera.latitude, closeTo(9.0105, .00001));
      await tap(tester, 'All places');
      expect(find.byType(PlacesPage), findsOneWidget);
      expectSosInReach(tester, 'above the map');

      // What somebody was doing is still there.
      for (var i = 0; i < 3; i++) {
        expect(find.text('New report'), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(find.text('New report'), findsOneWidget);
    });

    testWidgets('a link with words only asks for the numbers', (tester) async {
      await start(tester, version: 1);
      device.links.add('geo:0,0?q=Meskel+Square');
      await tester.pumpAndSettle();
      expect(find.text('This text has no position in it.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '9.01050, 38.76130');
      await tester.pumpAndSettle();
      await tap(tester, 'Find it');
      expect(find.byType(PointPage), findsOneWidget);
      await tap(tester, 'Show on the map');
      expect(find.byType(PointPage), findsNothing);
      expect(drawnMap(tester).camera.latitude, closeTo(9.0105, .00001));
    });
  });

  group('a newer map', () {
    setUp(() => stock = savedMap());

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
