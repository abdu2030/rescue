import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class EmergencyTypeStep extends StatelessWidget {
  const EmergencyTypeStep({super.key, required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = <(String, IconData)>[
      ('Medical emergency', Icons.medical_services_outlined),
      ('Fire', Icons.local_fire_department_outlined),
      ('Flood', Icons.water_damage_outlined),
      ('Building collapse', Icons.domain_disabled_outlined),
      ('Violence or security threat', Icons.security_outlined),
      ('Missing or trapped person', Icons.person_search_outlined),
      ('Road incident', Icons.car_crash_outlined),
      ('Other emergency', Icons.report_problem_outlined),
    ];

    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: Icons.phone_android_outlined,
          label: 'Saved on this phone first',
          message: 'You can fill in a report without internet.',
          tone: RescueTone.info,
        ),
        Text(
          'Select the emergency',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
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
