import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../widgets/example_alert.dart';

class EmergencyHomeScreen extends StatelessWidget {
  const EmergencyHomeScreen({
    super.key,
    required this.showsExamples,
    required this.sosField,
    required this.onReport,
    required this.onMyReports,
    required this.onReadiness,
  });

  /// Shows an invented alert, which must never be taken for a real one.
  final bool showsExamples;

  /// Always in the same place and within reach of the thumb, however large the
  /// text is.
  final Widget sosField;
  final VoidCallback onReport;
  final VoidCallback onMyReports;
  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      children: [
        Expanded(
          child: RescuePageScaffold(
            children: [
              ScreenHeading(texts.homeHeading),
              const SizedBox(height: RescueSpace.s),
              Text(texts.homeIntro),
              const SizedBox(height: RescueSpace.edge),
              SignRows(
                children: [
                  SignRow(
                    icon: RescueIcons.write,
                    title: texts.homeReport,
                    onTap: onReport,
                  ),
                  SignRow(
                    icon: RescueIcons.reports,
                    title: texts.myReports,
                    details: [texts.homeMyReportsNote],
                    onTap: onMyReports,
                  ),
                  SignRow(
                    icon: RescueIcons.readiness,
                    title: texts.readinessTitle,
                    details: [texts.readinessSubtitle],
                    onTap: onReadiness,
                  ),
                ],
              ),
              const SizedBox(height: RescueSpace.edge),
              if (showsExamples) ...[
                const ExampleAlert(),
                const SizedBox(height: RescueSpace.edge),
              ],
              Text(texts.homeNoReplacement),
            ],
          ),
        ),
        sosField,
      ],
    );
  }
}
