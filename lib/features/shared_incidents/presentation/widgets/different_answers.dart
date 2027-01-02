import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/side_by_side.dart';
import '../../../../design_system/components/tone_sign.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../incident_texts.dart';

/// A question to which members gave different answers. All of them stand next to
/// each other, and none looks better than the others.
class DifferentAnswers extends StatelessWidget {
  const DifferentAnswers({
    super.key,
    required this.controller,
    required this.incident,
    required this.question,
    required this.onAnswer,
  });

  final IncidentsController controller;
  final SharedIncident incident;
  final IncidentQuestion question;
  final VoidCallback onAnswer;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final answers = incident.picture.answersTo(question);
    final cards = [
      for (final answer in answers)
        _Card(
          value: answerText(context, question, answer.value, controller.now),
          writers: writersText(
            context,
            answer,
            me: controller.accountId,
            now: controller.now,
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(questionText(texts, question)),
        Row(
          spacing: RescueSpace.s,
          children: [
            const ToneSign.mark(
              icon: RescueIcons.merge,
              tone: RescueTone.warning,
            ),
            Expanded(child: Text(texts.incidentDiffer)),
          ],
        ),
        const SizedBox(height: RescueSpace.s),
        // Three would be too narrow to read on a small phone.
        if (cards.length > 2)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RescueSpace.s,
            children: cards,
          )
        else
          SideBySide(
            words: [for (final card in cards) card.value],
            children: cards,
          ),
        const SizedBox(height: RescueSpace.s),
        if (incident.mayDecide)
          FilledButton(onPressed: onAnswer, child: Text(texts.incidentDecide))
        else ...[
          Text(texts.incidentDifferNote),
          const SizedBox(height: RescueSpace.s),
          OutlinedButton(
            onPressed: onAnswer,
            child: Text(texts.incidentAnswerToo),
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.value, required this.writers});

  final String value;
  final String writers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(RescueSpace.m),
        decoration: BoxDecoration(
          border: Border.all(
            color: theme.colorScheme.outline,
            width: RescueRule.frame,
          ),
          borderRadius: RescueCorner.pressable,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: RescueSpace.xs,
          children: [
            Text(value, style: theme.textTheme.titleLarge),
            Text(writers, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
