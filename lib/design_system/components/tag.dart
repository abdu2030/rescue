import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';

class StateTag extends StatelessWidget {
  const StateTag({
    super.key,
    required this.icon,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = tone.onGround(theme.colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RescueSpace.s,
        vertical: RescueSpace.xs,
      ),
      color: tone.ground(theme.colorScheme),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: RescueSpace.xs,
        children: [
          Icon(icon, size: 18, color: color),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
