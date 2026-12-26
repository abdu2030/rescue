import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/metric_grid.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class MeshScreen extends StatelessWidget {
  const MeshScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        StatusStrip(
          icon: Icons.hub_outlined,
          label: 'Mesh active',
          message: 'Connected to 2 trusted nearby devices.',
          tone: RescueTone.safe,
        ),
        MetricGrid(
          items: [
            StatusMetric(
              Icons.wifi_off_outlined,
              'Internet',
              'Offline',
              RescueTone.warning,
            ),
            StatusMetric(
              Icons.devices_other_outlined,
              'Nearby devices',
              '2 trusted',
              RescueTone.safe,
            ),
            StatusMetric(
              Icons.priority_high_outlined,
              'Critical messages',
              '3 waiting',
              RescueTone.info,
            ),
            StatusMetric(
              Icons.battery_saver_outlined,
              'Battery mode',
              'Media paused',
              RescueTone.warning,
            ),
          ],
        ),
        SizedBox(height: 16),
        SectionTitle('Plain-language status'),
        InfoBand(
          icon: Icons.sync_alt_outlined,
          title: 'Last successful transfer',
          body:
              'A compact emergency report was shared with a nearby RescueMesh device at 14:24.',
          tone: RescueTone.info,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: Icons.storage_outlined,
          title: 'Storage condition',
          body:
              'Enough space for emergency reports. Large videos may be paused if storage becomes low.',
          tone: RescueTone.safe,
        ),
      ],
    );
  }
}
