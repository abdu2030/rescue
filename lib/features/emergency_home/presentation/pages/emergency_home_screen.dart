import 'package:flutter/material.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/report_tile.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class EmergencyHomeScreen extends StatelessWidget {
  const EmergencyHomeScreen({super.key, required this.onReport});

  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: Icons.wifi_off_outlined,
          label: 'Offline',
          message: 'Reports will be saved on this phone.',
          tone: RescueTone.warning,
        ),
        Text(
          'RescueMesh controlled exercise',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Prepare and forward emergency information when internet service is unavailable.',
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: RescueColors.critical,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(64),
            ),
            onPressed: onReport,
            icon: const Icon(Icons.emergency_outlined),
            label: const Text('Report an emergency'),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final imageHeight = (constraints.maxWidth * 9 / 16)
                .clamp(160.0, 220.0)
                .toDouble();

            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: double.infinity,
                height: imageHeight,
                child: const Image(
                  image: AssetImage('assets/images/home_rescue_mesh.png'),
                  fit: BoxFit.cover,
                  semanticLabel:
                      'Emergency responders coordinating with offline mesh phones',
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const InfoBand(
          icon: Icons.priority_high_outlined,
          title: 'Public safety alert',
          body:
              'Heavy rain warning for Bole and nearby areas. Avoid low crossings.',
          tone: RescueTone.critical,
        ),
        const SizedBox(height: 16),
        const SectionTitle('Latest report'),
        const ReportTile(
          title: 'Road incident near Meskel Square',
          status: 'Waiting for a delivery route',
          time: 'Saved at 14:18',
          icon: Icons.route_outlined,
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        const ActionTile(
          icon: Icons.map_outlined,
          title: 'Offline map',
          subtitle: 'Addis Ababa package ready',
        ),
        const SizedBox(height: 8),
        const ActionTile(
          icon: Icons.health_and_safety_outlined,
          title: 'Safety instructions',
          subtitle: 'Flood, fire, and medical guidance',
        ),
        const SizedBox(height: 16),
        const Text(
          'RescueMesh does not replace official emergency telephone services. Call local emergency numbers when available.',
        ),
      ],
    );
  }
}
