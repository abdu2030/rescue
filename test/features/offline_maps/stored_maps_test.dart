import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/features/offline_maps/domain/map_file.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

import '../../support/maps_on_phone.dart';

/// Whatever happens to the files, the app shows a map that is right, or none.
void main() {
  const area = 'download_map_addis_ababa';
  late MapsOnPhone phone;

  setUp(() => phone = MapsOnPhone());
  tearDown(() => phone.close());

  Future<void> append(Uint8List bytes) =>
      phone.stock.append(area, Stream.value(bytes), onLoaded: (_) {});

  Future<Uint8List> save(int version, {int size = 5000}) async {
    final file = mapWith(size, seed: version);
    await phone.stock.begin(
      editionOf(file, version: version),
      wish: MapWish.wanted,
    );
    await append(file);
    expect(await phone.stock.activate(area), isTrue);
    return file;
  }

  Future<StoredMap> inState(MapState state) async =>
      (await phone.stock.load()).singleWhere((it) => it.state == state);

  test('a map counts only after all of it is there and right', () async {
    final file = mapWith(5000);
    await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
    await append(Uint8List.sublistView(file, 0, 4999));
    expect(await phone.stock.activate(area), isFalse);
    expect((await inState(MapState.loading)).loadedBytes, 4999);

    await append(Uint8List.sublistView(file, 4999));
    expect(await phone.stock.activate(area), isTrue);

    expect(await phone.versions(), {MapState.active: 1});
    final name = await phone.fileOf(MapState.active);
    expect(File(name!).readAsBytesSync(), file);
    // Nobody learns from the name which area somebody saved.
    expect(p.basename(name), matches(r'^map_[0-9a-f]{32}\.pmtiles$'));
  });

  group('the app can draw', () {
    test('the active map of each area, with its borders', () async {
      expect(await phone.stock.shown(), isEmpty);
      final file = await save(1);
      await save(2);
      final map = (await phone.stock.shown()).single;
      expect((map.edition.version, map.isWithdrawn), (2, false));
      expect(map.path, await phone.fileOf(MapState.active));

      final frame = frameOfMap(file, file.length)!;
      expect(map.frame.southWest, frame.southWest);
      expect(map.frame.northEast, frame.northEast);
      expect(
        (map.frame.minZoom, map.frame.maxZoom),
        (frame.minZoom, frame.maxZoom),
      );
    });

    test('nothing that is still loading, damaged, or gone', () async {
      final file = mapWith(5000);
      await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
      await append(Uint8List.sublistView(file, 0, 4999));
      expect(await phone.stock.shown(), isEmpty);
      await append(Uint8List.sublistView(file, 4999));
      await phone.stock.activate(area);

      final name = (await phone.fileOf(MapState.active))!;
      for (final broken in [<int>[], List.filled(5000, 7)]) {
        File(name).writeAsBytesSync(broken);
        expect(await phone.stock.shown(), isEmpty);
      }
      File(name).deleteSync();
      expect(await phone.stock.shown(), isEmpty);
    });

    test('a map that the server took back, with a warning', () async {
      await save(1);
      await phone.stock.withdraw(area);
      expect((await phone.stock.shown()).single.isWithdrawn, isTrue);
    });
  });

  test('a wrong byte anywhere, or another file, is never used', () async {
    await save(1);
    final good = mapWith(5000, seed: 2);
    final edition = editionOf(good, version: 2);
    final other = Uint8List.fromList(List.filled(5000, 7));
    for (final wrong in [
      for (final at in [0, 130, 2500, 4999])
        Uint8List.fromList(good)..[at] ^= 1,
      other,
    ]) {
      await phone.stock.begin(edition, wish: MapWish.wanted);
      await append(wrong);
      expect(await phone.stock.activate(area), isFalse);
      expect((await inState(MapState.active)).edition.version, 1);
    }
  });

  test('a file with the right hash is not used when it is no map', () async {
    final text = Uint8List.fromList(List.filled(5000, 7));
    await phone.stock.begin(editionOf(text), wish: MapWish.wanted);
    await append(text);
    expect(await phone.stock.activate(area), isFalse);
  });

  test('not even a mistake in the app can use half of a map', () async {
    final file = mapWith(5000);
    await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
    await append(Uint8List.sublistView(file, 0, 4000));
    await expectLater(
      phone.database.customStatement("UPDATE saved_maps SET state = 'active'"),
      throwsA(anything),
    );
  });

  test('the map before stays, and its file goes with the next one', () async {
    await save(1);
    await save(2);
    expect(await phone.versions(), {MapState.active: 2, MapState.earlier: 1});
    expect(phone.files, hasLength(2));
    await save(3);
    expect(await phone.versions(), {MapState.active: 3, MapState.earlier: 2});
    expect(phone.files, hasLength(2));
  });

  test('going back shows the map before, and remembers the other', () async {
    final first = await save(1);
    await save(2);

    expect(await phone.stock.goBack(area), isTrue);

    expect(await phone.versions(), {MapState.active: 1, MapState.returned: 2});
    final name = await phone.fileOf(MapState.active);
    expect(File(name!).readAsBytesSync(), first);
    expect(phone.files, hasLength(1));
    expect(await phone.stock.goBack(area), isFalse);
  });

  test('there is no way back to a damaged map', () async {
    await save(1);
    await save(2);
    final earlier = File((await phone.fileOf(MapState.earlier))!);
    earlier.writeAsBytesSync(earlier.readAsBytesSync()..[3000] ^= 1);

    expect(await phone.stock.goBack(area), isFalse);
    expect(await phone.versions(), {MapState.active: 2});
  });

  test('what came before an error stays', () async {
    final file = mapWith(5000);
    await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
    Stream<List<int>> broken() async* {
      yield Uint8List.sublistView(file, 0, 3000);
      throw const MapNotLoadedException();
    }

    final seen = <int>[];
    await expectLater(
      phone.stock.append(area, broken(), onLoaded: seen.add),
      throwsA(isA<MapNotLoadedException>()),
    );

    expect(seen, [3000]);
    expect((await inState(MapState.loading)).loadedBytes, 3000);
  });

  test('every 4 MB it is noted what is safe', () async {
    const mb = 1024 * 1024;
    final file = mapWith(6 * mb);
    await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
    final noted = <int>[];
    Stream<List<int>> parts() async* {
      for (var at = 0; at < file.length; at += mb) {
        yield Uint8List.sublistView(file, at, at + mb);
        noted.add((await inState(MapState.loading)).loadedBytes ~/ mb);
      }
    }

    await phone.stock.append(area, parts(), onLoaded: (_) {});
    expect(noted, [0, 0, 0, 4, 4, 4]);
    expect((await inState(MapState.loading)).loadedBytes, file.length);
  });

  group('after a sudden end', () {
    /// As much as was noted, and [written] bytes in the file.
    Future<Uint8List> stop({required int noted, required int written}) async {
      final file = mapWith(5000);
      await phone.stock.begin(editionOf(file), wish: MapWish.wanted);
      await append(Uint8List.sublistView(file, 0, noted));
      // The end was not written, or it was something else.
      File((await phone.fileOf(MapState.loading))!).writeAsBytesSync([
        ...file.take(noted < written ? noted : written),
        ...List.filled(written > noted ? written - noted : 0, 9),
      ]);
      phone.startAgain();
      return file;
    }

    for (final (noted, written, counts) in [
      (3000, 3500, 3000),
      (3000, 2000, 2000),
      (3000, 0, 0),
      // Longer than the whole map.
      (3000, 9000, 3000),
    ]) {
      test('with $noted noted and $written written bytes', () async {
        final file = await stop(noted: noted, written: written);
        expect((await inState(MapState.loading)).loadedBytes, counts);
        await append(Uint8List.sublistView(file, counts));
        expect(await phone.stock.activate(area), isTrue);
      });
    }

    test('the file is gone', () async {
      await stop(noted: 3000, written: 3000);
      File((await phone.fileOf(MapState.loading))!).deleteSync();
      expect((await inState(MapState.loading)).loadedBytes, 0);
    });

    test('files that belong to nothing are deleted', () async {
      await save(1);
      File(p.join(phone.folder.path, 'map_x.pmtiles')).writeAsStringSync('x');
      phone.startAgain();
      await phone.stock.load();
      expect(phone.files, hasLength(1));
    });
  });

  group('when the map of an area is damaged on the phone', () {
    Future<void> damage(MapState state, {bool isGone = false}) async {
      final file = File((await phone.fileOf(state))!);
      isGone ? file.deleteSync() : file.writeAsBytesSync([1, 2, 3]);
    }

    test('the one before is shown again', () async {
      await save(1);
      await save(2);
      await damage(MapState.active);
      phone.startAgain();
      expect(await phone.versions(), {MapState.active: 1});
      expect(phone.files, hasLength(1));
    });

    test('without one before, the phone loads it again', () async {
      await save(1);
      await damage(MapState.active, isGone: true);
      phone.startAgain();
      final map = (await phone.stock.load()).single;
      expect((map.state, map.loadedBytes), (MapState.loading, 0));
      expect((map.isRetry, map.wish), (true, MapWish.wanted));
    });

    test('the one before is checked too', () async {
      await save(1);
      await save(2);
      await damage(MapState.active);
      await damage(MapState.earlier);
      phone.startAgain();
      expect(await phone.versions(), {MapState.loading: 2});
    });
  });

  test('a map that was taken back stays, and what loads does not', () async {
    await save(1);
    final news = mapWith(5000, seed: 2);
    await phone.stock.begin(editionOf(news, version: 2), wish: MapWish.wanted);
    await append(news);

    await phone.stock.withdraw(area);

    expect(await phone.versions(), {MapState.active: 1, MapState.withdrawn: 1});
    expect(phone.files, hasLength(1));
  });

  test('deleting leaves nothing of the area, and all of the others', () async {
    await save(1);
    await save(2);
    final file = mapWith(5000);
    final other = editionOf(file, areaId: 'download_map_adama');
    await phone.stock.begin(other, wish: MapWish.paused);
    await phone.stock.append(
      other.areaId,
      Stream.value(file),
      onLoaded: (_) {},
    );

    await phone.stock.remove(area);

    final left = (await phone.stock.load()).single;
    expect((left.areaId, left.wish), (other.areaId, MapWish.paused));
    expect(phone.files, hasLength(1));
  });
}
