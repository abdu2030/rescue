import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'device_identity.dart';

/// 256-bit key for the local SQLCipher database.
class DatabaseKey {
  DatabaseKey(List<int> bytes) : _bytes = Uint8List.fromList(bytes) {
    if (_bytes.length != lengthInBytes) {
      throw ArgumentError.value(
        _bytes.length,
        'bytes',
        'must contain exactly $lengthInBytes bytes',
      );
    }
  }

  static const lengthInBytes = 32;

  final Uint8List _bytes;

  /// SQLCipher raw key literal. Raw keys skip passphrase derivation, which adds
  /// nothing for a random 256-bit key and slows every open.
  String get sqlCipherLiteral {
    final hex = _bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return "x'$hex'";
  }

  @override
  String toString() => 'DatabaseKey(redacted)';
}

/// The encrypted database exists but its key is no longer in secure storage.
class DatabaseKeyMissingException implements Exception {
  const DatabaseKeyMissingException();

  @override
  String toString() =>
      'DatabaseKeyMissingException: the local database key is not available.';
}

class SecureStorageDatabaseKeyRepository {
  SecureStorageDatabaseKeyRepository({
    required SecureKeyValueStore store,
    Random? random,
  }) : _store = store,
       _random = random ?? Random.secure();

  static const _keyName = 'rescuemesh.database.key.v1';

  final SecureKeyValueStore _store;
  final Random _random;

  /// Returns the stored key, or creates one when there is no database yet.
  ///
  /// A key is never created for an existing database, because that would hide
  /// the loss of the original key behind an unreadable file.
  Future<DatabaseKey> loadOrCreate({required bool databaseExists}) async {
    final existing = await _read();
    if (existing != null) return existing;
    if (databaseExists) throw const DatabaseKeyMissingException();

    final bytes = List<int>.generate(
      DatabaseKey.lengthInBytes,
      (_) => _random.nextInt(256),
    );
    await _store.write(_keyName, base64UrlEncode(bytes));

    // Data must not be written under a key that did not persist.
    final created = await _read();
    if (created == null) {
      throw StateError('The database key could not be stored.');
    }
    return created;
  }

  /// A damaged key opens nothing, so it counts as missing.
  Future<DatabaseKey?> _read() async {
    final bytes = decodeStoredBytes(
      await _store.read(_keyName),
      length: DatabaseKey.lengthInBytes,
    );
    return bytes == null ? null : DatabaseKey(bytes);
  }
}
