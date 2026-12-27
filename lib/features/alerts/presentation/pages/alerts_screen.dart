import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.urgent,
          title: 'Critical alert',
          body:
              'Flash flooding reported near low crossings in Bole. Move to higher ground if safe.',
          tone: RescueTone.critical,
        ),
        SizedBox(height: 16),
        SignRow(
          icon: RescueIcons.flood,
          title: 'Flood warning',
          details: [
            'Critical. Bole, Kazanchis, nearby low crossings',
            'Official - Addis Ababa emergency coordination',
          ],
          note: 'Expires at 18:00',
          tone: RescueTone.critical,
        ),
        SignRow(
          icon: RescueIcons.refused,
          title: 'Road closure',
          details: ['Warning. Meskel Square westbound', 'From an organisation'],
          note: 'Superseded by update at 13:55',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}
