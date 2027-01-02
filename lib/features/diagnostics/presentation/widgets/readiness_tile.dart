import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/sign_row.dart';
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

  /// Null when nothing can change it.
  final String? fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final (answer, icon, tone) = switch (isReady) {
      true => (texts.yes, RescueIcons.done, RescueTone.safe),
      false => (texts.no, RescueIcons.problem, RescueTone.warning),
      null => (texts.readinessUnknown, RescueIcons.unknown, RescueTone.info),
    };
    return SignRow(
      icon: icon,
      tone: tone,
      title: question,
      details: [answer, explanation],
      action: switch (fixLabel) {
        final label? when isReady == false => OutlinedButton(
          onPressed: onFix,
          child: Text(label),
        ),
        _ => null,
      },
    );
  }
}
