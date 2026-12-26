import 'dart:io';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../security/database_key.dart';
import '../security/device_identity.dart';
import '../security/envelope_signing.dart';
import 'delivery_receipts.dart';
import 'evidence_store.dart';
import 'incident_outbox.dart';
import 'local_database.dart';
import 'repositories.dart';

/// The encrypted storage of this phone, shared by the features that use it.
class DeviceStorage {
  DeviceStorage._({
    required this.database,
    required this.evidenceDirectory,
    required DeviceEnvelopeSigner signer,
    required bool isExercise,
    required DateTime Function() clock,
  }) : messages = DriftRescueMeshLocalStore(database),
       evidence = DriftEvidenceStore(database) {
    outbox = IncidentOutbox(
      store: messages,
      signer: signer,
      isExercise: isExercise,
      clock: clock,
    );
    receipts = DeliveryReceipts(store: messages, signer: signer, clock: clock);
  }

  final RescueMeshDatabase database;
  final DriftRescueMeshLocalStore messages;
  final DriftEvidenceStore evidence;

  /// Holds the encrypted evidence files. Their keys are in the database.
  final Directory evidenceDirectory;
  late final IncidentOutbox outbox;
  late final DeliveryReceipts receipts;

  /// Fires after a report, its state, or the unfinished draft changed. A change
  /// inside a transaction is announced once the transaction is complete.
  Stream<void> get changes =>
      database.tableUpdates(const TableUpdateQuery.any());

  Future<void> close() => database.close();
}

Future<DeviceStorage> openDeviceStorage({
  required Directory supportDirectory,
  required SecureKeyValueStore secureStore,
  required bool isExercise,
  DateTime Function() clock = DateTime.now,
}) async {
  final root = Directory(p.join(supportDirectory.path, 'rescuemesh'));
  await root.create(recursive: true);

  final databaseFile = File(p.join(root.path, 'rescuemesh.sqlite'));
  final evidenceDirectory = Directory(p.join(root.path, 'evidence'));
  final keys = SecureStorageDatabaseKeyRepository(store: secureStore);

  DatabaseKey key;
  try {
    key = await keys.loadOrCreate(databaseExists: databaseFile.existsSync());
  } on DatabaseKeyMissingException {
    // Without its key the old data cannot be read by anyone. Keep the files but
    // move them aside, so that new emergency reports can still be saved.
    await _setAside(databaseFile, evidenceDirectory, clock());
    key = await keys.loadOrCreate(databaseExists: false);
  }

  final database = RescueMeshDatabase.openEncrypted(
    key: key,
    file: databaseFile,
  );
  try {
    // Opens the file now, so that a problem shows up here and not in a feature.
    await database.customSelect('SELECT 1').get();
  } on Object {
    await database.close();
    rethrow;
  }
  return DeviceStorage._(
    database: database,
    evidenceDirectory: evidenceDirectory,
    signer: DeviceEnvelopeSigner(
      SecureStorageDeviceIdentityRepository(store: secureStore, clock: clock),
    ),
    isExercise: isExercise,
    clock: clock,
  );
}

/// Opens the storage once for the lifetime of the app.
class SharedDeviceStorage {
  /// [isExercise] marks everything written by this app as practice.
  SharedDeviceStorage({required bool isExercise}) : _isExercise = isExercise;

  final bool _isExercise;
  Future<DeviceStorage>? _opening;

  /// After a failure the next call tries again.
  Future<DeviceStorage> open() => _opening ??= _open();

  Future<DeviceStorage> _open() async {
    try {
      return await openDeviceStorage(
        supportDirectory: await getApplicationSupportDirectory(),
        secureStore: FlutterSecureKeyValueStore(),
        isExercise: _isExercise,
      );
    } on Object {
      _opening = null;
      rethrow;
    }
  }
}

Future<void> _setAside(
  File databaseFile,
  Directory evidenceDirectory,
  DateTime now,
) async {
  final suffix = '.unreadable-${now.toUtc().millisecondsSinceEpoch}';
  for (final extension in ['', '-wal', '-shm']) {
    final file = File('${databaseFile.path}$extension');
    if (await file.exists()) {
      await file.rename('${databaseFile.path}$suffix$extension');
    }
  }
  if (await evidenceDirectory.exists()) {
    await evidenceDirectory.rename('${evidenceDirectory.path}$suffix');
  }
}
