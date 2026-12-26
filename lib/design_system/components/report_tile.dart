import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_tone.dart';

class ReportTile extends StatelessWidget {
  const ReportTile({
    super.key,
    required this.title,
    required this.status,
    required this.time,
    required this.icon,
    required this.tone,
    this.onTap,
  });

  final String title;
  final String status;
  final String time;
  final IconData icon;
  final RescueTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tile = Ink(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: tone.color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  status,
                  style: TextStyle(
                    color: tone.color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(time),
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right_outlined),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MergeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: tile,
        ),
      ),
    );
  }
}
