import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/evidence_attachment.dart';
import '../../domain/entities/evidence_policy.dart';
import '../../domain/incident_reporting_services.dart';

enum EvidenceActivity {
  idle,

  /// The camera, a picker, or a permission prompt is open.
  capturing,

  recording,

  /// A captured file is being encrypted and is not stored yet.
  securing,
}

class EvidenceController extends ChangeNotifier {
  EvidenceController({
    required EvidenceServices services,
    required String draftId,
    String? interruptedDraftId,
    required Future<void> Function() persistDraft,
  }) : _services = services,
       _draftId = draftId,
       _interruptedDraftId = interruptedDraftId,
       _persistDraft = persistDraft;

  final EvidenceServices _services;
  final String _draftId;

  /// The report that was open when the system closed the app.
  final String? _interruptedDraftId;

  /// Evidence refers to a stored draft, so the draft is stored first. That also
  /// makes it the one that was changed last, see [_interruptedDraftId].
  final Future<void> Function() _persistDraft;

  final Map<String, Future<Uint8List?>> _thumbnails = {};
  List<EvidenceAttachment> _attachments = const [];
  EvidenceActivity _activity = EvidenceActivity.idle;
  EvidenceFailureReason? _failure;
  Duration _recorded = Duration.zero;
  Timer? _recordingTimer;
  bool _isDisposed = false;

  List<EvidenceAttachment> get attachments => _attachments;
  EvidenceActivity get activity => _activity;
  EvidenceFailureReason? get failure => _failure;
  Duration get recorded => _recorded;
  EvidencePolicy get policy => _services.policy;
  bool get hasCamera => _services.capture.hasCamera;
  bool get isFull => _attachments.length >= policy.maxFilesPerReport;
  bool get canAdd => _activity == EvidenceActivity.idle && !isFull;

  /// Loads stored evidence, then adds media captured just before the system
  /// closed the app to the report it was made for.
  Future<void> load() async {
    try {
      _attachments = await _services.repository.attachmentsFor(_draftId);
      _notify();
      final recovered = await _services.capture.recoverInterruptedCaptures();
      for (final captured in recovered) {
        if (_interruptedDraftId == _draftId) {
          await _store(captured);
        } else if (_interruptedDraftId case final other?) {
          await _storeForOther(other, captured);
        }
        // Its report was deleted. The file goes at the next start.
      }
    } on EvidenceException catch (error) {
      _finish(failure: error.reason);
    } on Object {
      _finish(failure: EvidenceFailureReason.storageUnavailable);
    }
  }

  Future<void> takePhoto() => _capture(_services.capture.takePhoto);
  Future<void> choosePhoto() => _capture(_services.capture.choosePhoto);
  Future<void> recordVideo() => _capture(_services.capture.recordVideo);
  Future<void> chooseVideo() => _capture(_services.capture.chooseVideo);
  Future<void> chooseAudio() => _capture(_services.capture.chooseAudio);
  Future<void> chooseDocument() => _capture(_services.capture.chooseDocument);

  Future<void> startVoiceNote() async {
    if (!canAdd) return;
    _begin(EvidenceActivity.capturing);
    try {
      await _services.capture.startVoiceNote();
    } on EvidenceException catch (error) {
      return _finish(failure: error.reason);
    }
    _recorded = Duration.zero;
    _begin(EvidenceActivity.recording);
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _recorded += const Duration(seconds: 1);
      if (_recorded >= policy.maxVoiceNoteDuration) {
        unawaited(finishVoiceNote());
      } else {
        _notify();
      }
    });
    // The wizard was closed while the permission prompt was open.
    if (_isDisposed) await discardVoiceNote();
  }

  Future<void> finishVoiceNote() async {
    if (_activity != EvidenceActivity.recording) return;
    _recordingTimer?.cancel();
    _begin(EvidenceActivity.securing);
    await _import(_services.capture.finishVoiceNote);
  }

  Future<void> discardVoiceNote() async {
    if (_activity != EvidenceActivity.recording) return;
    _recordingTimer?.cancel();
    try {
      await _services.capture.discardVoiceNote();
      _finish();
    } on EvidenceException catch (error) {
      _finish(failure: error.reason);
    }
  }

  Future<void> remove(String attachmentId) async {
    try {
      await _services.repository.remove(attachmentId);
      _attachments = [
        for (final attachment in _attachments)
          if (attachment.attachmentId != attachmentId) attachment,
      ];
      _thumbnails.remove(attachmentId);
      _notify();
    } on Object {
      _failure = EvidenceFailureReason.storageUnavailable;
      _notify();
    }
  }

  Future<Uint8List?> thumbnail(String attachmentId) {
    return _thumbnails[attachmentId] ??= _services.repository.thumbnail(
      attachmentId,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    // Keep a recording that is still running; its draft is kept too.
    if (_activity == EvidenceActivity.recording) unawaited(finishVoiceNote());
    super.dispose();
  }

  Future<void> _capture(Future<CapturedEvidence?> Function() capture) async {
    if (!canAdd) return;
    _begin(EvidenceActivity.capturing);
    await _import(capture);
  }

  Future<void> _import(Future<CapturedEvidence?> Function() capture) async {
    try {
      await _persistDraft();
    } on Object {
      // Continue: storing then fails with a reason and removes the plaintext.
    }
    try {
      final captured = await capture();
      if (captured == null) return _finish();
      await _store(captured);
    } on EvidenceException catch (error) {
      _finish(failure: error.reason);
    } on Object {
      _finish(failure: EvidenceFailureReason.storageUnavailable);
    }
  }

  Future<void> _store(CapturedEvidence captured) async {
    _begin(EvidenceActivity.securing);
    var isStored = false;
    try {
      await for (final attachment in _services.repository.store(
        _draftId,
        captured,
      )) {
        _upsert(attachment);
        if (isStored) {
          _notify();
        } else {
          // The first result is durable. What follows is an optional preview,
          // which must not hold up the report or the next capture.
          isStored = true;
          _finish();
        }
      }
    } on Object {
      if (!isStored) rethrow;
    }
  }

  /// A failure is not shown, because it says nothing about the open report.
  Future<void> _storeForOther(String draftId, CapturedEvidence captured) async {
    try {
      await _services.repository.store(draftId, captured).drain<void>();
    } on Object {
      return;
    }
  }

  void _upsert(EvidenceAttachment attachment) {
    final index = _attachments.indexWhere(
      (existing) => existing.attachmentId == attachment.attachmentId,
    );
    if (index < 0) {
      _attachments = [..._attachments, attachment];
      return;
    }
    _thumbnails.remove(attachment.attachmentId);
    _attachments = [..._attachments]..[index] = attachment;
  }

  void _begin(EvidenceActivity activity) {
    _activity = activity;
    _failure = null;
    _notify();
  }

  void _finish({EvidenceFailureReason? failure}) {
    _activity = EvidenceActivity.idle;
    _failure = failure;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }
}
