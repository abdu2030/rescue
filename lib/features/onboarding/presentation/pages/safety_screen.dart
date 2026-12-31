import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.safety,
          title: texts.safetyExercise,
          body: texts.safetyExerciseNote,
          tone: RescueTone.info,
        ),
        const SizedBox(height: 12),
        InfoBand(
          icon: RescueIcons.flood,
          title: texts.safetyFlood,
          body: texts.safetyFloodNote,
          tone: RescueTone.flood,
        ),
      ],
    );
  }
}
