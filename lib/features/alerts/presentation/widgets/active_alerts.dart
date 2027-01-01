import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/public_alert.dart';
import 'alert_row.dart';

/// The most important alerts for the first page. Nothing while there is none, so
/// that the signs for a report stay within reach.
class ActiveAlerts extends StatelessWidget {
  const ActiveAlerts({
    super.key,
    required this.alerts,
    required this.onAll,
    required this.onMap,
    this.clock = DateTime.now,
  });

  static const _mostShown = 2;

  final List<PublicAlert> alerts;
  final VoidCallback onAll;

  /// Null when this person has no map.
  final VoidCallback? onMap;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => AgeBuilder(builder: _rows);

  Widget _rows(BuildContext context) {
    final texts = context.texts;
    final active = activeAlerts(alerts, clock());
    if (active.isEmpty) return const SizedBox.shrink();
    final more = active.length - _mostShown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(texts.alertsActive),
        SignRows(
          children: [
            for (final alert in active.take(_mostShown))
              AlertRow(alert, onMap: onMap, clock: clock),
            if (more > 0)
              SignRow(
                icon: RescueIcons.more,
                title: texts.alertsMore(more),
                onTap: onAll,
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.edge),
      ],
    );
  }
}
