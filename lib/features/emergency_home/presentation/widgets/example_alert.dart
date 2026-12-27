import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

/// Shows where alerts will be. Only development builds have it, so its text is
/// not in the language files.
///
/// Nobody may take it for a real alert, not even after reading only one line. So
/// it has no red sign, and each sentence says that it is an example.
class ExampleAlert extends StatelessWidget {
  const ExampleAlert({super.key});

  @override
  Widget build(BuildContext context) => const InfoBand(
    icon: RescueIcons.info,
    title: 'Example, not a real alert',
    body: 'Real alerts will be shown here, for example about heavy rain.',
    tone: RescueTone.exercise,
  );
}
