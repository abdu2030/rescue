import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' show Variable;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../protocol/canonical_json.dart';
import '../protocol/unknown_time.dart';
import '../security/database_key.dart';
import 'local_database.dart';
import 'sqlite_errors.dart';

/// The folder with the encrypted storage, and the folders of earlier storage
/// that could not be read any more.
///
/// Unreadable storage is put aside instead of deleted, so that new reports can
/// be saved and everything that is still readable can be taken over.
class StorageFolder {
  StorageFolder(Directory supportDirectory)
    : _parent = supportDirectory,
      root = Directory(p.join(supportDirectory.path, _name));

  static const _name = 'rescuemesh';
  static const _asidePrefix = '$_name-unreadable-';

  /// Unreadable storage is deleted after this time.
  static const asideLifetime = Duration(days: 30);

  final Directory _parent;
  final Directory root;

  File get databaseFile => _databaseIn(root);
  Directory get evidenceDirectory => _evidenceIn(root);

  /// Files of other people. They are not taken over from damaged storage, because
  /// other phones have them too.
  Directory get carriedDirectory => Directory(p.join(root.path, 'carried'));

  /// Maps that somebody saved for the time without internet. Everybody may know
  /// them, so they are not encrypted.
  Directory get mapsDirectory => _mapsIn(root);
  File get reserveFile => File(p.join(root.path, 'reserve.bin'));

  /// When storage was put aside most recently, or null if there is none.
  Future<DateTime?> get putAsideAt async {
    final aside = await _latestAside();
    return aside == null ? null : _timeOf(aside);
  }

  /// Renames the whole folder in one step, so that an app that is closed
  /// meanwhile leaves either the old or the new state.
  Future<void> putAside(DateTime now) async {
    // It holds space for reports, which the new storage may need right now.
    if (await reserveFile.exists()) await reserveFile.delete();
    await root.rename(
      p.join(
        _parent.path,
        '$_asidePrefix${now.toUtc().millisecondsSinceEpoch}',
      ),
    );
    await root.create();
  }

  Future<void> removeOldAside(DateTime now) async {
    for (final directory in await _aside()) {
      if (now.difference(_timeOf(directory)!) < asideLifetime) continue;
      try {
        await directory.delete(recursive: true);
      } on FileSystemException {
        // The next start tries again.
        continue;
      }
    }
  }

  /// Takes over what can still be read from the storage that was put aside last.
  /// Does nothing when that is already done, also after an interrupted start.
  Future<void> recoverInto(
    RescueMeshDatabase database, {
    required DatabaseKey key,
    required Future<String> Function() nodeId,
    required DateTime now,
  }) async {
    final aside = await _latestAside();
    // The number is written in the same transaction as the recovered rows.
    if (aside == null || await _hasMessageNumber(database)) return;

    final rows = await _readInBackground(
      _databaseIn(aside).path,
      key.sqlCipherLiteral,
    );

    // Files first. Without an entry a file does no harm, but not the reverse.
    Future<void> takeOver(String table, Directory from, Directory to) async {
      for (final row in rows[table]!) {
        if (row['file_name'] == null) continue;
        final name = p.basename('${row['file_name']}');
        final file = File(p.join(from.path, name));
        if (!await file.exists()) continue;
        await to.create();
        await file.rename(p.join(to.path, name));
      }
    }

    await takeOver('evidence_variants', _evidenceIn(aside), evidenceDirectory);
    await takeOver('saved_maps', _mapsIn(aside), mapsDirectory);
    final thisNode = await nodeId();
    await database.transaction(() async {
      await _store(database, rows);
      await _skipUsedNumbers(database, thisNode, now);
    });
  }

  Future<Directory?> _latestAside() async {
    final directories = await _aside();
    return directories.isEmpty ? null : directories.last;
  }

  /// Oldest first.
  Future<List<Directory>> _aside() async {
    final directories = [
      await for (final entry in _parent.list())
        if (entry is Directory && _timeOf(entry) != null) entry,
    ];
    return directories..sort((a, b) => _timeOf(a)!.compareTo(_timeOf(b)!));
  }

  static DateTime? _timeOf(Directory directory) {
    final name = p.basename(directory.path);
    if (!name.startsWith(_asidePrefix)) return null;
    final time = int.tryParse(name.substring(_asidePrefix.length));
    return time == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(time, isUtc: true);
  }

  static File _databaseIn(Directory directory) =>
      File(p.join(directory.path, 'rescuemesh.sqlite'));

  static Directory _evidenceIn(Directory directory) =>
      Directory(p.join(directory.path, 'evidence'));

  static Directory _mapsIn(Directory directory) =>
      Directory(p.join(directory.path, 'maps'));
}

/// Whether the file itself is damaged. A full phone, for example, is not that.
bool isDamagedDatabase(Object error) =>
    error is DamagedDatabaseException ||
    const [
      SqlError.SQLITE_CORRUPT,
      SqlError.SQLITE_NOTADB,
    ].contains(sqliteResultCode(error));

class DamagedDatabaseException implements Exception {
  const DamagedDatabaseException();

  @override
  String toString() => 'DamagedDatabaseException: the database is damaged.';
}

/// Reads every page once. Damage that nothing touched yet would otherwise show
/// up only when an SOS is saved.
Future<void> checkDatabase(RescueMeshDatabase database) async {
  final result = await database.customSelect('PRAGMA quick_check(1)').get();
  if (result.length != 1 || result.single.data.values.single != 'ok') {
    throw const DamagedDatabaseException();
  }
}

/// In an order in which a row never comes before the one that it needs.
const _tables = [
  'unsigned_incidents',
  'message_receipts',
  'outbound_messages',
  'incident_revisions',
  'audit_events',
  'logical_clocks',
  'incident_drafts',
  'evidence_attachments',
  'evidence_variants',
  'described_files',
  'inbound_messages',
  'inbound_ways',
  'trusted_devices',
  'peer_checkpoints',
  // Not what the server and the organisations shared, and how far this phone
  // knows it. The server sends that again. With only one of the two, something
  // would be missing for ever.
  'sync_commands',
  // Without internet nobody could load them again.
  'saved_maps',
];

typedef _Row = Map<String, Object?>;

Future<Map<String, List<_Row>>> _readInBackground(
  String path,
  String keyLiteral,
) => Isolate.run(() => _readableRows(path, keyLiteral));

Map<String, List<_Row>> _readableRows(String path, String keyLiteral) {
  final rows = {for (final table in _tables) table: <_Row>[]};
  for (final MapEntry(key: table, value: found) in rows.entries) {
    if (_readUntilDamage(path, keyLiteral, table, 'ASC', found)) continue;
    // From the other end, so that only the damaged part is missing. Rows that
    // are read twice are stored once.
    _readUntilDamage(path, keyLiteral, table, 'DESC', found);
  }
  return rows;
}

/// Returns false when something could not be read.
bool _readUntilDamage(
  String path,
  String keyLiteral,
  String table,
  String order,
  List<_Row> found,
) {
  // SQLCipher refuses everything after the first damaged page, so every attempt
  // needs its own connection.
  final database = sqlite3.open(path);
  try {
    unlockSqlCipher(database, keyLiteral);
    final cursor = database
        .prepare('SELECT * FROM $table ORDER BY rowid $order')
        .selectCursor();
    while (cursor.moveNext()) {
      found.add({...cursor.current});
    }
    return true;
  } on SqliteException {
    // The rows before the damage are complete and authenticated.
    return false;
  } finally {
    database.close();
  }
}

Future<void> _store(
  RescueMeshDatabase database,
  Map<String, List<_Row>> rows,
) async {
  for (final table in _tables) {
    for (final row in rows[table]!) {
      if (await _insert(database, table, row)) continue;
      if (table == 'outbound_messages') {
        // The receipt that proves its state is gone. Claiming less is safe,
        // because phones recognise a message that they already have.
        await _insert(database, table, {...row, 'receipt_state': 'queued'});
      }
    }
  }
  // Each message is stored twice, alone and with its revision. If one of them is
  // gone, the other one replaces it.
  for (final revision in rows['incident_revisions']!) {
    await _insert(database, 'outbound_messages', _messageOf(revision));
  }
  for (final message in rows['outbound_messages']!) {
    if (message['incident_id'] == null) continue;
    await _insert(database, 'incident_revisions', _revisionOf(message));
  }
}

/// Returns false when the row breaks a rule of the database. A row that is
/// already there stays as it is.
Future<bool> _insert(
  RescueMeshDatabase database,
  String table,
  _Row row,
) async {
  try {
    await database.customStatement(
      'INSERT OR IGNORE INTO $table (${row.keys.join(', ')}) '
      'VALUES (${List.filled(row.length, '?').join(', ')})',
      [...row.values],
    );
    return true;
  } on Object catch (error) {
    if (sqliteResultCode(error) != SqlError.SQLITE_CONSTRAINT) rethrow;
    return false;
  }
}

_Row _messageOf(_Row revision) {
  final json = jsonDecode('${revision['revision_json']}') as _Row;
  final envelope = json['envelope']! as _Row;
  final audience = envelope['audience']! as _Row;
  final isUnknown = isUnknownTime(DateTime.parse('${envelope['createdAt']}'));
  return {
    'envelope_id': envelope['envelopeId'],
    'message_id': envelope['messageId'],
    'schema_version': envelope['schemaVersion'],
    'payload_type': envelope['payloadType'],
    'priority': envelope['priority'],
    'audience_type': audience['type'],
    'audience_id': audience['incidentId'],
    'hop_limit': envelope['hopLimit'],
    'payload_hash': revision['payload_hash'],
    'signature_key_id': (envelope['signature']! as _Row)['keyId'],
    'encryption_mode': (envelope['encryption']! as _Row)['mode'],
    'receipt_state': 'queued',
    'queued_at': revision['created_at'],
    'expires_at': isUnknown ? noEnd.toIso8601String() : envelope['expiresAt'],
    // Nobody knows any more whether another phone has it, so it can only be
    // cancelled and not removed without a trace.
    'attempt_count': 1,
    'envelope_json': canonicalizeJson(envelope),
    'payload_json': canonicalizeJson(json['payload']),
    'incident_id': revision['incident_id'],
    'logical_counter': (envelope['logicalClock']! as _Row)['counter'],
  };
}

_Row _revisionOf(_Row message) {
  final envelope = jsonDecode('${message['envelope_json']}') as _Row;
  final payload = jsonDecode('${message['payload_json']}') as _Row;
  return {
    'revision_id': payload['revisionId'],
    'incident_id': message['incident_id'],
    'parent_revision_id': payload['parentRevisionId'],
    'revision_number': payload['revisionNumber'],
    'actor_id': (envelope['logicalClock']! as _Row)['nodeId'],
    'payload_hash': message['payload_hash'],
    'revision_json': canonicalizeJson({
      'envelope': envelope,
      'payload': payload,
    }),
    'created_at': message['queued_at'],
  };
}

Future<bool> _hasMessageNumber(RescueMeshDatabase database) async {
  final rows = await database
      .customSelect('SELECT 1 FROM logical_clocks LIMIT 1')
      .get();
  return rows.isNotEmpty;
}

/// The last number that this phone used may be lost. The seconds since 1970 are
/// far above it, because a phone writes less than one message a second.
Future<void> _skipUsedNumbers(
  RescueMeshDatabase database,
  String nodeId,
  DateTime now,
) => database.customUpdate(
  '''
    INSERT INTO logical_clocks (node_id, counter)
    SELECT ?1, max(1, ?2, coalesce(max(logical_counter), 0))
    FROM outbound_messages WHERE true
    ON CONFLICT(node_id) DO UPDATE SET counter = max(counter, excluded.counter)
  ''',
  variables: [
    Variable.withString(nodeId),
    Variable.withInt(now.millisecondsSinceEpoch ~/ 1000),
  ],
);
