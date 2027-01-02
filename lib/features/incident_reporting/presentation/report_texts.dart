import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/rescue_icons.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/sos_answer.dart';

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
      WhereYouAre(:final place) => place.words.trim(),
    };
