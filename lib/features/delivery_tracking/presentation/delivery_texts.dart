import 'package:material_ui/material_ui.dart';

import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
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
String stateNote(RescueLocalizations texts, ReceiptState state) =>
    switch (state) {
      ReceiptState.draft => texts.stateDraftNote,
      ReceiptState.queued => texts.stateQueuedNote,
      ReceiptState.relayed => texts.stateRelayedNote,
      ReceiptState.uploaded => texts.stateUploadedNote,
      ReceiptState.received => texts.stateReceivedNote,
      ReceiptState.acknowledged ||
      ReceiptState.verified => texts.stateNoPromise,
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

/// Local date and time in the format that the phone uses.
String timeText(BuildContext context, DateTime time, DateTime now) {
  final formats = MaterialLocalizations.of(context);
  final local = time.toLocal();
  final clock = formats.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return DateUtils.isSameDay(local, now.toLocal())
      ? context.texts.timeToday(clock)
      : context.texts.timeOnDay(formats.formatMediumDate(local), clock);
}
