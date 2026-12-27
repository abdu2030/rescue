import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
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
        const Icon(Icons.lock_outline, size: 56, color: RescueColors.navy),
        const SizedBox(height: 16),
        Text(
          'Unlock RescueMesh',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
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
          icon: const Icon(Icons.fingerprint_outlined),
          label: const Text('Use device unlock'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.emergency_outlined),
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
          icon: Icons.health_and_safety_outlined,
          title: 'Controlled exercise guidance',
          body:
              'Move away from immediate danger if you can do so safely. Call official emergency services when available.',
          tone: RescueTone.info,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: Icons.water_damage_outlined,
          title: 'Flood water',
          body:
              'Avoid walking or driving through moving water. Move to higher ground and wait for verified instructions.',
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}
