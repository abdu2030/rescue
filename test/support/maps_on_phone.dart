import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';

import 'no_chance.dart';

/// The smallest map, and everything that makes it a broken one. Both sides have
/// the same.
final mapFixture =
    jsonDecode(
          File('docs/protocol/fixtures/map-file.v1.json').readAsStringSync(),
        )
        as Map<String, Object?>;

Uint8List get smallestMap =>
    base64Url.decode(base64Url.normalize(mapFixture['file']! as String));

/// A map that the phone takes, and that nobody could draw.
Uint8List mapWith(int size, {int seed = 1}) {
  final random = Random(seed);
  final file = Uint8List(size);
  for (var i = 0; i < size; i++) {
    file[i] = random.nextInt(256);
  }
  final smallest = smallestMap;
  final data = ByteData.sublistView(file);
  file.setRange(0, smallest.length, smallest);
  final tiles = data.getUint64(56, Endian.little);
  data.setUint64(64, size - tiles, Endian.little);
  return file;
}

MapEdition editionOf(
  Uint8List file, {
  String areaId = 'download_map_addis_ababa',
  String name = 'Addis Ababa',
  int version = 1,
  DateTime? madeOn,
  DateTime? endsOn,
}) => MapEdition(
  areaId: areaId,
  name: name,
  version: version,
  madeOn: madeOn ?? DateTime.utc(2026, 7, 24),
  endsOn: endsOn ?? DateTime.utc(2027, 1, 24),
  bytes: file.length,
  sha256: '${sha256.convert(file)}',
  path: 'maps/$areaId-$version.pmtiles'.replaceAll('_', '-'),
);

/// The server with the files of the maps.
class FakeMapSource implements MapSource {
  static const _partBytes = 64 * 1024;

  /// By their path.
  final files = <String, Uint8List>{};

  /// Every question, and from which byte on.
  final asked = <(String, int)>[];

  /// How many bytes each of the next answers has before the line breaks.
  final breaksAfter = <int>[];
  final problems = <MapNotLoadedException>[];

  /// Called after each part, with the length until then.
  Future<void> Function(int at)? onPart;
  Completer<void> _end = Completer();

  void offer(MapEdition edition, Uint8List file) => files[edition.path] = file;

  @override
  Stream<List<int>> read(MapEdition edition, {required int from}) async* {
    asked.add((edition.path, from));
    final ended = _end.future.then<void>(
      (_) => throw const MapNotLoadedException(),
    )..ignore();
    if (problems.isNotEmpty) throw problems.removeAt(0);
    final file = files[edition.path];
    if (file == null) throw const MapNotLoadedException(isGone: true);
    final end = breaksAfter.isEmpty
        ? file.length
        : min(from + breaksAfter.removeAt(0), file.length);
    for (var at = from; at < end; at += _partBytes) {
      final to = min(at + _partBytes, end);
      yield Uint8List.sublistView(file, at, to);
      if (onPart case final onPart?) await Future.any([onPart(to), ended]);
    }
    if (end < file.length) throw const MapNotLoadedException();
  }

  @override
  void close() {
    _end.complete();
    _end = Completer();
  }
}

/// A phone with the real rules, storage, and files, and a pretended server,
/// clock, and battery.
class MapsOnPhone {
  /// [from] and [readOffers] replace the pretended server.
  MapsOnPhone({
    DateTime? start,
    MapSource? from,
    Future<MapOffers> Function()? readOffers,
  }) : now = start ?? DateTime.utc(2026, 8, 5, 9),
       _from = from,
       _readOffers = readOffers {
    startAgain();
  }

  final MapSource? _from;
  final Future<MapOffers> Function()? _readOffers;

  DateTime now;
  DeviceReading device = const DeviceReading(
    internet: InternetAccess.working,
    isMetered: false,
    batteryPercent: 80,
    isCharging: false,
    freeBytes: 20 * 1024 * 1024 * 1024,
  );
  final offers = <MapEdition>[];
  bool knowsAll = true;
  final source = FakeMapSource();
  final database = RescueMeshDatabase.memory();
  final folder = Directory.systemTemp.createTempSync('maps-test');

  /// Thrown instead of opening the storage.
  Object? storageProblem;
  late MapStock stock;
  late MapDownloads downloads;
  late MapsController controller;

  /// As when the app is closed and opened.
  void startAgain() {
    stock = StoredMaps(database, directory: folder, clock: () => now);
    downloads = MapDownloads(
      openStock: () async => switch (storageProblem) {
        null => stock,
        final problem => throw problem,
      },
      source: _from ?? source,
      readOffers:
          _readOffers ??
          () async => (editions: [...offers], isComplete: knowsAll),
      readDevice: () async => device,
      onChange: () => controller.show(),
      clock: () => now,
      random: NoChance(),
    );
    controller = MapsController(downloads, clock: () => now);
  }

  /// The server has a map with [size] bytes, instead of another one of the area.
  MapEdition publish(
    int size, {
    int version = 1,
    String areaId = 'download_map_addis_ababa',
    String name = 'Addis Ababa',
    DateTime? madeOn,
    DateTime? endsOn,
  }) {
    final file = mapWith(size, seed: version);
    final edition = editionOf(
      file,
      version: version,
      areaId: areaId,
      name: name,
      madeOn: madeOn,
      endsOn: endsOn,
    );
    source.offer(edition, file);
    offers
      ..removeWhere((it) => it.areaId == areaId)
      ..add(edition);
    return edition;
  }

  /// Waits until nothing moves any more.
  Future<void> settle() async {
    // What ends can begin the next thing.
    for (var i = 0; i < 3; i++) {
      await downloads.ended;
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  MapArea get area => downloads.areas.single;

  /// The maps on this phone: their state and version.
  Future<Map<MapState, int>> versions([String? areaId]) async => {
    for (final map in await stock.load())
      if (areaId == null || map.areaId == areaId)
        map.state: map.edition.version,
  };

  List<File> get files => folder.listSync().whereType<File>().toList();

  Future<String?> fileOf(MapState state) async {
    final rows = await database
        .customSelect(
          "SELECT file_name FROM saved_maps WHERE state = '${state.name}'",
        )
        .get();
    return switch (rows.singleOrNull?.readNullable<String>('file_name')) {
      null => null,
      final name => p.join(folder.path, name),
    };
  }

  Future<void> close() async {
    downloads.dispose();
    controller.dispose();
    await downloads.ended;
    await database.close();
    folder.deleteSync(recursive: true);
  }
}
