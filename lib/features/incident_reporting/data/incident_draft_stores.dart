import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import '../../../core/persistence/evidence_store.dart';
import '../../../core/persistence/incident_outbox.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/incident_report_draft.dart';
import '../domain/entities/saved_incident.dart';
import '../domain/incident_reporting_services.dart';
import 'encrypted_sos_outbox.dart';
import 'incident_payloads.dart';

/// Keeps the draft for this app session only.
class MemoryIncidentDraftStore implements IncidentDraftAutosaveStore {
  IncidentReportDraft? _draft;

  @override
  bool get isDurable => false;

  @override
  IncidentReportDraft? restoreDraft() => _draft;

  @override
  void saveDraft(IncidentReportDraft draft) => _draft = draft;

  @override
  Future<void> flush() async {}

  @override
  Future<SavedIncident> completeDraft() async {
    throw StateError('Reports cannot be saved without encrypted storage.');
  }
}

/// Autosaves the draft to the encrypted database.
class EncryptedIncidentDraftStore implements IncidentDraftAutosaveStore {
  EncryptedIncidentDraftStore._(
    this._records,
    this._outbox,
    this._draft,
    this._clock,
  );

  /// Loads the unfinished draft. A plaintext draft written by an earlier version
  /// is moved into the encrypted database and its file is deleted.
  static Future<EncryptedIncidentDraftStore> open(
    DriftEvidenceStore records,
    IncidentOutbox outbox, {
    File? legacyDraftFile,
    DateTime Function() clock = DateTime.now,
  }) async {
    var draft = _decode((await records.latestEditingDraft())?.draftJson);

    if (legacyDraftFile != null && await legacyDraftFile.exists()) {
      if (draft == null) {
        draft = _decode(await _readText(legacyDraftFile));
        if (draft != null) {
          await records.upsertDraft(
            draftId: draft.draftId,
            draftJson: jsonEncode(draft.toJson()),
            now: clock(),
          );
        }
      }
      await legacyDraftFile.delete();
    }
    return EncryptedIncidentDraftStore._(records, outbox, draft, clock);
  }

  final DriftEvidenceStore _records;
  final IncidentOutbox _outbox;
  final DateTime Function() _clock;
  IncidentReportDraft? _draft;
  Future<void> _lastWrite = Future.value();
  bool _isWriteQueued = false;

  @override
  bool get isDurable => true;

  @override
  IncidentReportDraft? restoreDraft() => _draft;

  /// Queues a write. Edits made while one is running are combined into a single
  /// following write.
  @override
  void saveDraft(IncidentReportDraft draft) {
    _draft = draft;
    if (_isWriteQueued) return;
    _isWriteQueued = true;
    _lastWrite = _lastWrite.catchError((_) {}).then((_) {
      _isWriteQueued = false;
      return _writeCurrentDraft();
    });
    // Callers learn about failures through flush.
    _lastWrite.ignore();
  }

  @override
  Future<void> flush() => _lastWrite;

  @override
  Future<SavedIncident> completeDraft() async {
    final draft = _draft;
    if (draft == null) throw StateError('There is no draft to save.');
    await _lastWrite.catchError((_) {});
    // Write again so that an earlier failed autosave cannot save stale details.
    await _outbox.reserve.guard(_writeCurrentDraft);
    final queued = await _queue(draft);
    _draft = null;
    return savedIncident(queued, isExercise: _outbox.isExercise);
  }

  /// Queues reports that an earlier version saved but never placed in the
  /// outbox. They keep their original time.
  Future<void> queueEarlierReports() async {
    for (final record in await _records.savedDraftsWithoutIncident()) {
      final draft = _decode(record.draftJson);
      if (draft == null) continue;
      try {
        await _queue(draft);
      } on Object catch (error) {
        // It stays stored and is tried again at the next start.
        developer.log(
          'An earlier report could not be queued',
          name: 'rescuemesh.storage',
          error: error.runtimeType,
        );
      }
    }
  }

  Future<QueuedIncident> _queue(IncidentReportDraft draft) async {
    final evidence = await _records.attachmentsForDraft(draft.draftId);
    return _outbox.queue(
      payloadType: PayloadType.reportCreated,
      priority: draft.urgency.priority,
      details: reportDetails(draft, evidence),
      alsoStore: (incidentId, now) => _records.markDraftSaved(
        draft.draftId,
        incidentId: incidentId,
        now: now,
      ),
    );
  }

  Future<void> _writeCurrentDraft() async {
    final draft = _draft;
    if (draft == null) return;
    await _records.upsertDraft(
      draftId: draft.draftId,
      draftJson: jsonEncode(draft.toJson()),
      now: _clock(),
    );
  }

  static Future<String?> _readText(File file) async {
    try {
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  static IncidentReportDraft? _decode(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      return json is Map<String, Object?>
          ? IncidentReportDraft.fromJson(json)
          : null;
    } on FormatException {
      return null;
    }
  }
}
