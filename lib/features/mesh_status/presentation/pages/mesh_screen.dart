import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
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
        InfoBand(
          icon: RescueIcons.network,
          title: texts.nearbyNone,
          body: texts.nearbyNote,
          tone: RescueTone.warning,
        ),
        SignRow(
          icon: RescueIcons.readiness,
          title: texts.readinessTitle,
          details: [texts.readinessSubtitle],
          onTap: onReadiness,
        ),
      ],
    );
  }
}
