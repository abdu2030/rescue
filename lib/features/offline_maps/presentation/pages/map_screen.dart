import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key, required this.showTeams});

  final bool showTeams;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: RescueIcons.map,
          label: 'Offline map ready',
          message: 'Addis Ababa v2026.08 loaded. Updated today at 09:40.',
          tone: RescueTone.safe,
        ),
        const MapPreview(height: 260),
        const SizedBox(height: 16),
        const InfoBand(
          icon: RescueIcons.route,
          title: 'Route safety',
          body:
              'Conditions may have changed. Confirm that the route remains safe.',
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 16),
        const SectionTitle('Visible layers'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const StateTag(
              icon: RescueIcons.emergency,
              label: 'Incidents',
              tone: RescueTone.critical,
            ),
            const StateTag(
              icon: RescueIcons.hospital,
              label: 'Hospitals',
              tone: RescueTone.safe,
            ),
            const StateTag(
              icon: RescueIcons.safePlace,
              label: 'Safe points',
              tone: RescueTone.info,
            ),
            const StateTag(
              icon: RescueIcons.refused,
              label: 'Blocked roads',
              tone: RescueTone.warning,
            ),
            if (showTeams)
              const StateTag(
                icon: RescueIcons.people,
                label: 'Authorised teams',
                tone: RescueTone.info,
              ),
          ],
        ),
        const SizedBox(height: 16),
        const InfoBand(
          icon: RescueIcons.hospital,
          title: 'Tikur Anbessa Hospital',
          body:
              '2.4 km away. Emergency unit open. Source: organisation-issued map package.',
          tone: RescueTone.safe,
        ),
      ],
    );
  }
}
