import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

/// An invented alert. Only development builds show it, so its text is not in
/// the language files.
class ExampleAlert extends StatelessWidget {
  const ExampleAlert({super.key});

  @override
  Widget build(BuildContext context) => const InfoBand(
    icon: RescueIcons.urgent,
    title: 'Public safety alert',
    body: 'Heavy rain warning for Bole and nearby areas. Avoid low crossings.',
    tone: RescueTone.critical,
  );
}
