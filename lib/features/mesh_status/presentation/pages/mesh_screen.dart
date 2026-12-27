import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class MeshScreen extends StatelessWidget {
  const MeshScreen({super.key, required this.onReadiness});

  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: RescueIcons.network,
          label: 'No nearby phones',
          message:
              'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.',
          tone: RescueTone.warning,
        ),
        ActionTile(
          icon: RescueIcons.readiness,
          title: 'Is this phone ready?',
          subtitle: 'Check space, battery, internet, and permissions',
          onTap: onReadiness,
        ),
      ],
    );
  }
}
