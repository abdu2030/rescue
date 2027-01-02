import 'dart:async';
import 'dart:typed_data';

import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/entities/saved_incident.dart';
import 'package:rescue/features/incident_reporting/domain/entities/sos_answer.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';

const capturedPhoto = CapturedEvidence(
  kind: EvidenceKind.photo,
  origin: EvidenceOrigin.capturedInApp,
  path: 'photo.jpg',
  displayName: 'photo.jpg',
);

const capturedVoiceNote = CapturedEvidence(
  kind: EvidenceKind.voiceNote,
  origin: EvidenceOrigin.capturedInApp,
  path: 'note.m4a',
  displayName: 'Voice note.m4a',
);

class FakeDraftStore implements IncidentDraftAutosaveStore {
  final Map<String, IncidentReportDraft> _drafts = {};
  bool failWrites = false;
  final List<IncidentReportDraft> completed = [];

  /// How long a saved report waits before it may leave the phone.
  Duration reportWait = Duration.zero;

  /// The one that was added last.
  IncidentReportDraft? get draft => _drafts.values.lastOrNull;

  @override
  String? interruptedDraftId;

  @override
  bool get isDurable => true;

  @override
  Iterable<IncidentReportDraft> get unfinished => _drafts.values;

  @override
  void saveDraft(IncidentReportDraft draft) => _drafts[draft.draftId] = draft;

  @override
  Future<void> flush() async {
    if (failWrites) throw StateError('write failed');
  }

  @override
  Future<SavedIncident> completeDraft(String draftId) async {
    if (failWrites) throw StateError('write failed');
    completed.add(_drafts.remove(draftId)!);
    return _savedIncident('inc_report', wait: reportWait);
  }
}

class FakeSosOutbox implements SosOutbox {
  bool failWrites = false;

  bool failCancel = false;

  /// True once the SOS was handed to another phone.
  bool wasPassedOn = false;
  final List<String> saved = [];

  /// What each SOS says about its place.
  final List<ReportedPlace> places = [];
  final List<String> cancelled = [];
  final List<String> released = [];

  /// Set to hold back answers until it completes.
  Completer<void>? answersReady;
  bool failAnswers = false;
  final List<SosAnswer> answers = [];
  final List<String> ended = [];

  @override
  Future<SavedIncident> save({
    required String languageCode,
    required Future<ReportedPlace> Function() findPlace,
  }) async {
    if (failWrites) throw StateError('write failed');
    saved.add('inc_sos_${saved.length + 1}');
    // As the real one: no SOS waits for an Android that does not answer.
    places.add(
      await findPlace().timeout(
        const Duration(milliseconds: 300),
        onTimeout: () => const ReportedPlace(),
      ),
    );
    return _savedIncident(
      saved.last,
      wait: sosCancelWindow,
      place: places.last,
    );
  }

  @override
  Future<void> add(String incidentId, SosAnswer answer) async {
    await answersReady?.future;
    if (failAnswers) throw StateError('write failed');
    answers.add(answer);
  }

  @override
  Future<void> end(String incidentId) async {
    if (failCancel) throw StateError('write failed');
    ended.add(incidentId);
  }

  @override
  Future<SosCancellation> cancel(String incidentId) async {
    if (failCancel) throw StateError('write failed');
    cancelled.add(incidentId);
    return wasPassedOn ? SosCancellation.signed : SosCancellation.removed;
  }

  @override
  Future<bool> passOnNow(String incidentId) async {
    released.add(incidentId);
    return true;
  }
}

SavedIncident _savedIncident(
  String id, {
  Duration wait = Duration.zero,
  ReportedPlace place = const ReportedPlace(),
}) {
  return SavedIncident(
    incidentId: id,
    waitsFor: wait,
    isExercise: true,
    batteryPercent: 37,
    place: place,
  );
}

class FakeEvidenceRepository implements EvidenceRepository {
  final List<EvidenceAttachment> stored = [];
  final List<String> removed = [];
  EvidenceFailureReason? failure;

  /// Holds back the optional second result until completed.
  Completer<void>? variantsReady;

  @override
  Future<List<EvidenceAttachment>> attachmentsFor(String draftId) async => [
    for (final attachment in stored)
      if (attachment.draftId == draftId) attachment,
  ];

  @override
  Stream<EvidenceAttachment> store(
    String draftId,
    CapturedEvidence captured,
  ) async* {
    final reason = failure;
    if (reason != null) throw EvidenceException(reason);

    final attachment = EvidenceAttachment(
      attachmentId: 'att_${stored.length + 1}',
      draftId: draftId,
      kind: captured.kind,
      origin: captured.origin,
      displayName: captured.displayName,
      addedAt: DateTime.utc(2026, 8, 7),
      variants: const [
        EvidenceVariant(
          kind: EvidenceVariantKind.original,
          mimeType: 'image/jpeg',
          byteLength: 2 * EvidencePolicy.megabyte,
          contentHash: 'sha256:test',
        ),
      ],
    );
    stored.add(attachment);
    yield attachment;

    final ready = variantsReady;
    if (ready != null) {
      await ready.future;
      yield attachment;
    }
  }

  @override
  Future<void> remove(String attachmentId) async {
    removed.add(attachmentId);
    stored.removeWhere((item) => item.attachmentId == attachmentId);
  }

  @override
  Future<Uint8List?> thumbnail(String attachmentId) async => null;
}

class FakeCaptureSource implements EvidenceCaptureSource {
  CapturedEvidence? photo = capturedPhoto;
  EvidenceFailureReason? failure;
  List<CapturedEvidence> interrupted = const [];
  bool isRecording = false;

  @override
  bool hasCamera = true;

  @override
  Future<CapturedEvidence?> takePhoto() async {
    final reason = failure;
    if (reason != null) throw EvidenceException(reason);
    return photo;
  }

  @override
  Future<CapturedEvidence?> choosePhoto() => takePhoto();

  @override
  Future<CapturedEvidence?> recordVideo() => takePhoto();

  @override
  Future<CapturedEvidence?> chooseVideo() => takePhoto();

  @override
  Future<CapturedEvidence?> chooseAudio() => takePhoto();

  @override
  Future<CapturedEvidence?> chooseDocument() => takePhoto();

  @override
  Future<List<CapturedEvidence>> recoverInterruptedCaptures() async =>
      interrupted;

  @override
  Future<void> startVoiceNote() async {
    final reason = failure;
    if (reason != null) throw EvidenceException(reason);
    isRecording = true;
  }

  @override
  Future<CapturedEvidence?> finishVoiceNote() async {
    isRecording = false;
    return capturedVoiceNote;
  }

  @override
  Future<void> discardVoiceNote() async => isRecording = false;
}
