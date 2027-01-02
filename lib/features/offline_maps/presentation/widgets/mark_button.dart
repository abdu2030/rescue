import 'package:material_ui/material_ui.dart';

import '../../../../core/position/position.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/position_text.dart';
import '../../../../l10n/texts.dart';
import '../map_tools.dart';
import '../pages/pin_page.dart';

/// How exactly the map knows where the person is, and since when (MAP-004).
class HereLine extends StatelessWidget {
  const HereLine(this.here, {super.key, required this.now});

  final Position here;
  final DateTime now;

  @override
  Widget build(BuildContext context) =>
      Text(context.texts.mapYourPlace(positionText(context, here, now)));
}

/// Lets somebody say where they are. Without it nobody knows what is near.
class MarkButton extends StatelessWidget {
  const MarkButton({super.key, required this.tools});

  final MapTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final isMarked = tools.controller.here != null;
    final label = Text(isMarked ? texts.mapMarkAgain : texts.mapMark);
    const icon = Icon(RescueIcons.here);
    return isMarked
        ? OutlinedButton.icon(onPressed: _mark, icon: icon, label: label)
        : FilledButton.icon(onPressed: _mark, icon: icon, label: label);
  }

  Future<void> _mark() async {
    final controller = tools.controller;
    final point = await tools.open<Position>(
      PinPage(tools: tools, start: controller.here?.point, isHere: true),
    );
    if (point != null) controller.mark(point);
  }
}
