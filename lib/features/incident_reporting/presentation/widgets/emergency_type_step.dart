import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

class EmergencyTypeStep extends StatelessWidget {
  const EmergencyTypeStep({super.key, required this.onSelected});

  final ValueChanged<IncidentType> onSelected;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        StatusStrip(
          icon: RescueIcons.phone,
          label: texts.typeSavedFirst,
          message: texts.typeSavedFirstNote,
          tone: RescueTone.info,
        ),
        ScreenHeading(texts.typeHeading),
        const SizedBox(height: 8),
        Text(texts.typeIntro),
        const SizedBox(height: 16),
        for (final type in IncidentType.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ActionTile(
              icon: RescueIcons.forIncident(type.name),
              title: texts.incidentType(type.name),
              subtitle: texts.typeTap,
              onTap: () => onSelected(type),
            ),
          ),
      ],
    );
  }
}
