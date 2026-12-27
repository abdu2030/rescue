import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_bar.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../controllers/incident_report_controller.dart';

/// Around every page of a new report: a warning while it is not stored, and the
/// SOS key.
class ReportFrame extends StatelessWidget {
  const ReportFrame({
    super.key,
    required this.controller,
    required this.sosKey,
    this.actions,
    required this.body,
    required this.bottom,
  });

  final IncidentReportController controller;
  final Widget sosKey;

  /// In the bar at the top.
  final List<Widget>? actions;
  final Widget body;

  /// The main button, or a few words about what comes next.
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Scaffold(
      appBar: RescueAppBar(texts.reportTitle, actions: actions),
      // The bar is part of the body, so that the keyboard cannot cover it.
      body: Column(
        children: [
          Expanded(
            // With large text, the warning is too high for a small phone.
            child: NestedScrollView(
              headerSliverBuilder: (_, _) => [
                if (controller.isUnsaved)
                  SliverToBoxAdapter(
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          RescueSpace.edge,
                          RescueSpace.s,
                          RescueSpace.edge,
                          0,
                        ),
                        child: InfoBand(
                          icon: RescueIcons.warning,
                          title: texts.reportUnsaved,
                          body: texts.reportUnsavedNote,
                          tone: RescueTone.critical,
                        ),
                      ),
                    ),
                  ),
              ],
              body: body,
            ),
          ),
          ActionBar(
            sosKey: sosKey,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: bottom,
            ),
          ),
        ],
      ),
    );
  }
}
