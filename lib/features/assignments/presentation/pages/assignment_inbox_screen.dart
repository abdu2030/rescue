import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/filter_bar.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/report_tile.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class AssignmentInboxScreen extends StatelessWidget {
  const AssignmentInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: Icons.sync_outlined,
          label: 'Synchronising',
          message:
              'New assignments are checked when internet or mesh paths are available.',
          tone: RescueTone.info,
        ),
        const FilterBar(labels: ['All', 'Critical', 'Near me', 'Unaccepted']),
        const SizedBox(height: 16),
        const AssignmentSummaryCard(
          severity: 'Critical',
          title: 'Medical emergency - possible trauma',
          distance: '1.2 km',
          accuracy: 'Location accuracy 18 m',
          deadline: 'Respond by 14:40',
          hazards: 'Flood water nearby',
        ),
        const SizedBox(height: 8),
        const AssignmentSummaryCard(
          severity: 'High',
          title: 'Road incident - blocked lane',
          distance: '2.8 km',
          accuracy: 'Location accuracy 42 m',
          deadline: 'Respond by 15:05',
          hazards: 'Traffic hazard',
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AssignmentDetailScreen()),
          ),
          icon: const Icon(Icons.assignment_turned_in_outlined),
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
          icon: Icons.medical_services_outlined,
          title: 'Medical emergency - possible trauma',
          body:
              'Verified: location and first report. Unverified: number of injured people.',
          tone: RescueTone.critical,
        ),
        const SizedBox(height: 16),
        const SectionTitle('Field actions'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            ActionChip(label: Text('Accept')),
            ActionChip(label: Text('Decline with reason')),
            ActionChip(label: Text('Start route')),
            ActionChip(label: Text('Mark en route')),
            ActionChip(label: Text('Mark on scene')),
            ActionChip(label: Text('Request resources')),
            ActionChip(label: Text('Add signed field note')),
            ActionChip(label: Text('Begin handover')),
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
          icon: const Icon(Icons.swap_horiz_outlined),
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
          icon: Icons.swap_horiz_outlined,
          title: 'Team Alpha to Team Bravo',
          body:
              'Current status: on scene. Unfinished action: casualty count confirmation.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        const TextField(
          minLines: 4,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: 'Signed handover note',
            hintText:
                'Summarise safety risks, resources transferred, and next action.',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.verified_outlined),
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
        StatusStrip(
          icon: Icons.map_outlined,
          label: 'Field map',
          message: '12 incidents visible in authorised area. 4 teams active.',
          tone: RescueTone.info,
        ),
        MapPreview(height: 280),
        SizedBox(height: 16),
        InfoBand(
          icon: Icons.warning_amber_outlined,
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
        ReportTile(
          title: 'Flood reports near Bole bridge',
          status: 'Merge review required',
          time: '3 reports since 13:48',
          icon: Icons.merge_type_outlined,
          tone: RescueTone.warning,
        ),
        ReportTile(
          title: 'Medical emergency near Kazanchis',
          status: 'Responder assigned',
          time: 'Updated at 14:35',
          icon: Icons.medical_services_outlined,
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
          icon: Icons.groups_outlined,
          title: 'Team Alpha',
          body:
              '2 responders. En route to medical emergency. Last update 2 minutes ago.',
          tone: RescueTone.safe,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: Icons.groups_outlined,
          title: 'Team Delta',
          body:
              'Available near Bole. Low battery mode active; media transfers paused.',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}

class AssignmentSummaryCard extends StatelessWidget {
  const AssignmentSummaryCard({
    super.key,
    required this.severity,
    required this.title,
    required this.distance,
    required this.accuracy,
    required this.deadline,
    required this.hazards,
  });

  final String severity;
  final String title;
  final String distance;
  final String accuracy;
  final String deadline;
  final String hazards;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StateTag(
            icon: Icons.priority_high_outlined,
            label: severity,
            tone: severity == 'Critical'
                ? RescueTone.critical
                : RescueTone.warning,
          ),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StateTag(
                icon: Icons.near_me_outlined,
                label: distance,
                tone: RescueTone.info,
              ),
              StateTag(
                icon: Icons.my_location_outlined,
                label: accuracy,
                tone: RescueTone.safe,
              ),
              StateTag(
                icon: Icons.schedule_outlined,
                label: deadline,
                tone: RescueTone.warning,
              ),
              StateTag(
                icon: Icons.warning_amber_outlined,
                label: hazards,
                tone: RescueTone.critical,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
