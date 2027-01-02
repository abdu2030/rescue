import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../controllers/sos_controller.dart';

/// What the SOS says about the position, while the person answers questions.
class SosPositionRow extends StatelessWidget {
  const SosPositionRow({
    super.key,
    required this.controller,
    required this.tools,
  });

  final SosController controller;
  final PositionTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return switch (controller.search) {
      null => const SizedBox.shrink(),
      PositionSearch(choice: PositionChoice.none) => SignRow(
        icon: RescueIcons.noPosition,
        title: texts.sosPositionNone,
        details: [texts.sosPositionNoneNote],
      ),
      final search => PositionState(
        search,
        openSettings: tools.openSettings,
        told: controller.place.position,
        title: sosPositionTitle(texts, controller),
        canRepeat: false,
      ),
    };
  }
}

/// Null as long as it is not true.
String? sosPositionTitle(RescueLocalizations texts, SosController controller) =>
    controller.isPlaceStored ? texts.sosPositionTold : null;
