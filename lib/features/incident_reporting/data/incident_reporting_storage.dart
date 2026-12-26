import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/persistence/device_storage.dart';
import '../domain/entities/evidence_policy.dart';
import '../domain/incident_reporting_services.dart';
import 'device_evidence_capture_source.dart';
import 'encrypted_evidence_vault.dart';
import 'encrypted_sos_outbox.dart';
import 'evidence_media_processor.dart';
import 'incident_draft_stores.dart';

/// Prepares the encrypted storage for reports once and shares it for the
/// lifetime of the app.
class IncidentReportingStorage {
  IncidentReportingStorage({
    required Future<IncidentReportingServices> Function() openEncrypted,
  }) : _openEncrypted = openEncrypted;

  IncidentReportingStorage.onDevice(
    Future<DeviceStorage> Function() openStorage,
  ) : _openEncrypted = (() async => _openOnDevice(await openStorage()));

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

  static Future<IncidentReportingServices> _openOnDevice(
    DeviceStorage storage,
  ) async {
    final documents = await getApplicationDocumentsDirectory();
    return openEncryptedIncidentReporting(
      storage,
      temporaryDirectory: await getTemporaryDirectory(),
      legacyDraftFile: File(
        p.join(documents.path, 'drafts', 'incident-report-draft.v1.json'),
      ),
    );
  }
}

Future<IncidentReportingServices> openEncryptedIncidentReporting(
  DeviceStorage storage, {
  required Directory temporaryDirectory,
  File? legacyDraftFile,
  EvidenceMediaProcessor mediaProcessor = const DeviceEvidenceMediaProcessor(),
  EvidencePolicy policy = const EvidencePolicy(),
  DateTime Function() clock = DateTime.now,
}) async {
  final workDirectory = Directory(
    p.join(temporaryDirectory.path, 'rescuemesh-evidence'),
  );
  final records = storage.evidence;
  await records.deleteEditingDraftsBefore(
    clock().subtract(policy.unfinishedDraftLifetime),
  );

  // Also removes the evidence files of the drafts deleted above.
  final vault = EncryptedEvidenceVault(
    records: records,
    evidenceDirectory: storage.evidenceDirectory,
    workDirectory: workDirectory,
    mediaProcessor: mediaProcessor,
    policy: policy,
    clock: clock,
  );
  await vault.cleanUp();

  final drafts = await EncryptedIncidentDraftStore.open(
    records,
    storage.outbox,
    legacyDraftFile: legacyDraftFile,
    clock: clock,
  );
  await drafts.queueEarlierReports();

  return IncidentReportingServices(
    drafts: drafts,
    sos: EncryptedSosOutbox(storage.outbox, clock: clock),
    evidence: EvidenceServices(
      repository: vault,
      capture: DeviceEvidenceCaptureSource(
        workDirectory: workDirectory,
        policy: policy,
      ),
      policy: policy,
    ),
  );
}
