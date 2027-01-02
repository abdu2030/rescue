import 'dart:typed_data';

import '../../../core/protocol/incident_payload.dart';
import 'entities/evidence_attachment.dart';
import 'entities/evidence_policy.dart';
import 'entities/incident_report_draft.dart';
import 'entities/saved_incident.dart';
import 'entities/sos_answer.dart';

/// An SOS stays on the phone this long, so that a mistake can be cancelled.
const sosCancelWindow = Duration(seconds: 10);

abstract interface class IncidentDraftAutosaveStore {
  /// False when drafts only live in memory. The UI must not claim that such a
  /// report was saved.
  bool get isDurable;

  /// The reports that were begun and not submitted.
  Iterable<IncidentReportDraft> get unfinished;

  /// The report that was changed last before this start of the app. A photo that
  /// the camera took while the system closed the app belongs to it.
  String? get interruptedDraftId;

  /// Adds the draft, or replaces the one with the same id.
  void saveDraft(IncidentReportDraft draft);

  /// Completes when every draft is stored. Throws if one could not be.
  Future<void> flush();

  /// Signs and queues this draft as a report. Other drafts stay unfinished.
  /// Throws if the report could not be stored.
  Future<SavedIncident> completeDraft(String draftId);
}

enum SosCancellation {
  /// Nothing is left, and no other phone has it.
  removed,

  /// A signed cancellation is saved and follows the SOS.
  signed,
}

abstract interface class SosOutbox {
  /// Completes when the SOS is stored on this phone. Throws if it is not. It
  /// waits only a moment for [findPlace].
  Future<SavedIncident> save({
    required String languageCode,
    required Future<ReportedPlace> Function() findPlace,
  });

  /// Adds a signed update with [answer]. Throws if it was not stored.
  Future<void> add(String incidentId, SosAnswer answer);

  /// Signs that the person is safe, which ends the SOS. Throws if it was not
  /// stored.
  Future<void> end(String incidentId);

  /// Removes the SOS, or signs a cancellation when another phone may already
  /// have it. Throws if neither was stored.
  Future<SosCancellation> cancel(String incidentId);

  /// Ends the waiting time early. Returns false when the SOS is not waiting.
  Future<bool> passOnNow(String incidentId);
}

abstract interface class EvidenceRepository {
  Future<List<EvidenceAttachment>> attachmentsFor(String draftId);

  /// Encrypts [captured] and always removes its temporary plaintext file.
  ///
  /// Emits once the evidence is stored, then again if a compressed copy or
  /// thumbnail becomes available. Throws [EvidenceException] when nothing was
  /// stored; a failed thumbnail or compressed copy is not an error.
  Stream<EvidenceAttachment> store(String draftId, CapturedEvidence captured);

  /// Permanently deletes the evidence from this phone.
  Future<void> remove(String attachmentId);

  /// Decrypted JPEG thumbnail, or null when there is none or it is damaged.
  Future<Uint8List?> thumbnail(String attachmentId);
}

/// Device capture. Methods return null when the user cancels and throw
/// [EvidenceException] on failure.
abstract interface class EvidenceCaptureSource {
  bool get hasCamera;

  Future<CapturedEvidence?> takePhoto();

  Future<CapturedEvidence?> choosePhoto();

  Future<CapturedEvidence?> recordVideo();

  Future<CapturedEvidence?> chooseVideo();

  Future<CapturedEvidence?> chooseAudio();

  Future<CapturedEvidence?> chooseDocument();

  /// Media captured just before the system closed the app.
  Future<List<CapturedEvidence>> recoverInterruptedCaptures();

  Future<void> startVoiceNote();

  Future<CapturedEvidence?> finishVoiceNote();

  Future<void> discardVoiceNote();
}

class EvidenceServices {
  const EvidenceServices({
    required this.repository,
    required this.capture,
    this.policy = const EvidencePolicy(),
  });

  final EvidenceRepository repository;
  final EvidenceCaptureSource capture;
  final EvidencePolicy policy;
}

class IncidentReportingServices {
  const IncidentReportingServices({
    required this.drafts,
    this.sos,
    this.evidence,
  });

  final IncidentDraftAutosaveStore drafts;

  /// Null when encrypted storage is unavailable, so an SOS cannot be saved.
  final SosOutbox? sos;

  /// Null when encrypted storage is unavailable. Evidence is refused rather
  /// than stored unencrypted.
  final EvidenceServices? evidence;
}
