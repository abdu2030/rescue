import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/common.dart' show SqliteException;

/// The SQLite result code behind [error], which drift may have wrapped. Null for
/// other errors.
int? sqliteResultCode(Object error) => switch (error) {
  DriftRemoteException(:final remoteCause) => sqliteResultCode(remoteCause),
  CouldNotRollBackException(:final cause) => sqliteResultCode(cause),
  SqliteException(:final resultCode) => resultCode,
  _ => null,
};
