import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../design_system/tokens/rescue_type.dart';
import '../../../../l10n/texts.dart';
import '../widgets/example_alert.dart';

class EmergencyHomeScreen extends StatelessWidget {
  const EmergencyHomeScreen({
    super.key,
    required this.showsExamples,
    required this.onSos,
    required this.onReport,
    required this.onMyReports,
    required this.onReadiness,
  });

  /// Shows an invented alert, which must never be taken for a real one.
  final bool showsExamples;
  final VoidCallback onSos;
  final VoidCallback onReport;
  final VoidCallback onMyReports;
  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: _content(context)),
        // Always in the same place and within reach of the thumb, however large
        // the text is.
        Container(
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outline,
                width: RescueRule.part,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: RescueType.maxScaleOfLargeText,
              child: _sosButton(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sosButton(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: RescueColors.red,
      foregroundColor: RescueColors.paper,
      minimumSize: const Size.fromHeight(76),
      textStyle: Theme.of(context).textTheme.headlineSmall,
    ),
    onPressed: onSos,
    icon: const Icon(RescueIcons.sos, size: 28),
    label: Text(context.texts.homeSos),
  );

  Widget _content(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        StatusStrip(
          icon: RescueIcons.phone,
          label: texts.homeOfflineTitle,
          message: texts.homeOfflineNote,
          tone: RescueTone.info,
        ),
        ScreenHeading(texts.homeHeading),
        const SizedBox(height: 8),
        Text(texts.homeIntro),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(60),
            ),
            onPressed: onReport,
            icon: const Icon(RescueIcons.write),
            label: Text(texts.homeReport),
          ),
        ),
        const SizedBox(height: 12),
        ActionTile(
          icon: RescueIcons.reports,
          title: texts.myReports,
          subtitle: texts.homeMyReportsNote,
          onTap: onMyReports,
        ),
        const SizedBox(height: 8),
        ActionTile(
          icon: RescueIcons.readiness,
          title: texts.readinessTitle,
          subtitle: texts.readinessSubtitle,
          onTap: onReadiness,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final imageHeight = (constraints.maxWidth * 9 / 16)
                .clamp(150.0, 210.0)
                .toDouble();

            return ClipRRect(
              borderRadius: BorderRadius.zero,
              child: SizedBox(
                width: double.infinity,
                height: imageHeight,
                child: Image(
                  image: const AssetImage('assets/images/home_rescue_mesh.png'),
                  fit: BoxFit.cover,
                  semanticLabel: texts.homePicture,
                ),
              ),
            );
          },
        ),
        if (showsExamples) ...[
          const SizedBox(height: 16),
          const ExampleAlert(),
        ],
        const SizedBox(height: 16),
        ActionTile(
          icon: RescueIcons.safety,
          title: texts.homeSafety,
          subtitle: texts.homeSafetyNote,
        ),
        const SizedBox(height: 8),
        ActionTile(
          icon: RescueIcons.privacy,
          title: texts.homePrivacy,
          subtitle: texts.homePrivacyNote,
        ),
        const SizedBox(height: 16),
        Text(texts.homeNoReplacement),
      ],
    );
  }
}
