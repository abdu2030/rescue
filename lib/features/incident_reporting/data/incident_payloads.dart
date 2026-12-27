import '../../../core/persistence/evidence_store.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/incident_report_draft.dart';

/// The first message of an SOS. Extra questions follow later as revisions.
Map<String, Object?> sosDetails({
  required DateTime capturedAt,
  required String languageCode,
}) => {
  'capturedAt': protocolTimestamp(capturedAt),
  'language': languageCode,
  'location': describedLocation(''),
};

/// Everything the person entered. Choices are codes, so that receivers can show
/// the report in their own language.
Map<String, Object?> reportDetails(
  IncidentReportDraft draft,
  List<EvidenceAttachmentRecord> evidence,
) {
  return {
    'capturedAt': protocolTimestamp(draft.reportedAt),
    'incidentType': draft.type.name,
    'urgency': draft.urgency.name,
    'location': describedLocation(draft.placeDescription),
    'description': draft.description.trim(),
    'peopleAffected': draft.peopleAffected,
    'hasInjuredOrTrapped': draft.hasInjuredOrTrapped,
    'hasAccessibilityNeeds': draft.hasAccessibilityNeeds,
    'hasImmediateHazard': draft.hasImmediateHazard,
    'visibility': draft.visibilityPreference.name,
    'evidence': [
      for (final attachment in evidence)
        {
          'attachmentId': attachment.attachmentId,
          'kind': attachment.kind,
          'origin': attachment.origin,
          'files': [
            for (final file in attachment.variants)
              if (file.variant != 'thumbnail')
                {
                  'variant': file.variant,
                  'mimeType': file.mimeType,
                  'byteLength': file.byteLength,
                  'contentHash': file.contentHash,
                },
          ],
        },
    ],
  };
}
