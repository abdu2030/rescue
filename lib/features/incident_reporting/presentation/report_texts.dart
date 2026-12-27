import 'package:material_ui/material_ui.dart';

import '../../../core/protocol/incident_payload.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/sos_answer.dart';

String urgencyText(RescueLocalizations texts, IncidentUrgency urgency) =>
    switch (urgency) {
      IncidentUrgency.lifeThreatening => texts.urgencyLifeThreatening,
      IncidentUrgency.high => texts.urgencyHigh,
      IncidentUrgency.soon => texts.urgencySoon,
      IncidentUrgency.information => texts.urgencyInformation,
    };

/// Short, for the list of choices.
String visibilityChoice(
  RescueLocalizations texts,
  IncidentVisibility visibility,
) => switch (visibility) {
  IncidentVisibility.authorisedResponders => texts.visibilityResponders,
  IncidentVisibility.relayDevices => texts.visibilityRelay,
  IncidentVisibility.publicIfApproved => texts.visibilityPublic,
};

String visibilityText(
  RescueLocalizations texts,
  IncidentVisibility visibility,
) => switch (visibility) {
  IncidentVisibility.authorisedResponders => texts.reviewVisibilityResponders,
  IncidentVisibility.relayDevices => texts.reviewVisibilityRelay,
  IncidentVisibility.publicIfApproved => texts.reviewVisibilityPublic,
};

String questionText(RescueLocalizations texts, SosQuestion question) =>
    switch (question) {
      SosQuestion.whatHappened => texts.questionWhat,
      SosQuestion.canYouMove => texts.questionMove,
      SosQuestion.howManyPeople => texts.questionPeople,
      SosQuestion.isDangerNear => texts.questionDanger,
    };

IconData questionIcon(SosQuestion question) => switch (question) {
  SosQuestion.whatHappened => RescueIcons.emergency,
  SosQuestion.canYouMove => RescueIcons.canMove,
  SosQuestion.howManyPeople => RescueIcons.people,
  SosQuestion.isDangerNear => RescueIcons.hazard,
};

String answerText(RescueLocalizations texts, SosAnswer answer) =>
    switch (answer) {
      WhatHappened(:final type) => texts.incidentType(type.name),
      CanYouMove(:final mobility) => texts.mobility(mobility.name),
      HowManyPeople(orMore: true, :final count) => texts.peopleOrMore(count),
      HowManyPeople(:final count) => '$count',
      IsDangerNear(isNear: true) => texts.yes,
      IsDangerNear() => texts.no,
      WhereYouAre(:final place) => place,
    };
