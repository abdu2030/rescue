import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/tag.dart';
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
        AlertTile(
          severity: 'Critical',
          title: 'Flood warning',
          source: 'Official - Addis Ababa emergency coordination',
          area: 'Bole, Kazanchis, nearby low crossings',
          expires: 'Expires at 18:00',
          tone: RescueTone.critical,
          actionRequired: true,
        ),
        AlertTile(
          severity: 'Warning',
          title: 'Road closure',
          source: 'Organisation-issued',
          area: 'Meskel Square westbound',
          expires: 'Superseded by update at 13:55',
          tone: RescueTone.warning,
          actionRequired: false,
        ),
      ],
    );
  }
}

class AlertTile extends StatelessWidget {
  const AlertTile({
    super.key,
    required this.severity,
    required this.title,
    required this.source,
    required this.area,
    required this.expires,
    required this.tone,
    required this.actionRequired,
  });

  final String severity;
  final String title;
  final String source;
  final String area;
  final String expires;
  final RescueTone tone;
  final bool actionRequired;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StateTag(icon: RescueIcons.warning, label: severity, tone: tone),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(source),
          Text('Area: $area'),
          Text(expires),
          if (actionRequired) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: null,
              icon: const Icon(RescueIcons.done),
              label: const Text('Acknowledge alert'),
            ),
          ],
        ],
      ),
    );
  }
}
