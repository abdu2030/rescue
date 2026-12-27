import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/public_alert.dart';
import '../alert_texts.dart';
import 'alert_page.dart';

/// The alerts of this phone. One that ended or was replaced never stands between
/// those that are active.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({
    super.key,
    required this.alerts,
    required this.onMap,
    this.clock = DateTime.now,
  });

  final List<PublicAlert> alerts;
  final VoidCallback onMap;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => AgeBuilder(builder: _page);

  Widget _page(BuildContext context) {
    final texts = context.texts;
    final now = clock();
    final active = [
      for (final alert in alerts)
        if (alert.isActiveAt(now)) alert,
    ];
    final past = [
      for (final alert in alerts)
        if (!alert.isActiveAt(now)) alert,
    ];
    return RescuePageScaffold(
      children: [
        if (active.isEmpty)
          SignRow(
            icon: RescueIcons.info,
            title: texts.alertsNone,
            details: [texts.alertsNoneNote],
          )
        else
          SignRows(
            children: [for (final alert in active) _row(context, alert, now)],
          ),
        if (past.isNotEmpty) ...[
          const SizedBox(height: RescueSpace.l),
          SectionTitle(texts.alertsPast),
          SignRows(
            children: [for (final alert in past) _row(context, alert, now)],
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, PublicAlert alert, DateTime now) => SignRow(
    icon: RescueIcons.forIncident(alert.kind.name),
    tone: alertTone(alert, now),
    title: alert.title,
    details: [
      alertTimeText(context, alert, now),
      alertMark(context.texts, alert),
    ],
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AlertPage(
          alert: alert,
          clock: clock,
          onMap: () {
            Navigator.pop(context);
            onMap();
          },
        ),
      ),
    ),
  );
}
