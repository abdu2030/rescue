import 'dart:convert';
import 'dart:io';

import '../../../core/persistence/evidence_store.dart';
import '../domain/entities/incident_report_draft.dart';
import '../domain/incident_reporting_services.dart';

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
  Future<void> completeDraft() async {
    throw StateError('Reports cannot be saved without encrypted storage.');
  }
}

/// Autosaves the draft to the encrypted database.
class EncryptedIncidentDraftStore implements IncidentDraftAutosaveStore {
  EncryptedIncidentDraftStore._(this._records, this._draft, this._clock);

  /// Loads the unfinished draft. A plaintext draft written by an earlier version
  /// is moved into the encrypted database and its file is deleted.
  static Future<EncryptedIncidentDraftStore> open(
    IncidentDraftRepository records, {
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
    return EncryptedIncidentDraftStore._(records, draft, clock);
  }

  final IncidentDraftRepository _records;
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
  Future<void> completeDraft() async {
    final draft = _draft;
    if (draft == null) throw StateError('There is no draft to save.');
    await _lastWrite.catchError((_) {});
    // Write again so that an earlier failed autosave cannot save stale details.
    await _writeCurrentDraft();
    await _records.markDraftSaved(draft.draftId, _clock());
    _draft = null;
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
