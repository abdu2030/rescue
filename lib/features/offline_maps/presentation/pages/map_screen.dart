import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key, required this.showTeams, required this.onMaps});

  final bool showTeams;

  /// Opens the page with the saved maps. Null when this version has none.
  final VoidCallback? onMaps;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const InfoBand(
          icon: RescueIcons.map,
          title: 'This map is an example',
          body: 'A later version shows the saved map here.',
          tone: RescueTone.info,
        ),
        if (onMaps != null)
          SignRow(
            icon: RescueIcons.download,
            title: context.texts.mapsTitle,
            details: [context.texts.mapsSubtitle],
            onTap: onMaps,
          ),
        const SizedBox(height: 16),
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
        SignRows(
          children: [
            for (final (icon, title, tone) in [
              (RescueIcons.emergency, 'Incidents', RescueTone.critical),
              (RescueIcons.hospital, 'Hospitals', RescueTone.safe),
              (RescueIcons.safePlace, 'Safe points', RescueTone.safe),
              (RescueIcons.refused, 'Blocked roads', RescueTone.warning),
              if (showTeams)
                (RescueIcons.people, 'Authorised teams', RescueTone.info),
            ])
              SignRow(icon: icon, title: title, tone: tone),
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
