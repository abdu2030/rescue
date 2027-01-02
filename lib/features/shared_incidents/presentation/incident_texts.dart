import 'package:material_ui/material_ui.dart';

import '../../../core/identifiers/short_code.dart';
import '../../../core/position/position.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/position_text.dart';
import '../../../l10n/texts.dart';
import '../../../l10n/time_text.dart';
import '../../offline_maps/domain/point_text.dart';
import '../domain/incident_change.dart';
import '../domain/incident_picture.dart';

String questionText(RescueLocalizations texts, IncidentQuestion question) =>
    switch (question) {
      IncidentQuestion.incidentType => texts.reportKind,
      IncidentQuestion.urgency => texts.detailsUrgency,
      IncidentQuestion.peopleAffected => texts.questionPeople,
      IncidentQuestion.hasInjuredOrTrapped => texts.questionInjured,
      IncidentQuestion.hasAccessibilityNeeds => texts.questionNeeds,
      IncidentQuestion.hasImmediateHazard => texts.questionDanger,
      IncidentQuestion.place => texts.placeLabel,
      IncidentQuestion.position => texts.questionPosition,
    };

String answerText(
  BuildContext context,
  IncidentQuestion question,
  Object value,
  DateTime now,
) {
  final texts = context.texts;
  return switch ((question, value)) {
    (IncidentQuestion.incidentType, final String type) => texts.incidentType(
      type,
    ),
    (IncidentQuestion.urgency, final String urgency) => texts.urgency(urgency),
    (IncidentQuestion.position, _) => switch (Position.read(value)!) {
      final it => [
        numbersOf(it.point),
        positionText(context, it, now),
        positionSource(texts, it.source),
      ].join('. '),
    },
    (_, true) => texts.yes,
    (_, false) => texts.no,
    _ => '$value',
  };
}

IconData questionIcon(IncidentQuestion question, [Object? value]) =>
    switch (question) {
      IncidentQuestion.incidentType => RescueIcons.forIncident(
        value as String?,
      ),
      IncidentQuestion.urgency => RescueIcons.urgent,
      IncidentQuestion.peopleAffected => RescueIcons.people,
      IncidentQuestion.hasInjuredOrTrapped => RescueIcons.injured,
      IncidentQuestion.hasAccessibilityNeeds => RescueIcons.accessibility,
      IncidentQuestion.hasImmediateHazard => RescueIcons.hazard,
      IncidentQuestion.place => RescueIcons.place,
      IncidentQuestion.position => RescueIcons.pin,
    };

RescueTone questionTone(IncidentQuestion question, [Object? value]) =>
    question == IncidentQuestion.incidentType
    ? RescueTone.forIncident(value as String?)
    : RescueTone.info;

/// Accounts have no names. The code is the same on every phone.
String memberText(
  RescueLocalizations texts,
  String accountId, {
  required String? me,
}) => accountId == me
    ? texts.memberYou
    : texts.memberOther(shortCodeFor(accountId).substring(0, 3));

/// Who said it and when, for example "Member K7M, 5 min ago (14:12)".
String writerText(
  BuildContext context,
  SaidChange said, {
  required String? me,
  required DateTime now,
}) => context.texts.incidentBy(
  memberText(context.texts, said.content.accountId, me: me),
  timeText(context, said.writtenAt, now),
);

/// Everybody who gives this answer, each on an own line.
String writersText(
  BuildContext context,
  CountingAnswer answer, {
  required String? me,
  required DateTime now,
}) => [
  for (final said in answer.by) writerText(context, said, me: me, now: now),
].join('\n');

/// What [change] says, each answer and the note on an own line.
List<String> changeLines(
  BuildContext context,
  IncidentChange change,
  DateTime now,
) => [
  for (final question in IncidentQuestion.values)
    if (change.answers[question] case final answer?)
      _line(
        context.texts,
        question,
        answerText(context, question, answer.value, now),
      ),
  ?change.note,
];

String _line(
  RescueLocalizations texts,
  IncidentQuestion question,
  String answer,
) {
  final words = questionText(texts, question);
  return switch (question) {
    // These are labels and no questions.
    IncidentQuestion.incidentType ||
    IncidentQuestion.place ||
    IncidentQuestion.position => texts.incidentSaidAbout(words, answer),
    _ => texts.incidentSaid(words, answer),
  };
}
