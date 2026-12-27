import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';

class InfoBand extends StatelessWidget {
  const InfoBand({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.tone,
  });

  final IconData icon;
  final String title;
  final String body;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: RescueSpace.m),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(
            color: theme.colorScheme.outline,
            width: RescueRule.part,
          ),
        ),
      ),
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
                Text(title, style: theme.textTheme.titleMedium),
                Text(body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
