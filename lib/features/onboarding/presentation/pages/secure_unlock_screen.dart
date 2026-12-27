import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import 'authentication_shell_screen.dart';

class SecureUnlockScreen extends StatelessWidget {
  const SecureUnlockScreen({super.key, required this.showsExamples});

  final bool showsExamples;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.unlockTitle,
      children: [
        const Icon(RescueIcons.lock, size: 56),
        const SizedBox(height: 16),
        ScreenHeading(texts.unlockHeading),
        const SizedBox(height: 8),
        Text(texts.unlockIntro),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  AuthenticationShellScreen(showsExamples: showsExamples),
            ),
          ),
          icon: const Icon(RescueIcons.unlock),
          label: Text(texts.unlockUse),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(RescueIcons.emergency),
          label: Text(texts.unlockGuest),
        ),
      ],
    );
  }
}

class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        InfoBand(
          icon: RescueIcons.safety,
          title: texts.safetyExercise,
          body: texts.safetyExerciseNote,
          tone: RescueTone.info,
        ),
        const SizedBox(height: 12),
        InfoBand(
          icon: RescueIcons.flood,
          title: texts.safetyFlood,
          body: texts.safetyFloodNote,
          tone: RescueTone.warning,
        ),
      ],
    );
  }
}
