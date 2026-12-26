import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/persistence/evidence_store.dart';
import '../../../core/persistence/incident_outbox.dart';
import '../../../core/persistence/local_database.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/security/database_key.dart';
import '../../../core/security/device_identity.dart';
import '../../../core/security/envelope_signing.dart';
import '../domain/entities/evidence_policy.dart';
import '../domain/incident_reporting_services.dart';
import 'device_evidence_capture_source.dart';
import 'encrypted_evidence_vault.dart';
import 'encrypted_sos_outbox.dart';
import 'evidence_media_processor.dart';
import 'incident_draft_stores.dart';

/// Opens the encrypted storage for reports once and shares it for the lifetime
/// of the app.
class IncidentReportingStorage {
  /// [isExercise] marks everything written by this app as practice.
  IncidentReportingStorage({
    required bool isExercise,
    Future<IncidentReportingServices> Function()? openEncrypted,
  }) : _openEncrypted =
           openEncrypted ?? (() => _openOnDevice(isExercise: isExercise));

  final Future<IncidentReportingServices> Function() _openEncrypted;
  Future<IncidentReportingServices>? _opening;
  IncidentReportingServices? _fallback;

  /// Never throws. Without encrypted storage a report can still be filled in,
  /// but it lives in memory and evidence is refused. The next call tries again.
  Future<IncidentReportingServices> open() => _opening ??= _open();

  Future<IncidentReportingServices> _open() async {
    try {
      final services = await _openEncrypted();
      final unsaved = _fallback?.drafts.restoreDraft();
      if (unsaved != null) services.drafts.saveDraft(unsaved);
      _fallback = null;
      return services;
    } on Object catch (error) {
      developer.log(
        'Encrypted report storage is unavailable',
        name: 'rescuemesh.storage',
        error: error.runtimeType,
      );
      _opening = null;
      return _fallback ??= IncidentReportingServices(
        drafts: MemoryIncidentDraftStore(),
      );
    }
  }

  static Future<IncidentReportingServices> _openOnDevice({
    required bool isExercise,
  }) async {
    final documents = await getApplicationDocumentsDirectory();
    return openEncryptedIncidentReporting(
      supportDirectory: await getApplicationSupportDirectory(),
      temporaryDirectory: await getTemporaryDirectory(),
      secureStore: FlutterSecureKeyValueStore(),
      isExercise: isExercise,
      legacyDraftFile: File(
        p.join(documents.path, 'drafts', 'incident-report-draft.v1.json'),
      ),
    );
  }
}

Future<IncidentReportingServices> openEncryptedIncidentReporting({
  required Directory supportDirectory,
  required Directory temporaryDirectory,
  required SecureKeyValueStore secureStore,
  required bool isExercise,
  File? legacyDraftFile,
  EvidenceMediaProcessor mediaProcessor = const DeviceEvidenceMediaProcessor(),
  EvidencePolicy policy = const EvidencePolicy(),
  DateTime Function() clock = DateTime.now,
}) async {
  final root = Directory(p.join(supportDirectory.path, 'rescuemesh'));
  final workDirectory = Directory(
    p.join(temporaryDirectory.path, 'rescuemesh-evidence'),
  );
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
    final records = DriftEvidenceStore(database);
    await records.deleteEditingDraftsBefore(
      clock().subtract(policy.unfinishedDraftLifetime),
    );

    // Also removes the evidence files of the drafts deleted above.
    final vault = EncryptedEvidenceVault(
      records: records,
      evidenceDirectory: evidenceDirectory,
      workDirectory: workDirectory,
      mediaProcessor: mediaProcessor,
      policy: policy,
      clock: clock,
    );
    await vault.cleanUp();

    final outbox = IncidentOutbox(
      store: DriftRescueMeshLocalStore(database),
      signer: DeviceEnvelopeSigner(
        SecureStorageDeviceIdentityRepository(store: secureStore, clock: clock),
      ),
      isExercise: isExercise,
      clock: clock,
    );
    final drafts = await EncryptedIncidentDraftStore.open(
      records,
      outbox,
      legacyDraftFile: legacyDraftFile,
      clock: clock,
    );
    await drafts.queueEarlierReports();

    return IncidentReportingServices(
      drafts: drafts,
      sos: EncryptedSosOutbox(outbox, clock: clock),
      evidence: EvidenceServices(
        repository: vault,
        capture: DeviceEvidenceCaptureSource(
          workDirectory: workDirectory,
          policy: policy,
        ),
        policy: policy,
      ),
      close: database.close,
    );
  } on Object {
    await database.close();
    rethrow;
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
