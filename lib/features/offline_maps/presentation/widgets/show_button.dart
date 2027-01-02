import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../map_tools.dart';

/// Goes to the map, or says that it does not reach so far.
class ShowButton extends StatelessWidget {
  const ShowButton(
    this.point, {
    super.key,
    required this.tools,
    required this.onShow,
  });

  final MapPoint point;
  final MapTools tools;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Padding(
      padding: const EdgeInsets.only(bottom: RescueSpace.m),
      child: SizedBox(
        width: double.infinity,
        child: tools.controller.isOnMap(point)
            ? FilledButton.icon(
                onPressed: () {
                  onShow();
                  tools.onMap();
                },
                icon: const Icon(RescueIcons.map),
                label: Text(texts.mapShow),
              )
            : Text(texts.mapNotOnMap),
      ),
    );
  }
}
