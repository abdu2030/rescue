import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';

class StatusStrip extends StatelessWidget {
  const StatusStrip({
    super.key,
    required this.icon,
    required this.label,
    required this.message,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final String message;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: RescueSpace.edge),
      padding: const EdgeInsets.all(RescueSpace.m),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          ToneSign(icon: icon, tone: tone),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: RescueSpace.xs,
              children: [
                Text(label, style: theme.textTheme.titleMedium),
                Text(message),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
