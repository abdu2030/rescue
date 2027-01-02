import 'package:material_ui/material_ui.dart';

import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../design_system/components/sign_row.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/position_text.dart';
import '../../../l10n/report_travel.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/tracked_incident.dart';
import '../domain/report_path.dart';

/// The one text for each state. No screen may word a state in its own way.
String stateText(
  RescueLocalizations texts,
  ReceiptState state, {
  int phoneCount = 0,
}) => switch (state) {
  ReceiptState.draft => texts.stateDraft,
  ReceiptState.queued => texts.stateQueued,
  ReceiptState.relayed => texts.stateRelayed(phoneCount),
  ReceiptState.uploaded => texts.stateUploaded,
  ReceiptState.received => texts.stateReceived,
  ReceiptState.acknowledged => texts.stateAcknowledged,
  ReceiptState.verified => texts.stateVerified,
  ReceiptState.failed => texts.stateFailed,
  ReceiptState.expired => texts.stateExpired,
  ReceiptState.cancelled => texts.stateCancelled,
  ReceiptState.rejected => texts.stateRejected,
};

/// What the state does and does not mean for the person.
String stateNote(
  RescueLocalizations texts,
  ReceiptState state,
  ReportTravel travel,
) => switch (state) {
  ReceiptState.draft => texts.stateDraftNote,
  ReceiptState.queued => travel.queuedNote(texts),
  ReceiptState.relayed => texts.stateRelayedNote,
  ReceiptState.uploaded => texts.stateUploadedNote,
  ReceiptState.received => texts.stateReceivedNote,
  ReceiptState.acknowledged || ReceiptState.verified => texts.stateNoPromise,
  ReceiptState.failed => texts.stateFailedNote,
  ReceiptState.expired => texts.stateExpiredNote,
  ReceiptState.cancelled => texts.stateCancelledNote,
  ReceiptState.rejected => texts.stateRejectedNote,
};

/// Who has the report at this stop.
String stopText(RescueLocalizations texts, ReportStep step) =>
    switch (step.stop) {
      ReportStop.thisPhone => texts.relayPhone,
      ReportStop.phonesNearby => texts.relayPhones(step.phoneCount),
      ReportStop.phoneWithInternet => texts.relayInternet,
      ReportStop.coordinationCentre => texts.relayCentre,
      ReportStop.coordinator => texts.relayCoordinator,
    };

/// What is proven at this stop, in as few words as possible.
String stepText(RescueLocalizations texts, ReportStep step) =>
    switch (step.proof) {
      null when step.failure != null => texts.stateFailed,
      ReceiptState.queued => texts.relaySaved,
      ReceiptState.relayed => texts.relayCarrying,
      ReceiptState.uploaded => texts.relayUploaded,
      ReceiptState.received => texts.relayReceived,
      ReceiptState.acknowledged => texts.relaySeen,
      ReceiptState.verified => texts.relayVerified,
      ReceiptState.rejected => texts.relayRefused,
      _ => texts.relayNotYet,
    };

RescueTone stateTone(ReceiptState state) => switch (state) {
  ReceiptState.received ||
  ReceiptState.acknowledged ||
  ReceiptState.verified => RescueTone.safe,
  ReceiptState.queued ||
  ReceiptState.failed ||
  ReceiptState.expired ||
  ReceiptState.rejected => RescueTone.warning,
  ReceiptState.draft ||
  ReceiptState.relayed ||
  ReceiptState.uploaded ||
  ReceiptState.cancelled => RescueTone.info,
};

IconData stateIcon(ReceiptState state) => switch (state) {
  ReceiptState.draft => RescueIcons.write,
  ReceiptState.queued => RescueIcons.savedHere,
  ReceiptState.relayed => RescueIcons.otherPhones,
  ReceiptState.uploaded => RescueIcons.uploaded,
  ReceiptState.received => RescueIcons.coordinationCentre,
  ReceiptState.acknowledged => RescueIcons.seen,
  ReceiptState.verified => RescueIcons.verified,
  ReceiptState.failed => RescueIcons.syncProblem,
  ReceiptState.expired => RescueIcons.expired,
  ReceiptState.cancelled => RescueIcons.close,
  ReceiptState.rejected => RescueIcons.refused,
};

String refusalText(RescueLocalizations texts, RefusalReason reason) =>
    switch (reason) {
      RefusalReason.duplicate => texts.refusalDuplicate,
      RefusalReason.notEnoughInformation => texts.refusalInformation,
      RefusalReason.outsideArea => texts.refusalArea,
      RefusalReason.other => texts.refusalOther,
    };

String failureText(RescueLocalizations texts, PassOnFailure failure) =>
    switch (failure) {
      PassOnFailure.connectionLost => texts.failureConnection,
      PassOnFailure.refusedByPhone => texts.failureRefused,
      PassOnFailure.noAnswerOfServer => texts.failureServerSilent,
      PassOnFailure.refusedByServer => texts.failureServerRefused,
    };

String cancellationText(
  RescueLocalizations texts,
  CancellationReason reason, {
  required bool isSos,
}) => switch (reason) {
  CancellationReason.mistake => texts.cancelMistake,
  CancellationReason.noLongerNeeded =>
    isSos ? texts.cancelSafe : texts.cancelNotNeeded,
  CancellationReason.duplicate => texts.cancelDuplicate,
};

String fieldText(RescueLocalizations texts, IncidentField field) =>
    switch (field) {
      IncidentField.type => texts.fieldType,
      IncidentField.urgency => texts.fieldUrgency,
      IncidentField.mobility => texts.fieldMobility,
      IncidentField.place => texts.fieldPlace,
      IncidentField.description => texts.fieldDescription,
      IncidentField.peopleAffected => texts.fieldPeople,
      IncidentField.injuredOrTrapped => texts.fieldInjured,
      IncidentField.accessibilityNeeds => texts.fieldAccessibility,
      IncidentField.immediateHazard => texts.fieldHazard,
    };

String incidentTitle(RescueLocalizations texts, TrackedIncident incident) =>
    incident.isSos
    ? texts.sosTitle
    : texts.incidentType(incident.typeCode ?? 'other');

IconData incidentIcon(TrackedIncident incident) => incident.isSos
    ? RescueIcons.sos
    : RescueIcons.forIncident(incident.typeCode);

/// The state in the words of the list and the report page.
String currentStateText(
  RescueLocalizations texts,
  TrackedIncident incident,
  DateTime now,
) => stateText(
  texts,
  incident.stateAt(now),
  phoneCount: incident.updates.first.carrierCount,
);

/// The question that a field of a report answers.
String fieldQuestion(RescueLocalizations texts, IncidentField field) =>
    switch (field) {
      IncidentField.type => texts.reportKind,
      IncidentField.urgency => texts.detailsUrgency,
      IncidentField.mobility => texts.questionMove,
      IncidentField.place => texts.placeLabel,
      IncidentField.description => texts.questionSee,
      IncidentField.peopleAffected => texts.questionPeople,
      IncidentField.injuredOrTrapped => texts.questionInjured,
      IncidentField.accessibilityNeeds => texts.questionNeeds,
      IncidentField.immediateHazard => texts.questionDanger,
    };

/// What the person said. Only for a field that is not unsaid.
String fieldAnswer(
  BuildContext context,
  IncidentDetails details,
  IncidentField field,
  DateTime now,
) {
  final texts = context.texts;
  String yesOrNo(bool value) => value ? texts.yes : texts.no;
  return switch (field) {
    IncidentField.type => texts.incidentType(details.typeCode!),
    IncidentField.urgency => texts.urgency(details.urgency!.name),
    IncidentField.mobility => texts.mobility(details.mobility!.name),
    IncidentField.place => placeLines(context, details.place, now).join('\n'),
    IncidentField.description => details.description,
    IncidentField.peopleAffected =>
      details.isPeopleMinimum
          ? texts.peopleOrMore(details.peopleAffected!)
          : '${details.peopleAffected}',
    IncidentField.injuredOrTrapped => yesOrNo(details.hasInjuredOrTrapped!),
    IncidentField.accessibilityNeeds => yesOrNo(details.hasAccessibilityNeeds!),
    IncidentField.immediateHazard => yesOrNo(details.hasImmediateHazard!),
  };
}

/// A sign with the colour of what happened. Red is only for an SOS that is
/// active.
RescueTone incidentTone(TrackedIncident incident, DateTime now) =>
    incident.isActiveSos(now)
    ? RescueTone.critical
    : RescueTone.forIncident(incident.isSos ? null : incident.typeCode);

/// How far it came, as a round mark with its words.
SignState signState(ReceiptState state, String text) =>
    SignState(text, icon: stateIcon(state), tone: stateTone(state));

IconData fieldIcon(IncidentDetails details, IncidentField field) =>
    switch (field) {
      IncidentField.type => RescueIcons.forIncident(details.typeCode),
      IncidentField.urgency => RescueIcons.urgent,
      IncidentField.mobility => RescueIcons.canMove,
      IncidentField.place => RescueIcons.place,
      IncidentField.description => RescueIcons.text,
      IncidentField.peopleAffected => RescueIcons.people,
      IncidentField.injuredOrTrapped => RescueIcons.injured,
      IncidentField.accessibilityNeeds => RescueIcons.accessibility,
      IncidentField.immediateHazard => RescueIcons.hazard,
    };
