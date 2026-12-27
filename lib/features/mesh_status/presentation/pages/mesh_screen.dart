import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

class MeshScreen extends StatelessWidget {
  const MeshScreen({super.key, required this.onReadiness});

  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        StatusStrip(
          icon: RescueIcons.network,
          label: texts.nearbyNone,
          message: texts.nearbyNote,
          tone: RescueTone.warning,
        ),
        ActionTile(
          icon: RescueIcons.readiness,
          title: texts.readinessTitle,
          subtitle: texts.readinessSubtitle,
          onTap: onReadiness,
        ),
      ],
    );
  }
}
