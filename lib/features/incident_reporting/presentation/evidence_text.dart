import '../../../core/formatting/byte_size.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/evidence_attachment.dart';
import '../domain/entities/evidence_policy.dart';

String evidenceSummary(
  RescueLocalizations texts,
  EvidenceAttachment attachment,
) => texts.evidenceSummary(
  texts.evidenceKind(attachment.kind.name),
  formatByteSize(attachment.byteLength),
);

String formatRecordingTime(Duration duration) {
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '${duration.inMinutes}:$seconds';
}

/// Says what happened and what the reporter can do next.
String evidenceFailureMessage(
  RescueLocalizations texts,
  EvidenceFailureReason reason,
  EvidencePolicy policy,
) => switch (reason) {
  EvidenceFailureReason.permissionDenied => texts.evidenceNoPermission,
  EvidenceFailureReason.captureFailed => texts.evidenceCaptureFailed,
  EvidenceFailureReason.unsupportedType => texts.evidenceUnsupported,
  EvidenceFailureReason.emptyFile => texts.evidenceEmpty,
  EvidenceFailureReason.fileTooLarge => texts.evidenceTooLarge,
  EvidenceFailureReason.tooManyFiles => texts.evidenceTooMany(
    policy.maxFilesPerReport,
  ),
  EvidenceFailureReason.reportStorageFull => texts.evidenceReportFull(
    formatByteSize(policy.maxReportBytes),
  ),
  EvidenceFailureReason.appStorageFull => texts.evidenceAppFull,
  EvidenceFailureReason.deviceStorageLow => texts.evidencePhoneLow,
  EvidenceFailureReason.deviceStorageFull => texts.evidencePhoneFull,
  EvidenceFailureReason.storageUnavailable => texts.evidenceStorageFailed,
};
