import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: InkWell(
        onTap: onTap,
        borderRadius: RescueCorner.pressable,
        child: Ink(
          padding: const EdgeInsets.all(RescueSpace.m),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: RescueCorner.pressable,
          ),
          child: Row(
            spacing: RescueSpace.m,
            children: [
              Icon(icon, size: 28),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(subtitle),
                  ],
                ),
              ),
              if (onTap != null) const Icon(RescueIcons.next),
            ],
          ),
        ),
      ),
    );
  }
}
