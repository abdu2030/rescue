import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/evidence_attachment.dart';
import '../../domain/entities/incident_report_draft.dart';
import '../evidence_text.dart';

class ReviewStep extends StatelessWidget {
  const ReviewStep({super.key, required this.draft, required this.attachments});

  final IncidentReportDraft draft;
  final List<EvidenceAttachment> attachments;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const ScreenHeading('Review and submit'),
        const SizedBox(height: 8),
        const InfoBand(
          icon: RescueIcons.privacy,
          title: 'Privacy notice',
          body:
              'Your report is saved securely on this phone and shared only through authorised RescueMesh delivery paths.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        ReviewRow('Incident type', draft.type, RescueIcons.emergency),
        ReviewRow(
          'Description',
          draft.description.isEmpty
              ? 'No description added'
              : draft.description,
          RescueIcons.text,
        ),
        ReviewRow('Urgency', draft.urgency, RescueIcons.urgent),
        ReviewRow('Timestamp', draft.formattedReportedAt, RescueIcons.time),
        ReviewRow(
          'Place',
          draft.placeDescription.isEmpty ? 'Not known' : draft.placeDescription,
          RescueIcons.place,
        ),
        ReviewRow(
          'People affected',
          '${draft.peopleAffected}, injured or trapped: ${draft.hasInjuredOrTrapped ? "yes" : "no"}',
          RescueIcons.people,
        ),
        ReviewRow(
          'Accessibility needs',
          draft.hasAccessibilityNeeds ? 'Yes' : 'No',
          RescueIcons.accessibility,
        ),
        ReviewRow(
          'Immediate hazard',
          draft.hasImmediateHazard ? 'Yes' : 'No',
          RescueIcons.warning,
        ),
        ReviewRow(
          'Visibility preference',
          draft.visibilityPreference,
          RescueIcons.seen,
        ),
        const ReviewRow(
          'Identity sharing',
          'Share minimal identity until authorised help responds',
          RescueIcons.identity,
        ),
        ReviewRow(
          'Attachments',
          attachments.isEmpty
              ? 'None'
              : attachments.map(evidenceSummary).join('\n'),
          RescueIcons.attachment,
        ),
      ],
    );
  }
}
