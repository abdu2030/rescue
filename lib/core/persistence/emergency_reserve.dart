import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/common.dart' show SqlError, SqliteException;

/// A file that holds space for the day the phone is full. Deleting it makes room
/// to save an SOS or a report. Photos and videos never get this space.
class EmergencyReserve {
  const EmergencyReserve(File file, {this.size = 4 * 1024 * 1024})
    : _file = file;

  const EmergencyReserve.none() : _file = null, size = 0;

  final File? _file;
  final int size;

  Future<bool> get isFilled async {
    try {
      return _file != null && await _file.length() == size;
    } on FileSystemException {
      return false;
    }
  }

  /// Does nothing when the space is already held, or when the phone is full.
  Future<void> fill() async {
    final file = _file;
    if (file == null || await isFilled) return;
    // Random content, because some phones compress files.
    final random = Random();
    final content = Uint32List(size ~/ 4);
    for (var i = 0; i < content.length; i++) {
      content[i] = random.nextInt(1 << 32);
    }
    try {
      await file.writeAsBytes(content.buffer.asUint8List(), flush: true);
    } on FileSystemException {
      await _delete();
    }
  }

  /// Runs [action]. If the phone is full, frees the space and tries once more.
  Future<T> guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      if (!_mayBeFull(error) || !await _delete()) rethrow;
      return action();
    }
  }

  Future<bool> _delete() async {
    try {
      await _file?.delete();
      return _file != null;
    } on FileSystemException {
      return false;
    }
  }
}

/// SQLite also reports a full phone as a file that cannot be written or opened.
bool _mayBeFull(Object error) => switch (error) {
  DriftRemoteException(:final remoteCause) => _mayBeFull(remoteCause),
  CouldNotRollBackException(:final cause) => _mayBeFull(cause),
  SqliteException(:final resultCode) => const [
    SqlError.SQLITE_FULL,
    SqlError.SQLITE_IOERR,
    SqlError.SQLITE_CANTOPEN,
  ].contains(resultCode),
  _ => false,
};
