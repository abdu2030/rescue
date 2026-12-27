import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';

class ReportTile extends StatelessWidget {
  const ReportTile({
    super.key,
    required this.title,
    required this.status,
    required this.time,
    this.code,
    required this.icon,
    required this.tone,
    this.onTap,
  });

  final String title;
  final String status;
  final String time;

  /// Stays in one piece, because a code in two parts is easy to misread.
  final String? code;
  final IconData icon;
  final RescueTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tile = Ink(
      padding: const EdgeInsets.symmetric(vertical: RescueSpace.m),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        spacing: RescueSpace.m,
        children: [
          ToneSign(icon: icon, tone: tone),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: RescueSpace.s,
                  children: [
                    for (final text in [title, ?code])
                      Text(text, style: theme.textTheme.titleMedium),
                  ],
                ),
                Text(status),
                Text(time, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (onTap != null) const Icon(RescueIcons.next),
        ],
      ),
    );
    return MergeSemantics(
      child: InkWell(onTap: onTap, child: tile),
    );
  }
}
