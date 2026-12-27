import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class EmergencyHomeScreen extends StatelessWidget {
  const EmergencyHomeScreen({
    super.key,
    required this.showsExamples,
    required this.onSos,
    required this.onReport,
    required this.onMyReports,
    required this.onReadiness,
  });

  /// Shows an invented alert, which must never be taken for a real one.
  final bool showsExamples;
  final VoidCallback onSos;
  final VoidCallback onReport;
  final VoidCallback onMyReports;
  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: _content(context)),
        // Always in the same place and within reach of the thumb, however large
        // the text is.
        Container(
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _sosButton(context),
          ),
        ),
      ],
    );
  }

  Widget _sosButton(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: RescueColors.critical,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(76),
      textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w900,
      ),
    ),
    onPressed: onSos,
    icon: const Icon(Icons.sos_outlined, size: 28),
    label: const Text('Save SOS now'),
  );

  Widget _content(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const StatusStrip(
          icon: Icons.phone_android_outlined,
          label: 'Works without internet',
          message: 'An SOS or a report is saved on this phone first.',
          tone: RescueTone.info,
        ),
        Text(
          'Emergency help',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Use SOS when you cannot safely fill in details. Call official emergency numbers when phone service is available.',
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(60),
            ),
            onPressed: onReport,
            icon: const Icon(Icons.edit_note_outlined),
            label: const Text('Report an emergency'),
          ),
        ),
        const SizedBox(height: 12),
        ActionTile(
          icon: Icons.fact_check_outlined,
          title: 'My reports',
          subtitle: 'See what happened to your SOS and reports',
          onTap: onMyReports,
        ),
        const SizedBox(height: 8),
        ActionTile(
          icon: Icons.phonelink_setup_outlined,
          title: 'Is this phone ready?',
          subtitle: 'Check space, battery, internet, and permissions',
          onTap: onReadiness,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final imageHeight = (constraints.maxWidth * 9 / 16)
                .clamp(150.0, 210.0)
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
                      'People using offline mesh phones during an emergency exercise',
                ),
              ),
            );
          },
        ),
        if (showsExamples) ...[
          const SizedBox(height: 16),
          const InfoBand(
            icon: Icons.priority_high_outlined,
            title: 'Public safety alert',
            body:
                'Heavy rain warning for Bole and nearby areas. Avoid low crossings.',
            tone: RescueTone.critical,
          ),
        ],
        const SizedBox(height: 16),
        const ActionTile(
          icon: Icons.health_and_safety_outlined,
          title: 'Safety instructions',
          subtitle: 'Flood, fire, and medical basics available offline',
        ),
        const SizedBox(height: 8),
        const ActionTile(
          icon: Icons.privacy_tip_outlined,
          title: 'Guest privacy',
          subtitle:
              'Only emergency report details are prepared from this screen',
        ),
        const SizedBox(height: 16),
        const Text(
          'RescueMesh does not replace official emergency telephone services. A saved SOS is not an authority acknowledgement.',
        ),
      ],
    );
  }
}
