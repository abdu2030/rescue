import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import 'authentication_shell_screen.dart';

class SecureUnlockScreen extends StatelessWidget {
  const SecureUnlockScreen({super.key, required this.showsExamples});

  final bool showsExamples;

  @override
  Widget build(BuildContext context) {
    return RescueDetailPage(
      title: 'Secure unlock',
      children: [
        const Icon(RescueIcons.lock, size: 56),
        const SizedBox(height: 16),
        const ScreenHeading('Unlock RescueMesh'),
        const SizedBox(height: 8),
        const Text(
          'Use your device screen lock or biometric unlock to reopen protected information.',
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  AuthenticationShellScreen(showsExamples: showsExamples),
            ),
          ),
          icon: const Icon(RescueIcons.unlock),
          label: const Text('Use device unlock'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(RescueIcons.emergency),
          label: const Text('Open guest emergency mode'),
        ),
      ],
    );
  }
}

class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.safety,
          title: 'Controlled exercise guidance',
          body:
              'Move away from immediate danger if you can do so safely. Call official emergency services when available.',
          tone: RescueTone.info,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: RescueIcons.flood,
          title: 'Flood water',
          body:
              'Avoid walking or driving through moving water. Move to higher ground and wait for verified instructions.',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}
