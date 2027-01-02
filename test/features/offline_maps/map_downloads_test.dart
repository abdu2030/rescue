import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/maps_on_phone.dart';

const _mb = 1024 * 1024;

/// What the phone loads, when, and what it does when something goes wrong.
void main() {
  const area = 'download_map_addis_ababa';
  late MapsOnPhone phone;
  late FakeMapSource source;

  setUp(() {
    phone = MapsOnPhone();
    source = phone.source;
  });
  tearDown(() => phone.close());

  DeviceReading reading({
    InternetAccess internet = InternetAccess.working,
    bool? isMetered = false,
    int batteryPercent = 80,
    bool isCharging = false,
    int freeBytes = 20 * 1024 * _mb,
  }) => DeviceReading(
    internet: internet,
    isMetered: isMetered,
    batteryPercent: batteryPercent,
    isCharging: isCharging,
    freeBytes: freeBytes,
  );

  Future<void> change(DeviceReading device) async {
    phone.device = device;
    phone.downloads.internetChanged();
    await phone.settle();
  }

  Future<void> openApp() async {
    phone.downloads.turn(isOn: true);
    await phone.settle();
  }

  Future<void> load({String areaId = area, bool alsoMobile = false}) async {
    await phone.downloads.load(areaId, alsoMobile: alsoMobile);
    await phone.settle();
  }

  /// The first version is saved.
  Future<void> save() async {
    phone.publish(200000);
    await openApp();
    await load();
    expect(await phone.versions(), {MapState.active: 1});
    source.asked.clear();
  }

  test('nothing is loaded before somebody asks for it', () async {
    final offer = phone.publish(200000);
    await openApp();

    expect(source.asked, isEmpty);
    expect(phone.area.isOnPhone, isFalse);
    expect(phone.area.update, offer);

    await load();

    expect(source.asked, [(offer.path, 0)]);
    expect(phone.area.active!.sha256, offer.sha256);
    expect(phone.area.update, isNull);
    expect(phone.area.loading, isNull);
  });

  group('a broken line', () {
    test('goes on where it stopped', () async {
      final offer = phone.publish(300000);
      source.breaksAfter.addAll([100000, 120000]);
      await openApp();
      await load();
      expect(phone.area.hold, MapHold.server);
      expect(phone.area.loading!.loadedBytes, 100000);
      expect(
        phone.downloads.nextTryAt,
        phone.now.add(const Duration(seconds: 15)),
      );

      // The person presses "go on", and then the network comes back.
      await load();
      await change(reading(internet: InternetAccess.none));
      expect(phone.area.hold, MapHold.internet);
      await change(reading());

      expect(source.asked, [
        (offer.path, 0),
        (offer.path, 100000),
        (offer.path, 220000),
      ]);
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('goes on after the app was closed', () async {
      final offer = phone.publish(300000);
      source.breaksAfter.add(100000);
      await openApp();
      await load();
      phone.downloads.dispose();
      await phone.downloads.ended;

      phone.startAgain();
      await openApp();

      expect(source.asked.last, (offer.path, 100000));
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('is asked again later each time, and not at once', () async {
      phone.publish(300000);
      source.breaksAfter.addAll([0, 0]);
      await openApp();
      await load();
      for (var i = 0; i < 5; i++) {
        phone.downloads.offersChanged();
        await phone.settle();
      }
      expect(source.asked, hasLength(1));
    });

    test('waits as long as the server asks', () async {
      phone.publish(300000);
      source.problems.add(
        const MapNotLoadedException(comeAgainAfter: Duration(minutes: 7)),
      );
      await openApp();
      await load();
      expect(
        phone.downloads.nextTryAt,
        phone.now.add(const Duration(minutes: 7)),
      );
    });

    test('waits long for a file that the server does not have', () async {
      final offer = phone.publish(300000);
      source.files.remove(offer.path);
      await openApp();
      await load();
      expect(
        phone.downloads.nextTryAt,
        phone.now.add(const Duration(minutes: 15)),
      );
    });
  });

  group('a damaged file', () {
    /// The server gives something else with the same length.
    void damage(MapEdition offer) =>
        source.files[offer.path] = Uint8List.fromList(source.files[offer.path]!)
          ..[1000] ^= 1;

    test('is loaded once more, and then given up', () async {
      final offer = phone.publish(300000);
      damage(offer);
      await openApp();
      await load();

      expect(source.asked, [(offer.path, 0), (offer.path, 0)]);
      expect(await phone.versions(), {MapState.damaged: 1});
      expect(phone.files, isEmpty);
      expect(phone.area.refused!.state, MapState.damaged);
      expect(phone.area.update, offer);

      phone.downloads.offersChanged();
      await phone.settle();
      expect(source.asked, hasLength(2));
    });

    test('leaves the saved map as it is', () async {
      await save();
      damage(phone.publish(300000, version: 2));
      phone.downloads.offersChanged();
      await phone.settle();

      expect(source.asked, hasLength(2));
      expect(await phone.versions(), {MapState.active: 1, MapState.damaged: 2});
      expect(phone.files, hasLength(1));
    });

    test('can be loaded again by hand, or as the next version', () async {
      final offer = phone.publish(300000);
      final good = source.files[offer.path]!;
      damage(offer);
      await openApp();
      await load();

      source.files[offer.path] = good;
      await load();
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('does not cost mobile data twice', () async {
      damage(phone.publish(300000));
      phone.device = reading(isMetered: true);
      await openApp();
      await load(alsoMobile: true);

      expect(source.asked, hasLength(1));
      expect(phone.area.hold, MapHold.wifi);
      expect(phone.area.loading!.isRetry, isTrue);
    });
  });

  group('mobile data', () {
    for (final isMetered in [true, null]) {
      test('is used only when allowed (metered: $isMetered)', () async {
        phone.publish(300000);
        phone.device = reading(isMetered: isMetered);
        await openApp();
        expect(await phone.downloads.wouldCostMoney, isTrue);
        await load();
        expect(source.asked, isEmpty);
        expect(phone.area.hold, MapHold.wifi);

        await load(alsoMobile: true);
        expect(await phone.versions(), {MapState.active: 1});
      });
    }

    test('does not go on by itself what began on Wi-Fi', () async {
      phone.publish(300000);
      source.breaksAfter.add(100000);
      await openApp();
      await load();
      await change(reading(internet: InternetAccess.none));
      await change(reading(isMetered: true));
      expect(source.asked, hasLength(1));
      expect(phone.area.hold, MapHold.wifi);

      await change(reading());
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('is allowed for one file, and not for the next version', () async {
      phone.publish(300000);
      phone.device = reading(isMetered: true);
      source.breaksAfter.add(100000);
      await openApp();
      await load(alsoMobile: true);

      phone.publish(900000, version: 2);
      phone.downloads.offersChanged();
      await phone.settle();

      expect(phone.area.loading!.edition.version, 2);
      expect(phone.area.loading!.loadedBytes, 0);
      expect(phone.area.hold, MapHold.wifi);
    });

    test('costs nothing without internet', () async {
      phone.device = reading(internet: InternetAccess.none, isMetered: null);
      expect(await phone.downloads.wouldCostMoney, isFalse);
    });
  });

  group('battery and room', () {
    for (final (name, device, hold) in [
      ('an empty battery', reading(batteryPercent: 9), MapHold.battery),
      (
        'an empty battery that is charged',
        reading(batteryPercent: 9, isCharging: true),
        null,
      ),
      ('a low battery', reading(batteryPercent: 15), null),
      ('too little room', reading(freeBytes: 200 * _mb), MapHold.room),
      ('just enough room', reading(freeBytes: 201 * _mb), null),
    ]) {
      test('$name: a wanted map ${hold == null ? 'loads' : 'waits'}', () async {
        phone.publish(300000);
        phone.device = device;
        await openApp();
        await load();
        expect(phone.area.hold, hold);
        expect(source.asked, hasLength(hold == null ? 1 : 0));
      });
    }

    for (final (name, device) in [
      ('a low battery', reading(batteryPercent: 15)),
      ('little room', reading(freeBytes: 500 * _mb)),
      ('mobile data', reading(isMetered: true)),
      ('no internet', reading(internet: InternetAccess.none)),
    ]) {
      test('$name: an update does not even begin', () async {
        await save();
        phone.publish(300000, version: 2);
        await change(device);
        expect(source.asked, isEmpty);
        expect(await phone.versions(), {MapState.active: 1});
        expect(phone.area.update!.version, 2);

        await change(reading());
        expect(await phone.versions(), {
          MapState.active: 2,
          MapState.earlier: 1,
        });
      });
    }

    test('are looked at while a map loads', () async {
      phone.publish(9 * _mb);
      source.onPart = (at) async {
        if (at == _mb) phone.device = reading(batteryPercent: 9);
      };
      await openApp();
      await load();
      expect(phone.area.hold, MapHold.battery);
      expect(phone.area.loading!.loadedBytes, 4 * _mb);
    });

    test('the map before makes room for a new one', () async {
      await save();
      phone.publish(200000, version: 2);
      phone.downloads.offersChanged();
      await phone.settle();
      expect(await phone.versions(), {MapState.active: 2, MapState.earlier: 1});

      phone.publish(200000, areaId: 'download_map_adama', name: 'Adama');
      phone.device = reading(freeBytes: 200 * _mb);
      await load(areaId: 'download_map_adama');

      expect(await phone.versions(area), {MapState.active: 2});
      expect(phone.downloads.areas.first.hold, MapHold.room);
    });
  });

  group('an update', () {
    test('comes by itself while the app is open, and keeps the old', () async {
      await save();
      phone.publish(300000, version: 2);
      late Map<MapState, int> during;
      source.onPart = (_) async => during = await phone.versions();
      phone.downloads.offersChanged();
      await phone.settle();

      expect(during, {MapState.active: 1, MapState.loading: 2});
      expect(await phone.versions(), {MapState.active: 2, MapState.earlier: 1});
    });

    test('does not come while the app is closed', () async {
      await save();
      phone.downloads.turn(isOn: false);
      phone.publish(300000, version: 2);
      phone.downloads.offersChanged();
      await phone.settle();
      expect(source.asked, isEmpty);
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('that broke goes on when the app is open again', () async {
      await save();
      final update = phone.publish(300000, version: 2);
      source.breaksAfter.add(100000);
      phone.downloads.offersChanged();
      await phone.settle();
      phone.downloads.turn(isOn: false);
      await change(reading(internet: InternetAccess.none));
      await change(reading());
      expect(source.asked, hasLength(1));

      await openApp();
      expect(source.asked.last, (update.path, 100000));
      expect(await phone.versions(), {MapState.active: 2, MapState.earlier: 1});
    });

    test('is none when the version is older', () async {
      phone.publish(200000, version: 5);
      await openApp();
      await load();
      phone.publish(300000, version: 4);
      phone.downloads.offersChanged();
      await phone.settle();
      expect(await phone.versions(), {MapState.active: 5});
      expect(phone.area.update, isNull);
    });

    test('replaces what is loading', () async {
      phone.publish(300000);
      source.breaksAfter.add(100000);
      await openApp();
      await load();
      final next = phone.publish(250000, version: 2);
      await change(reading(internet: InternetAccess.none));
      await change(reading());

      expect(source.asked.last, (next.path, 0));
      expect(await phone.versions(), {MapState.active: 2});
      expect(phone.files, hasLength(1));
    });

    test('the map before goes after a week', () async {
      await save();
      phone.publish(300000, version: 2);
      phone.downloads.offersChanged();
      await phone.settle();

      phone.now = phone.now.add(const Duration(days: 6, hours: 23));
      phone.downloads.offersChanged();
      await phone.settle();
      expect(phone.area.earlier!.version, 1);

      phone.now = phone.now.add(const Duration(hours: 1));
      phone.downloads.offersChanged();
      await phone.settle();
      expect(phone.area.earlier, isNull);
      expect(phone.files, hasLength(1));
    });
  });

  test('a version that somebody went back from does not return', () async {
    await save();
    phone.publish(300000, version: 2);
    phone.downloads.offersChanged();
    await phone.settle();

    await phone.downloads.goBack(area);
    await phone.settle();
    expect(phone.area.active!.version, 1);
    expect(phone.area.refused!.state, MapState.returned);
    expect(source.asked, hasLength(1));

    // The next one may be better.
    phone.publish(300000, version: 3);
    phone.downloads.offersChanged();
    await phone.settle();
    expect(phone.area.active!.version, 3);
    expect(phone.area.refused, isNull);
  });

  group('days', () {
    test('a map that ended is not loaded, and a saved one stays', () async {
      await save();
      phone.publish(300000, version: 2, endsOn: DateTime.utc(2026, 9, 1));
      phone.now = DateTime.utc(2026, 9, 1, 23);
      expect(phone.offers.single.hasEnded(phone.now), isFalse);
      phone.now = DateTime.utc(2026, 9, 2);
      phone.downloads.offersChanged();
      await phone.settle();
      await load();

      expect(source.asked, isEmpty);
      expect(phone.area.update, isNull);
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('a phone without the right date can load a map', () async {
      phone.now = DateTime.utc(2015);
      final offer = phone.publish(300000);
      expect(
        (offer.hasEnded(phone.now), offer.isOld(phone.now)),
        (false, false),
      );
      await openApp();
      await load();
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('a map is old after 30 days', () {
      final offer = phone.publish(300000, madeOn: DateTime.utc(2026, 7, 24));
      expect(offer.isOld(DateTime.utc(2026, 8, 22, 23)), isFalse);
      expect(offer.isOld(DateTime.utc(2026, 8, 23)), isTrue);
    });
  });

  group('a map that the server took back', () {
    setUp(() async {
      await save();
      phone.offers.clear();
    });

    Future<void> look() async {
      phone.downloads.offersChanged();
      await phone.settle();
    }

    test('stays for a week with a warning', () async {
      final learned = phone.now;
      await look();
      expect(phone.area.withdrawnAt, learned);
      expect(phone.area.active!.version, 1);

      phone.now = learned.add(const Duration(days: 6, hours: 23));
      await look();
      expect(phone.area.withdrawnAt, learned);

      phone.now = learned.add(const Duration(days: 7));
      await look();
      expect(phone.downloads.areas, isEmpty);
      expect(phone.files, isEmpty);
    });

    test('is good again when the server has it again', () async {
      await look();
      phone.publish(200000);
      await look();
      expect(phone.area.withdrawnAt, isNull);
      expect(source.asked, isEmpty);
    });

    test('is not taken back while the list has more', () async {
      phone.knowsAll = false;
      await look();
      expect(phone.area.withdrawnAt, isNull);
    });

    test('goes at once when it was only loading', () async {
      phone.publish(300000, areaId: 'download_map_adama', name: 'Adama');
      source.breaksAfter.add(100000);
      await load(areaId: 'download_map_adama');
      phone.offers.clear();
      await look();
      expect(phone.area.id, area);
      expect(phone.files, hasLength(1));
    });
  });

  group('what a person does', () {
    /// A map of which the first part came, and the rest hangs.
    Future<void> begin() async {
      phone.publish(300000);
      final reached = Completer<void>();
      source.onPart = (_) {
        if (!reached.isCompleted) reached.complete();
        return Future.delayed(const Duration(milliseconds: 20));
      };
      await openApp();
      await phone.downloads.load(area, alsoMobile: false);
      await reached.future;
      source.onPart = null;
    }

    test('pausing keeps the part, and going on uses it', () async {
      await begin();
      await phone.downloads.pause(area);
      await phone.settle();
      expect(phone.area.hold, MapHold.paused);
      final part = phone.area.loading!.loadedBytes;
      expect(part, greaterThan(0));
      phone.downloads.offersChanged();
      await phone.settle();
      expect(source.asked, hasLength(1));

      await load();
      expect(source.asked.last.$2, part);
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('does not wait for a line on which nothing arrives', () async {
      phone.publish(300000);
      final reached = Completer<void>();
      source.onPart = (_) {
        if (!reached.isCompleted) reached.complete();
        return Completer<void>().future;
      };
      await openApp();
      await phone.downloads.load(area, alsoMobile: false);
      await reached.future;
      await phone.downloads
          .pause(area)
          .timeout(const Duration(seconds: 5), onTimeout: () => fail('waits'));
      expect(phone.area.hold, MapHold.paused);
      expect(phone.area.loading!.loadedBytes, greaterThan(0));
    });

    test('stopping deletes the part', () async {
      await begin();
      await phone.downloads.stop(area);
      await phone.settle();
      expect(phone.area.isOnPhone, isFalse);
      expect(phone.files, isEmpty);
    });

    test('stopping an update keeps the map', () async {
      await save();
      phone.publish(300000, version: 2);
      source.breaksAfter.add(100000);
      phone.downloads.offersChanged();
      await phone.settle();
      await phone.downloads.stop(area);
      expect(phone.area.active!.version, 1);
      expect(phone.files, hasLength(1));
    });

    test('deleting counts, and does not bring the map back', () async {
      await save();
      await phone.downloads.remove(area);
      await phone.settle();
      phone.downloads.offersChanged();
      await phone.settle();
      expect(phone.area.isOnPhone, isFalse);
      expect(source.asked, isEmpty);
      expect(phone.files, isEmpty);
    });

    test('goes on behind other apps, also after a break', () async {
      await begin();
      phone.downloads.turn(isOn: false);
      await phone.settle();
      expect(await phone.versions(), {MapState.active: 1});

      phone.publish(300000, version: 2);
      source.breaksAfter.add(100000);
      await load();
      await change(reading(internet: InternetAccess.none));
      await change(reading());
      expect(await phone.versions(), {MapState.active: 2, MapState.earlier: 1});
    });
  });

  test('one map after the other, and wanted ones before updates', () async {
    await save();
    final update = phone.publish(300000, version: 2);
    final gondar = phone.publish(
      300000,
      areaId: 'download_map_gondar',
      name: 'Gondar',
    );
    final holds = <List<MapHold?>>[];
    source.onPart = (_) async =>
        holds.add([for (final it in phone.downloads.areas) it.hold]);
    source.breaksAfter.add(0);
    phone.downloads.offersChanged();
    await phone.settle();
    phone.now = phone.now.add(const Duration(seconds: 5));
    await load(areaId: gondar.areaId);

    expect(source.asked, [
      (update.path, 0),
      (gondar.path, 0),
      (update.path, 0),
    ]);
    expect(holds.first, [MapHold.turn, null]);
  });

  group('the storage', () {
    test('that does not open is a problem, and no end', () async {
      phone.publish(300000);
      phone.storageProblem = const FileSystemException('full');
      await openApp();
      expect(phone.downloads.hasFailed, isTrue);

      phone.storageProblem = null;
      await load();
      expect(phone.downloads.hasFailed, isFalse);
      expect(await phone.versions(), {MapState.active: 1});
    });

    test('that is full in the middle keeps what it has', () async {
      phone.publish(300000);
      await openApp();
      phone.folder.deleteSync(recursive: true);
      // Nothing can be written where a file is in the way.
      File(phone.folder.path).writeAsStringSync('');
      await load();
      expect(phone.downloads.hasFailed, isTrue);
      expect(await phone.versions(), {MapState.loading: 1});

      File(phone.folder.path).deleteSync();
      phone.folder.createSync();
      await load();
      expect(await phone.versions(), {MapState.active: 1});
    });
  });

  test('shows how far it came', () async {
    phone.publish(_mb);
    final seen = <int>[];
    phone.controller.addListener(() {
      if (phone.downloads.areas.firstOrNull?.loading case final it?) {
        seen.add(it.loadedBytes);
      }
    });
    await openApp();
    await load();
    expect(seen.toSet().length, greaterThan(10));
    expect([...seen]..sort(), seen);
  });
}
