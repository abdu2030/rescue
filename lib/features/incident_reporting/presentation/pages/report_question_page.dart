import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../controllers/evidence_controller.dart';
import '../controllers/incident_report_controller.dart';
import '../report_questions.dart';
import '../widgets/answer_step.dart';
import '../widgets/evidence_step.dart';
import '../widgets/kind_step.dart';
import '../widgets/report_frame.dart';
import '../widgets/text_steps.dart';

/// Asks one question about a report and goes back to it with the answer.
class ReportQuestionPage extends StatelessWidget {
  const ReportQuestionPage({
    super.key,
    required this.question,
    required this.controller,
    required this.evidence,
    required this.position,
    required this.sosKey,
  });

  final ReportQuestion question;
  final IncidentReportController controller;

  /// Null when encrypted storage is unavailable on this phone.
  final EvidenceController? evidence;
  final PositionTools position;
  final Widget sosKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final texts = context.texts;
      return ReportFrame(
        controller: controller,
        sosKey: sosKey,
        body: _body(context),
        bottom: switch (question) {
          ReportQuestion.place ||
          ReportQuestion.description ||
          ReportQuestion.files => SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(texts.reportDone),
            ),
          ),
          ReportQuestion.kind => Text(texts.answerRequired),
          _ => Text(texts.answerOptional),
        },
      );
    },
  );

  Widget _body(BuildContext context) {
    final texts = context.texts;
    final draft = controller.draft;
    return switch (question) {
      ReportQuestion.kind => KindStep(
        type: draft.type,
        onSelected: (type) {
          controller.selectType(type);
          Navigator.pop(context);
        },
      ),
      ReportQuestion.place => PlaceStep(
        controller: controller,
        tools: position,
      ),
      ReportQuestion.urgency => _answers(
        context,
        current: draft.urgency,
        answers: {
          for (final urgency in IncidentUrgency.values)
            urgency: (null, texts.urgency(urgency.name)),
        },
        onAnswer: controller.updateUrgency,
      ),
      ReportQuestion.people => _answers(
        context,
        columns: 3,
        current: draft.peopleAffected,
        answers: {
          for (var count = 1; count < _manyPeople; count++)
            count: (null, '$count'),
          _manyPeople: (null, texts.peopleOrMore(_manyPeople)),
        },
        onAnswer: (count) => controller.updatePeopleAffected(
          count,
          orMore: count == _manyPeople,
        ),
      ),
      ReportQuestion.injured => _yesOrNo(
        context,
        current: draft.hasInjuredOrTrapped,
        onAnswer: controller.updateInjured,
      ),
      ReportQuestion.danger => _yesOrNo(
        context,
        note: texts.hazardExamples,
        current: draft.hasImmediateHazard,
        onAnswer: controller.updateHazard,
      ),
      ReportQuestion.needs => _yesOrNo(
        context,
        note: texts.accessibilityExamples,
        current: draft.hasAccessibilityNeeds,
        onAnswer: controller.updateAccessibilityNeeds,
      ),
      ReportQuestion.description => DescriptionStep(
        description: draft.description,
        onDescription: controller.updateDescription,
      ),
      ReportQuestion.files => EvidenceStep(controller: evidence),
    };
  }

  static const _manyPeople = 6;

  Widget _yesOrNo(
    BuildContext context, {
    String? note,
    required bool? current,
    required ValueChanged<bool?> onAnswer,
  }) => _answers(
    context,
    note: note,
    current: current,
    answers: {
      true: (RescueIcons.confirm, context.texts.yes),
      false: (RescueIcons.close, context.texts.no),
    },
    onAnswer: onAnswer,
  );

  Widget _answers<T extends Object>(
    BuildContext context, {
    String? note,
    int columns = 1,
    required T? current,
    required Map<T, (IconData?, String)> answers,
    required ValueChanged<T?> onAnswer,
  }) {
    VoidCallback choose(T? answer) => () {
      onAnswer(answer);
      Navigator.pop(context);
    };
    return AnswerStep(
      question: reportQuestionText(context.texts, question),
      note: note,
      columns: columns,
      answers: [
        for (final MapEntry(key: answer, value: (icon, label))
            in answers.entries)
          Choice(
            label,
            icon: icon,
            isSelected: answer == current,
            onTap: choose(answer),
          ),
      ],
      unknown: Choice(context.texts.answerUnknown, onTap: choose(null)),
    );
  }
}

/// Asks who may read the report. It always has an answer.
class ReportVisibilityPage extends StatelessWidget {
  const ReportVisibilityPage({
    super.key,
    required this.controller,
    required this.sosKey,
  });

  final IncidentReportController controller;
  final Widget sosKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => ReportFrame(
      controller: controller,
      sosKey: sosKey,
      body: AnswerStep(
        question: context.texts.questionVisibility,
        answers: [
          for (final visibility in IncidentVisibility.values)
            Choice(
              context.texts.visibility(visibility.name),
              isSelected: visibility == controller.draft.visibilityPreference,
              onTap: () {
                controller.updateVisibilityPreference(visibility);
                Navigator.pop(context);
              },
            ),
        ],
      ),
      bottom: Text(context.texts.answerRequired),
    ),
  );
}
