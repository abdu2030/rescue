import 'evidence_attachment.dart';

enum EvidenceFailureReason {
  permissionDenied,
  captureFailed,
  unsupportedType,
  emptyFile,
  fileTooLarge,
  tooManyFiles,
  reportStorageFull,
  appStorageFull,
  deviceStorageLow,
  deviceStorageFull,
  storageUnavailable,
}

class EvidenceException implements Exception {
  const EvidenceException(this.reason);

  final EvidenceFailureReason reason;

  @override
  String toString() => 'EvidenceException(${reason.name})';
}

/// Limits that keep one report, or one device, from exhausting local storage.
class EvidencePolicy {
  const EvidencePolicy({
    this.maxPhotoBytes = 20 * megabyte,
    this.maxVideoBytes = 60 * megabyte,
    this.maxAudioBytes = 15 * megabyte,
    this.maxDocumentBytes = 10 * megabyte,
    this.maxImportBytes = 400 * megabyte,
    this.maxFilesPerReport = 10,
    this.maxReportBytes = 150 * megabyte,
    this.maxTotalBytes = 600 * megabyte,
    this.minFreeBytes = 200 * megabyte,
    this.maxVideoDuration = const Duration(seconds: 30),
    this.maxVoiceNoteDuration = const Duration(minutes: 3),
    this.unfinishedDraftLifetime = const Duration(hours: 72),
    this.closedReportEvidenceLifetime = const Duration(days: 30),
  });

  static const megabyte = 1024 * 1024;

  final int maxPhotoBytes;
  final int maxVideoBytes;
  final int maxAudioBytes;
  final int maxDocumentBytes;

  /// Upper bound on a photo or video that may still be compressed to fit.
  final int maxImportBytes;
  final int maxFilesPerReport;
  final int maxReportBytes;
  final int maxTotalBytes;

  /// Evidence is refused when the phone would have less free space than this.
  final int minFreeBytes;
  final Duration maxVideoDuration;
  final Duration maxVoiceNoteDuration;

  /// Unfinished drafts and their evidence are deleted after this long without
  /// an edit. Saved reports are never deleted by this rule.
  final Duration unfinishedDraftLifetime;

  /// Evidence of a cancelled or refused report is deleted after this long.
  final Duration closedReportEvidenceLifetime;

  int maxFileBytes(EvidenceKind kind) => switch (kind) {
    EvidenceKind.photo => maxPhotoBytes,
    EvidenceKind.video => maxVideoBytes,
    EvidenceKind.voiceNote || EvidenceKind.audio => maxAudioBytes,
    EvidenceKind.document => maxDocumentBytes,
  };

  /// Whether an oversized original may be replaced by a compressed copy.
  bool canCompress(EvidenceKind kind) =>
      kind == EvidenceKind.photo || kind == EvidenceKind.video;

  /// Throws when adding [byteLength] more bytes would break a report or device
  /// limit. [freeBytes] is null when the phone does not say how much is free.
  void checkRoom({
    required int byteLength,
    required int reportFileCount,
    required int reportBytes,
    required int totalBytes,
    int? freeBytes,
  }) {
    if (reportFileCount >= maxFilesPerReport) {
      throw const EvidenceException(EvidenceFailureReason.tooManyFiles);
    }
    if (reportBytes + byteLength > maxReportBytes) {
      throw const EvidenceException(EvidenceFailureReason.reportStorageFull);
    }
    if (totalBytes + byteLength > maxTotalBytes) {
      throw const EvidenceException(EvidenceFailureReason.appStorageFull);
    }
    if (freeBytes != null && freeBytes - byteLength < minFreeBytes) {
      throw const EvidenceException(EvidenceFailureReason.deviceStorageLow);
    }
  }
}
