import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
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
        Text(
          'Review and submit',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const InfoBand(
          icon: Icons.privacy_tip_outlined,
          title: 'Privacy notice',
          body:
              'Your report is saved securely on this phone and shared only through authorised RescueMesh delivery paths.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        ReviewRow('Incident type', draft.type, Icons.emergency_outlined),
        ReviewRow(
          'Description',
          draft.description.isEmpty
              ? 'No description added'
              : draft.description,
          Icons.notes_outlined,
        ),
        ReviewRow('Urgency', draft.urgency, Icons.priority_high_outlined),
        ReviewRow(
          'Timestamp',
          draft.formattedReportedAt,
          Icons.schedule_outlined,
        ),
        ReviewRow('Location', draft.locationMode, Icons.place_outlined),
        ReviewRow(
          'Location source',
          '${draft.locationSource}, about ${draft.locationAccuracyMeters} m accuracy',
          Icons.my_location_outlined,
        ),
        ReviewRow(
          'People affected',
          '${draft.peopleAffected}, injured or trapped: ${draft.hasInjuredOrTrapped ? "yes" : "no"}',
          Icons.groups_outlined,
        ),
        ReviewRow(
          'Accessibility needs',
          draft.hasAccessibilityNeeds ? 'Yes' : 'No',
          Icons.accessible_forward_outlined,
        ),
        ReviewRow(
          'Immediate hazard',
          draft.hasImmediateHazard ? 'Yes' : 'No',
          Icons.warning_amber_outlined,
        ),
        ReviewRow(
          'Visibility preference',
          draft.visibilityPreference,
          Icons.visibility_outlined,
        ),
        const ReviewRow(
          'Identity sharing',
          'Share minimal identity until authorised help responds',
          Icons.badge_outlined,
        ),
        ReviewRow(
          'Attachments',
          attachments.isEmpty
              ? 'None'
              : attachments.map(evidenceSummary).join('\n'),
          Icons.attach_file_outlined,
        ),
      ],
    );
  }
}
