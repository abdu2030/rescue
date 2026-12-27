import 'package:material_ui/material_ui.dart';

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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: tone.color.withAlpha(24),
        border: Border.all(color: tone.color.withAlpha(110)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: tone.color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: tone.color, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
