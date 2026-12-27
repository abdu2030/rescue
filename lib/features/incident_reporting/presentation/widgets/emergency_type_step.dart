import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';

class EmergencyTypeStep extends StatelessWidget {
  const EmergencyTypeStep({super.key, required this.onSelected});

  final ValueChanged<IncidentType> onSelected;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.typeHeading),
        const SizedBox(height: 8),
        Text(texts.typeIntro),
        const SizedBox(height: 16),
        SignRows(
          children: [
            for (final type in IncidentType.values)
              SignRow(
                icon: RescueIcons.forIncident(type.name),
                title: texts.incidentType(type.name),
                onTap: () => onSelected(type),
              ),
          ],
        ),
      ],
    );
  }
}
