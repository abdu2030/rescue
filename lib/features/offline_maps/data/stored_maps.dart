import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../../core/identifiers/opaque_id.dart';
import '../../../core/persistence/local_database.dart';
import '../../../core/protocol/canonical_json.dart';
import '../domain/map_edition.dart';
import '../domain/map_file.dart';
import '../domain/map_stock.dart';
import '../domain/shown_map.dart';

/// Keeps the files of the maps in a folder, and what each one is for in the
/// encrypted storage.
///
/// A file never gets another name. Only the storage says which one is shown, and
/// it changes that in one transaction. So whenever the phone goes off, there is
/// the map before or the one after, and never half of one.
class StoredMaps implements MapStock {
  StoredMaps(
    this._database, {
    required Directory directory,
    DateTime Function() clock = DateTime.now,
  }) : _directory = directory,
       _clock = clock;

  /// What is loaded after the last note is loaded again when the phone goes off.
  static const _notedEvery = 4 * 1024 * 1024;

  final RescueMeshDatabase _database;
  final Directory _directory;
  final DateTime Function() _clock;
  Future<void>? _comparing;

  @override
  Future<List<StoredMap>> load() async {
    await (_comparing ??= _compareWithFolder());
    return [for (final row in await _rows()) _mapIn(row)];
  }

  @override
  Future<List<ShownMap>> shown() async {
    final maps = await load();
    final rows = await _rows();
    final withdrawn = {
      for (final map in maps)
        if (map.state == MapState.withdrawn) map.areaId,
    };
    return [
      for (final row in rows)
        if (_mapIn(row) case final map when map.state == MapState.active)
          // A file that is broken now waits for the next start.
          if (await _frameOf(row) case final frame?)
            ShownMap(
              edition: map.edition,
              path: _fileOf(row)!.path,
              frame: frame,
              isWithdrawn: withdrawn.contains(map.areaId),
            ),
    ];
  }

  @override
  Future<void> begin(
    MapEdition edition, {
    required MapWish wish,
    bool isRetry = false,
  }) async {
    await _database.transaction(() async {
      for (final state in [
        MapState.loading,
        MapState.damaged,
        MapState.returned,
      ]) {
        await _delete(edition.areaId, state);
      }
      await _insert(
        edition,
        MapState.loading,
        fileName: '${newOpaqueId('map')}.pmtiles',
        wish: wish,
        isRetry: isRetry,
      );
    });
    await _deleteLeftFiles();
  }

  @override
  Future<void> want(String areaId, MapWish wish) => _database.customUpdate(
    'UPDATE saved_maps SET wish = ? WHERE area_id = ? AND state = ?',
    variables: [
      Variable.withString(wish.name),
      Variable.withString(areaId),
      Variable.withString(MapState.loading.name),
    ],
  );

  @override
  Future<void> append(
    String areaId,
    Stream<List<int>> bytes, {
    required void Function(int loadedBytes) onLoaded,
  }) async {
    final row = await _row(areaId, MapState.loading);
    if (row == null) return;
    var loaded = row.read<int>('loaded_bytes');
    var noted = loaded;
    await _directory.create(recursive: true);
    final writer = await _fileOf(row)!.open(mode: FileMode.append);
    Future<void> note() async {
      await writer.flush();
      await _database.customUpdate(
        'UPDATE saved_maps SET loaded_bytes = ? WHERE file_name = ?',
        variables: [
          Variable.withInt(loaded),
          Variable.withString(row.read('file_name')),
        ],
      );
      noted = loaded;
    }

    try {
      // After a sudden end there may be more than what was noted.
      await writer.truncate(loaded);
      await writer.setPosition(loaded);
      try {
        await for (final part in bytes) {
          await writer.writeFrom(part);
          loaded += part.length;
          onLoaded(loaded);
          if (loaded - noted >= _notedEvery) await note();
        }
      } finally {
        if (loaded > noted) await note();
      }
    } finally {
      await writer.close();
    }
  }

  @override
  Future<bool> activate(String areaId) async {
    final row = await _row(areaId, MapState.loading);
    if (row == null || !await _isWhole(row)) return false;
    await _database.transaction(() async {
      for (final state in MapState.values) {
        if (state == MapState.loading || state == MapState.active) continue;
        await _delete(areaId, state);
      }
      await _move(areaId, MapState.active, MapState.earlier);
      await _move(areaId, MapState.loading, MapState.active);
    });
    await _deleteLeftFiles();
    return true;
  }

  @override
  Future<void> refuse(String areaId) =>
      _giveUp(areaId, MapState.loading, MapState.damaged);

  @override
  Future<bool> goBack(String areaId) async {
    final row = await _row(areaId, MapState.earlier);
    if (row == null) return false;
    if (!await _isWhole(row)) {
      await remove(areaId, only: MapState.earlier);
      return false;
    }
    await _database.transaction(() async {
      await _replaceByNote(areaId, MapState.active, MapState.returned);
      await _move(areaId, MapState.earlier, MapState.active);
    });
    await _deleteLeftFiles();
    return true;
  }

  @override
  Future<void> withdraw(String areaId) async {
    await _database.transaction(() async {
      final active = await _row(areaId, MapState.active);
      await _delete(areaId, MapState.loading);
      if (active == null) return;
      await _insert(_mapIn(active).edition, MapState.withdrawn);
    });
    await _deleteLeftFiles();
  }

  @override
  Future<void> remove(String areaId, {MapState? only}) async {
    await _database.transaction(() async {
      for (final state in only == null ? MapState.values : [only]) {
        await _delete(areaId, state);
      }
    });
    await _deleteLeftFiles();
  }

  Future<void> _giveUp(String areaId, MapState from, MapState to) async {
    await _database.transaction(() => _replaceByNote(areaId, from, to));
    await _deleteLeftFiles();
  }

  /// What is left is the number of its version, so that the phone does not load
  /// it again by itself.
  Future<void> _replaceByNote(String areaId, MapState from, MapState to) async {
    final row = await _row(areaId, from);
    if (row == null) return;
    await _delete(areaId, from);
    await _delete(areaId, to);
    await _insert(_mapIn(row).edition, to);
  }

  /// Once for each start: after the phone went off in the middle of something, or
  /// lost what it had written.
  Future<void> _compareWithFolder() async {
    for (final row in await _rows()) {
      final map = _mapIn(row);
      switch (map.state) {
        case MapState.loading:
          final length = await _lengthOf(row);
          if (length >= map.loadedBytes) continue;
          await _database.customUpdate(
            'UPDATE saved_maps SET loaded_bytes = ? WHERE file_name = ?',
            variables: [
              Variable.withInt(length),
              Variable.withString(row.read('file_name')),
            ],
          );
        case MapState.earlier when !await _seemsWhole(row):
          await _delete(map.areaId, MapState.earlier);
        case MapState.active when !await _seemsWhole(row):
          await _replaceBroken(map);
        case _:
          break;
      }
    }
    await _deleteLeftFiles();
  }

  /// The map before is better than none. Without one, the phone loads the same
  /// map again, because somebody wanted to have it.
  Future<void> _replaceBroken(StoredMap map) async {
    final earlier = await _row(map.areaId, MapState.earlier);
    final isThere = earlier != null && await _isWhole(earlier);
    await _database.transaction(() async {
      await _delete(map.areaId, MapState.active);
      if (isThere) {
        await _move(map.areaId, MapState.earlier, MapState.active);
        return;
      }
      await _delete(map.areaId, MapState.earlier);
      if (await _row(map.areaId, MapState.loading) != null) return;
      await _insert(
        map.edition,
        MapState.loading,
        fileName: '${newOpaqueId('map')}.pmtiles',
        wish: MapWish.wanted,
        isRetry: true,
      );
    });
  }

  Future<int> _lengthOf(QueryRow row) async {
    try {
      return await _fileOf(row)!.length();
    } on FileSystemException {
      return 0;
    }
  }

  /// A quick look, without reading all of it.
  Future<bool> _seemsWhole(QueryRow row) async => await _frameOf(row) != null;

  Future<MapFrame?> _frameOf(QueryRow row) async {
    final file = _fileOf(row)!;
    final bytes = row.read<int>('bytes');
    if (await _lengthOf(row) != bytes) return null;
    try {
      final reader = await file.open();
      try {
        return frameOfMap(await reader.read(mapHeadBytes), bytes);
      } finally {
        await reader.close();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// Compares every byte with what the server described.
  Future<bool> _isWhole(QueryRow row) async {
    if (!await _seemsWhole(row)) return false;
    final path = _fileOf(row)!.path;
    final hash = await Isolate.run(() => _hashOf(path));
    return hash == _mapIn(row).edition.sha256;
  }

  /// A row that is gone leaves its file behind.
  Future<void> _deleteLeftFiles() async {
    if (!await _directory.exists()) return;
    final known = {
      for (final row in await _rows()) row.readNullable<String>('file_name'),
    };
    await for (final entry in _directory.list()) {
      if (entry is! File || known.contains(p.basename(entry.path))) continue;
      try {
        await entry.delete();
      } on FileSystemException catch (error) {
        // The next change or start tries again.
        developer.log(
          'A file of a map could not be deleted',
          name: 'rescuemesh.maps',
          error: error.runtimeType,
        );
      }
    }
  }

  Future<void> _insert(
    MapEdition edition,
    MapState state, {
    String? fileName,
    MapWish wish = MapWish.wanted,
    bool isRetry = false,
  }) => _database.customStatement(
    '''
      INSERT INTO saved_maps
        (area_id, state, edition_json, file_name, bytes, wish, is_retry, since)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      edition.areaId,
      state.name,
      canonicalizeJson(edition.toJson()),
      fileName,
      edition.bytes,
      wish.name,
      isRetry ? 1 : 0,
      _clock().toUtc().toIso8601String(),
    ],
  );

  Future<void> _move(String areaId, MapState from, MapState to) =>
      _database.customStatement(
        '''
          UPDATE saved_maps SET state = ?, since = ?, is_retry = 0
          WHERE area_id = ? AND state = ?
        ''',
        [to.name, _clock().toUtc().toIso8601String(), areaId, from.name],
      );

  Future<void> _delete(String areaId, MapState state) =>
      _database.customStatement(
        'DELETE FROM saved_maps WHERE area_id = ? AND state = ?',
        [areaId, state.name],
      );

  Future<List<QueryRow>> _rows() => _database
      .customSelect('SELECT * FROM saved_maps ORDER BY area_id, state')
      .get();

  Future<QueryRow?> _row(String areaId, MapState state) => _database
      .customSelect(
        'SELECT * FROM saved_maps WHERE area_id = ? AND state = ?',
        variables: [
          Variable.withString(areaId),
          Variable.withString(state.name),
        ],
      )
      .getSingleOrNull();

  File? _fileOf(QueryRow row) =>
      switch (row.readNullable<String>('file_name')) {
        null => null,
        final name => File(p.join(_directory.path, name)),
      };

  static StoredMap _mapIn(QueryRow row) => StoredMap(
    edition: MapEdition.fromJson(
      jsonDecode(row.read('edition_json')) as Map<String, Object?>,
    ),
    state: MapState.values.byName(row.read('state')),
    since: DateTime.parse(row.read('since')),
    wish: MapWish.values.byName(row.read('wish')),
    loadedBytes: row.read('loaded_bytes'),
    isRetry: row.read<int>('is_retry') == 1,
  );
}

/// Null when the file cannot be read.
String? _hashOf(String path) {
  final result = _Result();
  final hasher = sha256.startChunkedConversion(result);
  try {
    final reader = File(path).openSync();
    try {
      final part = Uint8List(1024 * 1024);
      for (
        var length = reader.readIntoSync(part);
        length > 0;
        length = reader.readIntoSync(part)
      ) {
        hasher.add(Uint8List.sublistView(part, 0, min(length, part.length)));
      }
    } finally {
      reader.closeSync();
    }
  } on FileSystemException {
    return null;
  }
  hasher.close();
  return result.digest.toString();
}

class _Result implements Sink<Digest> {
  late final Digest digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}
