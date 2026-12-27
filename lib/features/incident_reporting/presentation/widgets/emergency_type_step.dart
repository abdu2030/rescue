import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class EmergencyTypeStep extends StatelessWidget {
  const EmergencyTypeStep({super.key, required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = <(String, IconData)>[
      ('Medical emergency', RescueIcons.medical),
      ('Fire', RescueIcons.fire),
      ('Flood', RescueIcons.flood),
      ('Building collapse', RescueIcons.collapse),
      ('Violence or security threat', RescueIcons.violence),
      ('Missing or trapped person', RescueIcons.missingPerson),
      ('Road incident', RescueIcons.roadCrash),
      ('Other emergency', RescueIcons.otherEmergency),
    ];

    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: RescueIcons.phone,
          label: 'Saved on this phone first',
          message: 'You can fill in a report without internet.',
          tone: RescueTone.info,
        ),
        const ScreenHeading('Select the emergency'),
        const SizedBox(height: 8),
        const Text(
          'Choose the closest match. You can add details on the next screen.',
        ),
        const SizedBox(height: 16),
        for (final option in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ActionTile(
              icon: option.$2,
              title: option.$1,
              subtitle: 'Tap to continue',
              onTap: () => onSelected(option.$1),
            ),
          ),
      ],
    );
  }
}
