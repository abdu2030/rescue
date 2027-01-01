import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/alert_band.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/numbered_steps.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/public_alert.dart';
import '../alert_texts.dart';

/// One alert. What to do comes before who says so.
class AlertPage extends StatelessWidget {
  const AlertPage({
    super.key,
    required this.alert,
    required this.onMap,
    this.clock = DateTime.now,
  });

  final PublicAlert alert;

  /// Null when this person has no map.
  final VoidCallback? onMap;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => AgeBuilder(builder: _page);

  Widget _page(BuildContext context) {
    final texts = context.texts;
    final now = clock();
    final isActive = alert.isActiveAt(now);
    return RescueDetailPage(
      title: texts.alertTitle,
      band: AlertBand(
        mark: alertMark(texts, alert),
        title: alert.title,
        note: alertTimeText(context, alert, now),
        tone: alertTone(alert, now),
        hasStripes: isActive && alert.isProvenOfficial && alert.isDangerToLife,
      ),
      children: [
        // Old advice can be wrong by now.
        if (isActive) ...[
          SectionTitle(texts.alertDoNow),
          NumberedSteps(alert.steps),
          const SizedBox(height: RescueSpace.l),
        ],
        ReviewRow(texts.alertFrom, alert.sender, RescueIcons.identity),
        ReviewRow(
          texts.alertHappening,
          texts.alertUrgency(alert.urgency.name),
          RescueIcons.seen,
        ),
        ReviewRow(
          texts.alertSure,
          texts.alertCertainty(alert.certainty.name),
          RescueIcons.info,
        ),
        ReviewRow(
          texts.alertIssued,
          timeText(context, alert.issuedAt, now),
          RescueIcons.time,
        ),
        const SizedBox(height: RescueSpace.l),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(texts.alertRead),
          ),
        ),
        if (isActive && onMap != null) ...[
          const SizedBox(height: RescueSpace.s),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onMap,
              child: Text(texts.alertMap),
            ),
          ),
        ],
      ],
    );
  }
}
