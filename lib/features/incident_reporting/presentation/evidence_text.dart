import '../domain/entities/evidence_attachment.dart';
import '../domain/entities/evidence_policy.dart';

String evidenceKindLabel(EvidenceKind kind) => switch (kind) {
  EvidenceKind.photo => 'Photo',
  EvidenceKind.video => 'Video',
  EvidenceKind.voiceNote => 'Voice note',
  EvidenceKind.audio => 'Audio file',
  EvidenceKind.document => 'Document',
};

String evidenceSummary(EvidenceAttachment attachment) {
  final kind = evidenceKindLabel(attachment.kind);
  return '$kind, ${formatByteSize(attachment.byteLength)}';
}

String formatByteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1000) return '${kilobytes.round()} KB';
  return '${(kilobytes / 1024).toStringAsFixed(1)} MB';
}

String formatRecordingTime(Duration duration) {
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '${duration.inMinutes}:$seconds';
}

/// Says what happened and what the reporter can do next.
String evidenceFailureMessage(
  EvidenceFailureReason reason,
  EvidencePolicy policy,
) => switch (reason) {
  EvidenceFailureReason.permissionDenied =>
    'RescueMesh does not have permission to use this. Allow it in the phone settings, or continue without it.',
  EvidenceFailureReason.captureFailed =>
    'Nothing was added. Try again, or continue without it.',
  EvidenceFailureReason.unsupportedType =>
    'This type of file cannot be added. Choose a different file.',
  EvidenceFailureReason.emptyFile =>
    'The file is empty, so it was not added. Try again.',
  EvidenceFailureReason.fileTooLarge =>
    'The file is too large, so it was not added. Choose a smaller one.',
  EvidenceFailureReason.tooManyFiles =>
    'A report can have up to ${policy.maxFilesPerReport} files. Remove one to add another.',
  EvidenceFailureReason.reportStorageFull =>
    'This report has reached its ${formatByteSize(policy.maxReportBytes)} limit. Remove a file to add another.',
  EvidenceFailureReason.appStorageFull =>
    'RescueMesh has reached its storage limit on this phone. Remove evidence you no longer need.',
  EvidenceFailureReason.deviceStorageFull =>
    'This phone is out of storage, so the file was not added. Free up space, or continue without it.',
  EvidenceFailureReason.storageUnavailable =>
    'The file could not be stored securely, so it was not added. Your report details are not affected.',
};
