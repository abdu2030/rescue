import '../../../core/persistence/evidence_store.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/incident_report_draft.dart';
import '../domain/entities/sos_answer.dart';

/// The first message of an SOS. Extra questions follow later as revisions.
Map<String, Object?> sosDetails({
  required DateTime capturedAt,
  required String languageCode,
}) => {
  'capturedAt': protocolTimestamp(capturedAt),
  'language': languageCode,
  'location': describedLocation(''),
};

/// How fast phones pass a report on. One that does not say how urgent it is must
/// not wait behind others, and must not overtake a danger to life.
MessagePriority reportPriority(IncidentReportDraft draft) =>
    draft.urgency?.priority ?? MessagePriority.urgent;

/// What an answer changes in an SOS. Nothing is derived from it, so that a
/// coordinator can tell an answer from a guess.
Map<String, Object?> answerChanges(SosAnswer answer) => switch (answer) {
  WhatHappened(:final type) => {'incidentType': type.name},
  CanYouMove(:final mobility) => {'mobility': mobility.name},
  HowManyPeople(:final count, :final orMore) => {
    'peopleAffected': count,
    'peopleAffectedIsMinimum': orMore,
  },
  IsDangerNear(:final isNear) => {'hasImmediateHazard': isNear},
  WhereYouAre(:final place) => {'location': describedLocation(place)},
};

/// Everything the person entered. Choices are codes, so that receivers can show
/// the report in their own language. What the person did not say is left out, so
/// that nobody takes a guess for an answer.
Map<String, Object?> reportDetails(
  IncidentReportDraft draft,
  List<EvidenceAttachmentRecord> evidence,
) {
  return {
    'capturedAt': protocolTimestamp(draft.reportedAt),
    'incidentType': ?draft.type?.name,
    'urgency': ?draft.urgency?.name,
    'location': describedLocation(draft.placeDescription),
    if (draft.description.trim().isNotEmpty)
      'description': draft.description.trim(),
    'peopleAffected': ?draft.peopleAffected,
    if (draft.isPeopleMinimum) 'peopleAffectedIsMinimum': true,
    'hasInjuredOrTrapped': ?draft.hasInjuredOrTrapped,
    'hasAccessibilityNeeds': ?draft.hasAccessibilityNeeds,
    'hasImmediateHazard': ?draft.hasImmediateHazard,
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
