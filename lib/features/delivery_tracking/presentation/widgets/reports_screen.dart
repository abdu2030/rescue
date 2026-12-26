import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/report_tile.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import 'delivery_status_timeline.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        StatusStrip(
          icon: Icons.sync_outlined,
          label: '2 reports waiting',
          message: 'Critical information will be forwarded before media.',
          tone: RescueTone.info,
        ),
        SectionTitle('My reports'),
        ReportTile(
          title: 'Road incident near Meskel Square',
          status: 'Shared with 2 nearby devices',
          time: 'Updated at 14:24',
          icon: Icons.car_crash_outlined,
          tone: RescueTone.info,
        ),
        ReportTile(
          title: 'Flood water near Bole bridge',
          status: 'Received by the coordination centre',
          time: 'Acknowledged at 12:08',
          icon: Icons.water_damage_outlined,
          tone: RescueTone.safe,
        ),
        SizedBox(height: 16),
        SectionTitle('Incident timeline'),
        DeliveryStatusTimeline(),
      ],
    );
  }
}
