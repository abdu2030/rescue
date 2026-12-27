import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/sos_answer.dart';
import '../report_texts.dart';

/// One question. One tap answers it.
class SosQuestionView extends StatefulWidget {
  const SosQuestionView({
    super.key,
    required this.question,
    required this.isFirst,
    required this.onAnswer,
  });

  final SosQuestion question;
  final bool isFirst;
  final ValueChanged<SosAnswer> onAnswer;

  @override
  State<SosQuestionView> createState() => _SosQuestionViewState();
}

class _SosQuestionViewState extends State<SosQuestionView> {
  @override
  void initState() {
    super.initState();
    // The question before may have ended further down.
    if (widget.isFirst) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final (columns, answers) = _answers();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RescueSpace.m,
      children: [
        Semantics(
          liveRegion: true,
          child: ScreenHeading(questionText(context.texts, widget.question)),
        ),
        Choices(columns: columns, [
          for (final (icon, answer) in answers)
            Choice(
              answerText(context.texts, answer),
              icon: icon,
              tone: switch (answer) {
                WhatHappened(:final type) => RescueTone.forIncident(type.name),
                _ => RescueTone.info,
              },
              onTap: () => widget.onAnswer(answer),
            ),
        ]),
      ],
    );
  }

  (int, List<(IconData?, SosAnswer)>) _answers() => switch (widget.question) {
    SosQuestion.whatHappened => (
      2,
      [
        for (final type in IncidentType.values)
          (RescueIcons.forIncident(type.name), WhatHappened(type)),
      ],
    ),
    SosQuestion.canYouMove => (
      1,
      [
        for (final mobility in PersonMobility.values)
          (_mobilityIcon(mobility), CanYouMove(mobility)),
      ],
    ),
    SosQuestion.howManyPeople => (
      3,
      [
        for (var count = 1; count < 6; count++) (null, HowManyPeople(count)),
        (null, const HowManyPeople(6, orMore: true)),
      ],
    ),
    SosQuestion.isDangerNear => (
      1,
      const [
        (RescueIcons.hazard, IsDangerNear(isNear: true)),
        (RescueIcons.confirm, IsDangerNear(isNear: false)),
      ],
    ),
  };

  IconData _mobilityIcon(PersonMobility mobility) => switch (mobility) {
    PersonMobility.canMove => RescueIcons.canMove,
    PersonMobility.canMoveHurt => RescueIcons.injured,
    PersonMobility.cannotMoveHurt => RescueIcons.cannotMove,
    PersonMobility.trapped => RescueIcons.collapse,
  };
}

/// Says how many questions there are, and lets the person skip this one.
class SosQuestionFooter extends StatelessWidget {
  const SosQuestionFooter({
    super.key,
    required this.question,
    required this.onSkip,
  });

  final SosQuestion question;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final note = Text(
      texts.questionNumber(question.index + 1, SosQuestion.values.length),
    );
    final skip = OutlinedButton(
      onPressed: onSkip,
      child: Text(texts.questionSkip),
    );
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.s,
        children: [note, skip],
      );
    }
    return Row(
      spacing: RescueSpace.m,
      children: [
        Expanded(child: note),
        skip,
      ],
    );
  }
}
