import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../../domain/public_alert.dart';
import '../alert_texts.dart';
import '../pages/alert_page.dart';

/// One alert of many. It opens its page.
class AlertRow extends StatelessWidget {
  const AlertRow(
    this.alert, {
    super.key,
    required this.onMap,
    required this.clock,
  });

  final PublicAlert alert;

  /// Null when this person has no map.
  final VoidCallback? onMap;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final now = clock();
    return SignRow(
      icon: RescueIcons.forIncident(alert.kind.name),
      tone: alertSignTone(alert, now),
      title: alert.title,
      details: [alertTimeText(context, alert, now)],
      state: alertState(context.texts, alert),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => AlertPage(
            alert: alert,
            clock: clock,
            onMap: switch (onMap) {
              null => null,
              final onMap => () {
                Navigator.pop(context);
                onMap();
              },
            },
          ),
        ),
      ),
    );
  }
}
