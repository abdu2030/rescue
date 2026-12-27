import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/evidence_attachment.dart';
import '../../domain/entities/incident_report_draft.dart';
import '../evidence_text.dart';
import '../report_texts.dart';

class ReviewStep extends StatelessWidget {
  const ReviewStep({super.key, required this.draft, required this.attachments});

  final IncidentReportDraft draft;
  final List<EvidenceAttachment> attachments;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.reviewHeading),
        const SizedBox(height: 8),
        InfoBand(
          icon: RescueIcons.privacy,
          title: texts.reviewPrivacy,
          body: texts.reviewPrivacyNote,
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        ReviewRow(
          texts.reviewType,
          texts.incidentType(draft.type.name),
          RescueIcons.emergency,
        ),
        ReviewRow(
          texts.reviewDescription,
          draft.description.isEmpty
              ? texts.reviewNoDescription
              : draft.description,
          RescueIcons.text,
        ),
        ReviewRow(
          texts.reviewUrgency,
          urgencyText(texts, draft.urgency),
          RescueIcons.urgent,
        ),
        ReviewRow(
          texts.reviewTime,
          draft.formattedReportedAt,
          RescueIcons.time,
        ),
        ReviewRow(
          texts.place,
          draft.placeDescription.isEmpty
              ? texts.placeUnknown
              : draft.placeDescription,
          RescueIcons.place,
        ),
        ReviewRow(
          texts.peopleAffected,
          texts.reviewPeople(
            draft.peopleAffected,
            '${draft.hasInjuredOrTrapped}',
          ),
          RescueIcons.people,
        ),
        ReviewRow(
          texts.reviewAccessibility,
          draft.hasAccessibilityNeeds ? texts.yes : texts.no,
          RescueIcons.accessibility,
        ),
        ReviewRow(
          texts.reviewHazard,
          draft.hasImmediateHazard ? texts.yes : texts.no,
          RescueIcons.warning,
        ),
        ReviewRow(
          texts.visibilityLabel,
          visibilityText(texts, draft.visibilityPreference),
          RescueIcons.seen,
        ),
        ReviewRow(
          texts.reviewIdentity,
          texts.reviewIdentityNote,
          RescueIcons.identity,
        ),
        ReviewRow(
          texts.reviewAttachments,
          attachments.isEmpty
              ? texts.reviewNoAttachments
              : [
                  for (final attachment in attachments)
                    evidenceSummary(texts, attachment),
                ].join('\n'),
          RescueIcons.attachment,
        ),
      ],
    );
  }
}
