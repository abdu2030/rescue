import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/position_text.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/entities/evidence_attachment.dart';
import '../../domain/entities/incident_report_draft.dart';
import '../evidence_text.dart';
import '../report_questions.dart';

/// What the report says, and what it does not say yet. Nothing here stops the
/// person from saving it.
class ReviewStep extends StatelessWidget {
  const ReviewStep({
    super.key,
    required this.draft,
    required this.attachments,
    required this.isUnfinished,
    required this.isFindingPosition,
    required this.now,
    required this.onQuestion,
    required this.onVisibility,
    required this.onTimeNow,
  });

  /// After this time, the person may mean another moment than now.
  static const _recent = Duration(minutes: 5);

  final IncidentReportDraft draft;
  final List<EvidenceAttachment> attachments;

  /// The person began this report earlier.
  final bool isUnfinished;
  final bool isFindingPosition;
  final DateTime now;
  final ValueChanged<ReportQuestion> onQuestion;
  final VoidCallback onVisibility;
  final VoidCallback onTimeNow;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final said = <Widget>[];
    final open = <Widget>[];
    for (final question in ReportQuestion.values) {
      final answer = reportAnswerText(
        texts,
        question,
        draft,
        fileCount: attachments.length,
      );
      (answer == null ? open : said).add(
        SignRow(
          icon: reportQuestionIcon(question, draft),
          tone: question == ReportQuestion.kind
              ? RescueTone.forIncident(draft.type?.name)
              : RescueTone.info,
          title: answer ?? reportQuestionText(texts, question),
          details: switch (question) {
            ReportQuestion.place => [
              ...placeLines(context, draft.place, now).skip(1),
              if (isFindingPosition) texts.positionSearching,
            ],
            ReportQuestion.files => [
              for (final attachment in attachments)
                evidenceSummary(texts, attachment),
            ],
            _ => const [],
          },
          onTap: () => onQuestion(question),
        ),
      );
    }
    return RescuePageScaffold(
      children: [
        ScreenHeading(texts.reviewHeading),
        const SizedBox(height: RescueSpace.xs),
        Text(isUnfinished ? texts.reviewUnfinished : texts.reviewIntro),
        const SizedBox(height: RescueSpace.edge),
        SectionTitle(texts.reviewSaid),
        SignRows(children: said),
        const SizedBox(height: RescueSpace.l),
        if (open.isNotEmpty) ...[
          SectionTitle(texts.reviewOpen),
          SignRows(children: open),
          const SizedBox(height: RescueSpace.l),
        ],
        SectionTitle(texts.reviewAlso),
        SignRows(
          children: [
            SignRow(
              icon: RescueIcons.time,
              title: timeText(context, draft.reportedAt, now),
              note: texts.reviewTime,
              action: now.difference(draft.reportedAt) < _recent
                  ? null
                  : OutlinedButton(
                      onPressed: onTimeNow,
                      child: Text(texts.detailsNow),
                    ),
            ),
            SignRow(
              icon: RescueIcons.seen,
              title: texts.visibility(draft.visibilityPreference.name),
              note: texts.questionVisibility,
              onTap: onVisibility,
            ),
            SignRow(
              icon: RescueIcons.identity,
              title: texts.reviewIdentity,
              details: [texts.reviewIdentityNote],
            ),
          ],
        ),
      ],
    );
  }
}
