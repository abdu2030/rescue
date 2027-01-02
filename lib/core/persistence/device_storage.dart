import 'dart:io';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:path_provider/path_provider.dart';

import '../protocol/message_envelope.dart';
import '../security/database_key.dart';
import '../security/device_identity.dart';
import '../security/envelope_signing.dart';
import '../security/sealed_payload.dart';
import '../security/server_keys.dart';
import 'battery_log.dart';
import 'carried_files.dart';
import 'delivery_receipts.dart';
import 'emergency_reserve.dart';
import 'evidence_retention.dart';
import 'evidence_store.dart';
import 'incident_outbox.dart';
import 'local_database.dart';
import 'message_inbox.dart';
import 'outgoing_files.dart';
import 'outgoing_messages.dart';
import 'repositories.dart';
import 'storage_recovery.dart';
import 'stored_server_keys.dart';

/// The encrypted storage of this phone, shared by the features that use it.
class DeviceStorage {
  DeviceStorage._({
    required this.database,
    required this.evidenceDirectory,
    required Directory carriedDirectory,
    required this.mapsDirectory,
    required this.reserve,
    required this.putAsideAt,
    required DeviceEnvelopeSigner signer,
    required bool isExercise,
    required CentreKey? centreKey,
    required ServerKeys? serverKeys,
    required DateTime Function() clock,
  }) : messages = DriftRescueMeshLocalStore(database),
       evidence = DriftEvidenceStore(database),
       battery = BatteryLog(database) {
    outbox = IncidentOutbox(
      store: messages,
      signer: signer,
      isExercise: isExercise,
      reserve: reserve,
      clock: clock,
    );
    receipts = DeliveryReceipts(
      store: messages,
      signer: signer,
      provenTrustLevel: (deviceId) async =>
          serverKeys?.believes(deviceId) ?? false
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
      clock: clock,
    );
    inbox = MessageInbox(
      store: messages,
      signer: signer,
      receipts: receipts,
      isExercise: isExercise,
      clock: clock,
    );
    outgoing = OutgoingMessages(
      store: messages,
      signer: signer,
      centreKey: centreKey,
      clock: clock,
    );
    outgoingFiles = OutgoingFiles(
      store: messages,
      signer: signer,
      centreKey: centreKey,
      directory: evidenceDirectory,
      clock: clock,
    );
    carriedFiles = CarriedFiles(
      store: messages,
      inbox: inbox,
      directory: carriedDirectory,
      clock: clock,
    );
    retention = EvidenceRetention(
      store: messages,
      evidence: evidence,
      signer: signer,
      clock: clock,
    );
  }

  final RescueMeshDatabase database;
  final DriftRescueMeshLocalStore messages;
  final DriftEvidenceStore evidence;
  final BatteryLog battery;
  final EmergencyReserve reserve;

  /// When earlier storage could not be read and was put aside. Null when that did
  /// not happen in the last 30 days.
  final DateTime? putAsideAt;

  /// Holds the encrypted evidence files. Their keys are in the database.
  final Directory evidenceDirectory;

  /// Holds the files of saved maps, which are public.
  final Directory mapsDirectory;
  late final IncidentOutbox outbox;
  late final DeliveryReceipts receipts;
  late final MessageInbox inbox;
  late final OutgoingMessages outgoing;
  late final OutgoingFiles outgoingFiles;
  late final CarriedFiles carriedFiles;
  late final EvidenceRetention retention;

  /// Fires after a report, its state, or the unfinished draft changed. A change
  /// inside a transaction is announced once the transaction is complete.
  Stream<void> get changes =>
      database.tableUpdates(const TableUpdateQuery.any());

  Future<void> _signing = Future.value();

  /// In the background, because a new SOS must not wait for an earlier one.
  Future<void> _queueEarlier() async {
    _signing = outbox.queueEarlier(await outbox.unsigned());
  }

  Future<void> _tidying = Future.value();

  /// In the background too, because it may have to read large files.
  void _tidy() {
    _tidying = carriedFiles.load().then<void>((_) {}, onError: (_) {});
  }

  Future<void> close() async {
    await _signing;
    await _tidying;
    await database.close();
  }
}

/// [isBrief] is for the work without a screen. It leaves it to the app to look for
/// damage in the whole file, to repair, and to clean up. So the app may open the
/// storage in the middle of it.
Future<DeviceStorage> openDeviceStorage({
  required Directory supportDirectory,
  required SecureKeyValueStore secureStore,
  required bool isExercise,
  CentreKey? centreKey,
  ServerKeys? serverKeys,
  bool isBrief = false,
  DateTime Function() clock = DateTime.now,
}) async {
  final folder = StorageFolder(supportDirectory);
  await folder.root.create(recursive: true);
  await folder.removeOldAside(clock());

  final keys = SecureStorageDatabaseKeyRepository(store: secureStore);
  DatabaseKey key;
  try {
    key = await keys.loadOrCreate(
      databaseExists: folder.databaseFile.existsSync(),
    );
  } on DatabaseKeyMissingException {
    if (isBrief) rethrow;
    // Without its key the old data cannot be read by anyone.
    await folder.putAside(clock());
    key = await keys.loadOrCreate(databaseExists: false);
  }

  final reserve = EmergencyReserve(folder.reserveFile);
  Future<RescueMeshDatabase> openNow() => reserve.guard(
    () => _openNow(key, folder.databaseFile, readsAll: !isBrief),
  );

  RescueMeshDatabase database;
  try {
    database = await openNow();
  } on Object catch (error) {
    if (isBrief || !isDamagedDatabase(error)) rethrow;
    await folder.putAside(clock());
    database = await openNow();
  }

  if (serverKeys != null) await loadServerKeys(database, serverKeys);
  final signer = DeviceEnvelopeSigner(
    SecureStorageDeviceIdentityRepository(store: secureStore, clock: clock),
  );
  if (!isBrief) {
    try {
      await folder.recoverInto(
        database,
        key: key,
        nodeId: () async => (await signer.identity()).deviceId,
        now: clock(),
      );
    } on Object {
      await database.close();
      rethrow;
    }
    await reserve.fill();
  }
  final storage = DeviceStorage._(
    database: database,
    evidenceDirectory: folder.evidenceDirectory,
    carriedDirectory: folder.carriedDirectory,
    mapsDirectory: folder.mapsDirectory,
    reserve: reserve,
    putAsideAt: await folder.putAsideAt,
    signer: signer,
    isExercise: isExercise,
    centreKey: centreKey,
    serverKeys: serverKeys,
    clock: clock,
  );
  if (isBrief) return storage;
  await storage.inbox.removeOld();
  storage._tidy();
  await storage._queueEarlier();
  return storage;
}

/// Opens the file now, so that a problem shows up here and not in a feature.
Future<RescueMeshDatabase> _openNow(
  DatabaseKey key,
  File file, {
  required bool readsAll,
}) async {
  final database = RescueMeshDatabase.openEncrypted(key: key, file: file);
  try {
    await (readsAll
        ? checkDatabase(database)
        : database.customSelect('SELECT 1 FROM logical_clocks').get());
    return database;
  } on Object {
    await database.close();
    rethrow;
  }
}

/// Opens the storage once for the lifetime of the app.
class SharedDeviceStorage {
  /// [isExercise] marks everything written by this app as practice. Without a
  /// [centreKey] its reports stay on this phone. Only a server of [serverKeys]
  /// can say that they arrived at the coordination centre.
  ///
  /// [beforeOpening] makes sure that nothing else has it open. For [isBrief] see
  /// [openDeviceStorage].
  SharedDeviceStorage({
    required bool isExercise,
    required CentreKey? centreKey,
    required ServerKeys? serverKeys,
    Future<void> Function()? beforeOpening,
    bool isBrief = false,
  }) : _isExercise = isExercise,
       _centreKey = centreKey,
       _serverKeys = serverKeys,
       _beforeOpening = beforeOpening,
       _isBrief = isBrief;

  final bool _isExercise;
  final CentreKey? _centreKey;
  final ServerKeys? _serverKeys;
  final Future<void> Function()? _beforeOpening;
  final bool _isBrief;
  Future<DeviceStorage>? _opening;

  /// After a failure the next call tries again.
  Future<DeviceStorage> open() => _opening ??= _open();

  Future<DeviceStorage> _open() async {
    try {
      await _beforeOpening?.call();
      return await openDeviceStorage(
        supportDirectory: await getApplicationSupportDirectory(),
        secureStore: FlutterSecureKeyValueStore(),
        isExercise: _isExercise,
        centreKey: _centreKey,
        serverKeys: _serverKeys,
        isBrief: _isBrief,
      );
    } on Object {
      _opening = null;
      rethrow;
    }
  }

  /// Does nothing when it was never open.
  Future<void> close() async {
    final opening = _opening;
    if (opening == null) return;
    final DeviceStorage storage;
    try {
      storage = await opening;
    } on Object {
      return;
    }
    await storage.close();
  }
}
