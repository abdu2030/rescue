import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../map_tools.dart';
import '../widgets/share_part.dart';
import '../widgets/show_button.dart';
import '../widgets/way_part.dart';

/// Any point, for example one that somebody sent.
class PointPage extends StatelessWidget {
  const PointPage(
    this.point, {
    super.key,
    required this.tools,
    this.isShared = false,
  });

  final MapPoint point;
  final MapTools tools;

  /// It came with a link from another app.
  final bool isShared;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tools.controller,
    builder: (context, _) {
      final texts = context.texts;
      final danger = tools.controller.dangerAt(point);
      return RescueDetailPage(
        title: isShared ? texts.findShared : texts.mapPoint,
        children: [
          if (danger != null) ...[
            InfoBand(
              icon: RescueIcons.hazard,
              tone: RescueTone.warning,
              title: texts.mapPointInDanger,
              body: danger.name,
            ),
            const SizedBox(height: RescueSpace.l),
          ],
          WayPart(point, tools: tools),
          const SizedBox(height: RescueSpace.l),
          ShowButton(
            point,
            tools: tools,
            onShow: () => tools.controller.choosePoint(point),
          ),
          SharePart(point, tools: tools, label: texts.mapShare),
        ],
      );
    },
  );
}
