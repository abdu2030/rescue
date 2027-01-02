import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../../domain/pinned_point.dart';
import '../map_tools.dart';
import '../pages/pin_page.dart';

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
    final point = await tools.open<PinnedPoint>(
      PinPage(tools: tools, start: controller.here?.point, isHere: true),
    );
    if (point != null) controller.mark(point);
  }
}
