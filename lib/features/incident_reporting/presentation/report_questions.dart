import 'package:material_ui/material_ui.dart';

import '../../../core/protocol/incident_payload.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../l10n/position_text.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/incident_report_draft.dart';

/// Everything a report can say. Each one has its own page, and only the kind is
/// needed.
enum ReportQuestion {
  kind,
  place,
  urgency,
  people,
  injured,
  danger,
  needs,
  description,
  files,
}

String reportQuestionText(RescueLocalizations texts, ReportQuestion question) =>
    switch (question) {
      ReportQuestion.kind => texts.typeHeading,
      ReportQuestion.place => texts.placeHeading,
      ReportQuestion.urgency => texts.detailsUrgency,
      ReportQuestion.people => texts.questionPeople,
      ReportQuestion.injured => texts.questionInjured,
      ReportQuestion.danger => texts.questionDanger,
      ReportQuestion.needs => texts.questionNeeds,
      ReportQuestion.description => texts.questionSee,
      ReportQuestion.files => texts.questionFiles,
    };

IconData reportQuestionIcon(
  ReportQuestion question,
  IncidentReportDraft draft,
) => switch (question) {
  ReportQuestion.kind => RescueIcons.forIncident(draft.type?.name),
  ReportQuestion.place => RescueIcons.place,
  ReportQuestion.urgency => RescueIcons.urgent,
  ReportQuestion.people => RescueIcons.people,
  ReportQuestion.injured => RescueIcons.injured,
  ReportQuestion.danger => RescueIcons.hazard,
  ReportQuestion.needs => RescueIcons.accessibility,
  ReportQuestion.description => RescueIcons.text,
  ReportQuestion.files => RescueIcons.camera,
};

/// What the report says, as a sentence of its own. Null when the person has not
/// said it.
String? reportAnswerText(
  RescueLocalizations texts,
  ReportQuestion question,
  IncidentReportDraft draft, {
  required int fileCount,
}) => switch (question) {
  ReportQuestion.kind => switch (draft.type) {
    final type? => texts.incidentType(type.name),
    null => null,
  },
  ReportQuestion.place => switch (draft.place) {
    final place when place.hasWords => place.words.trim(),
    ReportedPlace(:final position?) => positionTitle(texts, position),
    ReportedPlace(isWithheld: true) => texts.positionNone,
    _ => null,
  },
  ReportQuestion.urgency => switch (draft.urgency) {
    final urgency? => texts.urgency(urgency.name),
    null => null,
  },
  ReportQuestion.people => switch (draft.peopleAffected) {
    final count? when draft.isPeopleMinimum => texts.peopleNeedHelpOrMore(
      count,
    ),
    final count? => texts.peopleNeedHelp(count),
    null => null,
  },
  ReportQuestion.injured => switch (draft.hasInjuredOrTrapped) {
    true => texts.injuredYes,
    false => texts.injuredNo,
    null => null,
  },
  ReportQuestion.danger => switch (draft.hasImmediateHazard) {
    true => texts.dangerYes,
    false => texts.dangerNo,
    null => null,
  },
  ReportQuestion.needs => switch (draft.hasAccessibilityNeeds) {
    true => texts.needsYes,
    false => texts.needsNo,
    null => null,
  },
  ReportQuestion.description => _words(draft.description),
  ReportQuestion.files => fileCount == 0 ? null : texts.reviewFiles(fileCount),
};

String? _words(String text) => text.trim().isEmpty ? null : text.trim();
