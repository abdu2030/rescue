import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_space.dart';
import 'status_line.dart';

/// A dark line from edge to edge with one switch.
class SwitchBand extends StatelessWidget {
  const SwitchBand({
    super.key,
    required this.icon,
    required this.title,
    required this.note,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: StatusLine.groundOf(context),
    child: SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: const EdgeInsets.symmetric(horizontal: RescueSpace.edge),
      visualDensity: VisualDensity.compact,
      activeThumbColor: RescueColors.deep,
      activeTrackColor: RescueColors.paper,
      inactiveThumbColor: RescueColors.paper,
      inactiveTrackColor: StatusLine.groundOf(context),
      trackOutlineColor: const WidgetStatePropertyAll(RescueColors.paper),
      secondary: Icon(icon, color: RescueColors.paper),
      title: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: RescueColors.paper),
      ),
      subtitle: Text(note, style: const TextStyle(color: RescueColors.paper)),
    ),
  );
}
