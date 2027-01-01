import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/public_alert.dart';
import '../widgets/alert_row.dart';

/// The alerts of this phone. One that ended or was replaced never stands between
/// those that are active.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({
    super.key,
    required this.alerts,
    required this.canReceive,
    required this.checkedAt,
    required this.onMap,
    this.clock = DateTime.now,
  });

  final List<PublicAlert> alerts;

  /// False when this version knows no server that it could believe.
  final bool canReceive;

  /// When this phone knew all alerts of the server. Null when it does not.
  final DateTime? checkedAt;

  /// Null when this person has no map.
  final VoidCallback? onMap;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => AgeBuilder(builder: _page);

  Widget _page(BuildContext context) {
    final texts = context.texts;
    final now = clock();
    final active = activeAlerts(alerts, now);
    final past = [
      for (final alert in alerts)
        if (!alert.isActiveAt(now)) alert,
    ];
    final checked = switch (checkedAt) {
      _ when !canReceive => texts.alertsNoneNote,
      null => texts.alertsNotChecked,
      final time => texts.alertsChecked(timeText(context, time, now)),
    };
    return RescuePageScaffold(
      children: [
        if (active.isEmpty)
          SignRow(
            icon: RescueIcons.info,
            title: texts.alertsNone,
            details: [checked],
          )
        else ...[
          SignRows(children: [for (final alert in active) _row(alert)]),
          const SizedBox(height: RescueSpace.s),
          Text(checked),
        ],
        if (canReceive) ...[
          const SizedBox(height: RescueSpace.s),
          Text(texts.alertsOnlyOpen),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: RescueSpace.l),
          SectionTitle(texts.alertsPast),
          SignRows(children: [for (final alert in past) _row(alert)]),
        ],
      ],
    );
  }

  Widget _row(PublicAlert alert) => AlertRow(alert, onMap: onMap, clock: clock);
}
