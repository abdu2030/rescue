import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/fact_strip.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class AssignmentInboxScreen extends StatelessWidget {
  const AssignmentInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const AssignmentSummary(
          icon: RescueIcons.medical,
          title: 'Possible trauma',
          severity: 'Critical',
          tone: RescueTone.critical,
          hazards: 'Flood water nearby',
          facts: [
            Fact('1.2 km', 'to go'),
            Fact('14:40', 'answer by'),
            Fact('18 m', 'location accuracy'),
          ],
        ),
        const SizedBox(height: 16),
        const AssignmentSummary(
          icon: RescueIcons.roadCrash,
          title: 'Blocked lane',
          severity: 'High',
          tone: RescueTone.warning,
          hazards: 'Traffic',
          facts: [
            Fact('2.8 km', 'to go'),
            Fact('15:05', 'answer by'),
            Fact('42 m', 'location accuracy'),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AssignmentDetailScreen()),
          ),
          icon: const Icon(RescueIcons.acceptTask),
          label: const Text('Open sample assignment'),
        ),
      ],
    );
  }
}

class AssignmentDetailScreen extends StatelessWidget {
  const AssignmentDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescueDetailPage(
      title: 'Assignment detail',
      children: [
        const InfoBand(
          icon: RescueIcons.medical,
          title: 'Medical emergency - possible trauma',
          body:
              'Verified: location and first report. Unverified: number of injured people.',
          tone: RescueTone.critical,
        ),
        const SizedBox(height: 16),
        const SectionTitle('Field actions'),
        SignRows(
          children: [
            for (final (icon, title) in const [
              (RescueIcons.confirm, 'Accept'),
              (RescueIcons.close, 'Decline with reason'),
              (RescueIcons.route, 'Start route'),
              (RescueIcons.distance, 'Mark en route'),
              (RescueIcons.place, 'Mark on scene'),
              (RescueIcons.people, 'Request resources'),
              (RescueIcons.write, 'Add signed field note'),
            ])
              SignRow(icon: icon, title: title, onTap: () {}),
          ],
        ),
        const SizedBox(height: 16),
        const SectionTitle('Offline checklist'),
        const CheckItem('Confirm scene is safe before approach', true),
        const CheckItem('Confirm exact location and access route', false),
        const CheckItem('Update casualty count', false),
        const CheckItem('Send signed status note', false),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const HandoverScreen())),
          icon: const Icon(RescueIcons.handOver),
          label: const Text('Begin handover'),
        ),
      ],
    );
  }
}

class HandoverScreen extends StatelessWidget {
  const HandoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescueDetailPage(
      title: 'Team handover',
      children: [
        const InfoBand(
          icon: RescueIcons.handOver,
          title: 'Team Alpha to Team Bravo',
          body:
              'Current status: on scene. Unfinished action: casualty count confirmation.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: 'Signed handover note',
          field: TextField(
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              hintText:
                  'Summarise safety risks, resources transferred, and next action.',
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () {},
          icon: const Icon(RescueIcons.verified),
          label: const Text('Request receiving-team acknowledgement'),
        ),
      ],
    );
  }
}

class CoordinatorMapScreen extends StatelessWidget {
  const CoordinatorMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.map,
          title: 'Field map',
          body: '12 incidents visible in authorised area. 4 teams active.',
          tone: RescueTone.info,
        ),
        SizedBox(height: 16),
        MapPreview(height: 280),
        SizedBox(height: 16),
        InfoBand(
          icon: RescueIcons.warning,
          title: 'Priority cluster',
          body:
              'Three flood reports within 700 metres. Merge review recommended before assignment.',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}

class CoordinatorIncidentsScreen extends StatelessWidget {
  const CoordinatorIncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        SignRow(
          title: 'Flood reports near Bole bridge',
          details: ['Merge review required'],
          note: '3 reports since 13:48',
          icon: RescueIcons.merge,
          tone: RescueTone.warning,
        ),
        SignRow(
          title: 'Medical emergency near Kazanchis',
          details: ['Responder assigned'],
          note: 'Updated at 14:35',
          icon: RescueIcons.medical,
          tone: RescueTone.safe,
        ),
      ],
    );
  }
}

class TeamsScreen extends StatelessWidget {
  const TeamsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.people,
          title: 'Team Alpha',
          body:
              '2 responders. En route to medical emergency. Last update 2 minutes ago.',
          tone: RescueTone.safe,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: RescueIcons.people,
          title: 'Team Delta',
          body:
              'Available near Bole. Low battery mode active; media transfers paused.',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}

class AssignmentSummary extends StatelessWidget {
  const AssignmentSummary({
    super.key,
    required this.icon,
    required this.title,
    required this.severity,
    required this.tone,
    required this.hazards,
    required this.facts,
  });

  final IconData icon;
  final String title;
  final String severity;
  final RescueTone tone;
  final String hazards;
  final List<Fact> facts;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SignRow(
        icon: icon,
        title: title,
        details: [severity, 'Hazard: $hazards'],
        tone: tone,
      ),
      FactStrip(facts),
    ],
  );
}
