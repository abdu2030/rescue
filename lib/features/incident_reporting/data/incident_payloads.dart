import '../../../core/persistence/evidence_store.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/incident_report_draft.dart';

/// The first message of an SOS. Extra questions follow later as revisions.
Map<String, Object?> sosDetails({
  required DateTime capturedAt,
  required String languageCode,
}) => {
  'capturedAt': protocolTimestamp(capturedAt),
  'language': languageCode,
  'location': _unknownLocation,
};

/// Everything the person entered. Stable codes replace the English labels, so
/// that receivers can show the report in their own language.
Map<String, Object?> reportDetails(
  IncidentReportDraft draft,
  List<EvidenceAttachmentRecord> evidence,
) {
  final place = draft.placeDescription.trim();
  return {
    'capturedAt': protocolTimestamp(draft.reportedAt),
    'incidentType': _incidentTypes[draft.type] ?? 'other',
    'urgency': _urgencies[draft.urgency]?.code ?? 'lifeThreatening',
    'location': place.isEmpty
        ? _unknownLocation
        : {'source': 'reporterDescription', 'description': place},
    'description': draft.description.trim(),
    'peopleAffected': draft.peopleAffected,
    'hasInjuredOrTrapped': draft.hasInjuredOrTrapped,
    'hasAccessibilityNeeds': draft.hasAccessibilityNeeds,
    'hasImmediateHazard': draft.hasImmediateHazard,
    'visibility':
        _visibilities[draft.visibilityPreference] ?? 'authorisedResponders',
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

MessagePriority reportPriority(IncidentReportDraft draft) =>
    _urgencies[draft.urgency]?.priority ?? MessagePriority.critical;

const _unknownLocation = {'source': 'unknown'};

const _incidentTypes = {
  'Medical emergency': 'medical',
  'Fire': 'fire',
  'Flood': 'flood',
  'Building collapse': 'buildingCollapse',
  'Violence or security threat': 'violence',
  'Missing or trapped person': 'missingOrTrapped',
  'Road incident': 'road',
  'Other emergency': 'other',
};

const _urgencies = <String, ({String code, MessagePriority priority})>{
  'Life-threatening': (
    code: 'lifeThreatening',
    priority: MessagePriority.critical,
  ),
  'High urgency': (code: 'high', priority: MessagePriority.urgent),
  'Needs help soon': (code: 'soon', priority: MessagePriority.normal),
  'Information only': (code: 'information', priority: MessagePriority.low),
};

const _visibilities = {
  'Share with authorised responders only': 'authorisedResponders',
  'Share with nearby relay devices': 'relayDevices',
  'Public safety alert if approved': 'publicIfApproved',
};
