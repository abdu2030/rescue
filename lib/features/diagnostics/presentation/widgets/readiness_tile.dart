import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

/// One question with yes or no, and a button when the answer is no.
class ReadinessTile extends StatelessWidget {
  const ReadinessTile({
    super.key,
    required this.question,
    required this.explanation,
    required this.isReady,
    required this.fixLabel,
    required this.onFix,
  });

  final String question;
  final String explanation;

  /// Null when the answer is not known.
  final bool? isReady;
  final String fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final (answer, icon, tone) = switch (isReady) {
      true => (texts.yes, RescueIcons.done, RescueTone.safe),
      false => (texts.no, RescueIcons.problem, RescueTone.warning),
      null => (texts.readinessUnknown, RescueIcons.unknown, RescueTone.info),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(question, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                StateTag(icon: icon, label: answer, tone: tone),
                const SizedBox(height: 8),
                Text(explanation),
              ],
            ),
          ),
          if (isReady == false) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onFix, child: Text(fixLabel)),
          ],
        ],
      ),
    );
  }
}
