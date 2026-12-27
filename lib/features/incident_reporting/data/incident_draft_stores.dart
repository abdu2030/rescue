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

/// Keeps the drafts for this app session only.
class MemoryIncidentDraftStore implements IncidentDraftAutosaveStore {
  final Map<String, IncidentReportDraft> _drafts = {};

  @override
  bool get isDurable => false;

  @override
  Iterable<IncidentReportDraft> get unfinished => _drafts.values;

  @override
  String? get interruptedDraftId => null;

  @override
  void saveDraft(IncidentReportDraft draft) => _drafts[draft.draftId] = draft;

  @override
  Future<void> flush() async {}

  @override
  Future<SavedIncident> completeDraft(String draftId) async {
    throw StateError('Reports cannot be saved without encrypted storage.');
  }
}

/// Autosaves drafts to the encrypted database.
class EncryptedIncidentDraftStore implements IncidentDraftAutosaveStore {
  EncryptedIncidentDraftStore._(
    this._records,
    this._outbox,
    this._drafts,
    this._clock,
  ) : interruptedDraftId = _drafts.keys.firstOrNull;

  /// Loads the unfinished drafts. A plaintext draft written by an earlier version
  /// is moved into the encrypted database and its file is deleted.
  static Future<EncryptedIncidentDraftStore> open(
    DriftEvidenceStore records,
    IncidentOutbox outbox, {
    File? legacyDraftFile,
    DateTime Function() clock = DateTime.now,
  }) async {
    final drafts = {
      for (final record in await records.editingDrafts())
        record.draftId: ?_decode(record.draftJson, draftId: record.draftId),
    };

    if (legacyDraftFile != null && await legacyDraftFile.exists()) {
      if (drafts.isEmpty) {
        final draft = _decode(await _readText(legacyDraftFile));
        if (draft != null) {
          drafts[draft.draftId] = draft;
          await records.upsertDraft(
            draftId: draft.draftId,
            draftJson: jsonEncode(draft.toJson()),
            now: clock(),
          );
        }
      }
      await legacyDraftFile.delete();
    }
    return EncryptedIncidentDraftStore._(records, outbox, drafts, clock);
  }

  final DriftEvidenceStore _records;
  final IncidentOutbox _outbox;
  final DateTime Function() _clock;

  /// By their ids.
  final Map<String, IncidentReportDraft> _drafts;

  /// Ids of drafts whose latest details are not stored yet.
  final Set<String> _unwritten = {};
  Future<void> _lastWrite = Future.value();
  bool _isWriteQueued = false;

  @override
  bool get isDurable => true;

  @override
  final String? interruptedDraftId;

  @override
  Iterable<IncidentReportDraft> get unfinished => _drafts.values;

  /// Queues a write. Edits made while one is running are combined into a single
  /// following write.
  @override
  void saveDraft(IncidentReportDraft draft) {
    _drafts[draft.draftId] = draft;
    _unwritten.add(draft.draftId);
    if (_isWriteQueued) return;
    _isWriteQueued = true;
    _lastWrite = _lastWrite.catchError((_) {}).then((_) {
      _isWriteQueued = false;
      return _writeDrafts();
    });
    // Callers learn about failures through flush.
    _lastWrite.ignore();
  }

  @override
  Future<void> flush() => _lastWrite;

  @override
  Future<SavedIncident> completeDraft(String draftId) async {
    final draft = _drafts[draftId];
    if (draft == null) throw StateError('There is no draft to save.');
    await _lastWrite.catchError((_) {});
    // Write again so that an earlier failed autosave cannot save stale details.
    await _outbox.reserve.guard(() => _write(draft));
    final queued = await _queue(draft);
    _drafts.remove(draftId);
    _unwritten.remove(draftId);
    return savedIncident(queued, isExercise: _outbox.isExercise);
  }

  /// Queues reports that an earlier version saved but never placed in the
  /// outbox. They keep their original time.
  Future<void> queueEarlierReports() async {
    for (final record in await _records.savedDraftsWithoutIncident()) {
      final draft = _decode(record.draftJson, draftId: record.draftId);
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
      priority: reportPriority(draft),
      details: reportDetails(draft, evidence),
      alsoStore: (incidentId, now) => _records.markDraftSaved(
        draft.draftId,
        incidentId: incidentId,
        now: now,
      ),
    );
  }

  /// A draft that could not be stored is tried again with the next write.
  Future<void> _writeDrafts() async {
    for (final draftId in _unwritten.toList()) {
      if (_drafts[draftId] case final draft?) await _write(draft);
    }
  }

  Future<void> _write(IncidentReportDraft draft) async {
    await _records.upsertDraft(
      draftId: draft.draftId,
      draftJson: jsonEncode(draft.toJson()),
      now: _clock(),
    );
    // An edit made in the meantime has its own write.
    if (identical(_drafts[draft.draftId], draft)) {
      _unwritten.remove(draft.draftId);
    }
  }

  static Future<String?> _readText(File file) async {
    try {
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  /// [draftId] is the id of the stored draft, which its evidence belongs to.
  static IncidentReportDraft? _decode(String? text, {String? draftId}) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      return json is Map<String, Object?>
          ? IncidentReportDraft.fromJson({...json, 'draftId': ?draftId})
          : null;
    } on FormatException {
      return null;
    }
  }
}
