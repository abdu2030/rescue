import 'package:material_ui/material_ui.dart';

import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../domain/entities/tracked_incident.dart';

/// The one text for each state. No screen may word a state in its own way.
String stateText(ReceiptState state, {int phoneCount = 0}) => switch (state) {
  ReceiptState.draft => 'Draft',
  ReceiptState.queued => 'Saved on this phone',
  ReceiptState.relayed =>
    phoneCount == 1
        ? '1 phone nearby is carrying it'
        : '$phoneCount phones nearby are carrying it',
  ReceiptState.uploaded => 'Uploaded by a phone with internet',
  ReceiptState.received => 'Received by the coordination centre',
  ReceiptState.acknowledged => 'Seen by a coordinator',
  ReceiptState.verified => 'Checked and confirmed',
  ReceiptState.failed => 'Could not be passed on. Trying again.',
  ReceiptState.expired => 'Too old to pass on',
  ReceiptState.cancelled => 'Cancelled by you',
  ReceiptState.rejected => 'Refused',
};

/// What the state does and does not mean for the person.
String stateNote(ReceiptState state) => switch (state) {
  ReceiptState.draft => 'It is not leaving this phone.',
  ReceiptState.queued =>
    'Only this phone has it. This version cannot pass reports on yet, so call an official emergency number if you can.',
  ReceiptState.relayed =>
    'They try to pass it on. This does not mean that help knows about it.',
  ReceiptState.uploaded => 'The coordination centre has not confirmed it yet.',
  ReceiptState.received => 'No coordinator has confirmed it yet.',
  ReceiptState.acknowledged ||
  ReceiptState.verified => 'This is not a promise that help is on the way.',
  ReceiptState.failed => 'It is still saved on this phone.',
  ReceiptState.expired =>
    'Phones no longer pass it on. Save a new report if you still need help.',
  ReceiptState.cancelled => 'You withdrew it.',
  ReceiptState.rejected => 'It will not be handled.',
};

/// What has not happened yet.
String missingText(ReceiptState next) => switch (next) {
  ReceiptState.relayed => 'Not passed on yet',
  ReceiptState.received => 'Not confirmed by the coordination centre yet',
  _ => 'Not seen by a coordinator yet',
};

RescueTone stateTone(ReceiptState state) => switch (state) {
  ReceiptState.received ||
  ReceiptState.acknowledged ||
  ReceiptState.verified => RescueTone.safe,
  ReceiptState.queued ||
  ReceiptState.failed ||
  ReceiptState.expired => RescueTone.warning,
  ReceiptState.rejected => RescueTone.critical,
  ReceiptState.draft ||
  ReceiptState.relayed ||
  ReceiptState.uploaded ||
  ReceiptState.cancelled => RescueTone.info,
};

IconData stateIcon(ReceiptState state) => switch (state) {
  ReceiptState.draft => Icons.edit_note_outlined,
  ReceiptState.queued => Icons.phonelink_lock_outlined,
  ReceiptState.relayed => Icons.devices_other_outlined,
  ReceiptState.uploaded => Icons.cloud_upload_outlined,
  ReceiptState.received => Icons.domain_outlined,
  ReceiptState.acknowledged => Icons.visibility_outlined,
  ReceiptState.verified => Icons.verified_outlined,
  ReceiptState.failed => Icons.sync_problem_outlined,
  ReceiptState.expired => Icons.timer_off_outlined,
  ReceiptState.cancelled => Icons.close_outlined,
  ReceiptState.rejected => Icons.block_outlined,
};

String refusalText(RefusalReason reason) => switch (reason) {
  RefusalReason.duplicate => 'It was already reported.',
  RefusalReason.notEnoughInformation => 'There was not enough information.',
  RefusalReason.outsideArea => 'The place is outside the area they cover.',
  RefusalReason.other => 'No reason was given.',
};

String failureText(PassOnFailure failure) => switch (failure) {
  PassOnFailure.connectionLost =>
    'The connection to the other phone was lost. That phone may still have it.',
  PassOnFailure.refusedByPhone => 'The other phone did not take it.',
};

String cancellationText(CancellationReason reason, {required bool isSos}) =>
    switch (reason) {
      CancellationReason.mistake => 'It was a mistake',
      CancellationReason.noLongerNeeded =>
        isSos ? 'I am safe now' : 'Help is no longer needed',
      CancellationReason.duplicate => 'I reported it twice',
    };

String fieldText(IncidentField field) => switch (field) {
  IncidentField.place => 'place',
  IncidentField.description => 'what happened',
  IncidentField.peopleAffected => 'people affected',
  IncidentField.injuredOrTrapped => 'injured or trapped',
  IncidentField.accessibilityNeeds => 'accessibility or medical needs',
  IncidentField.immediateHazard => 'hazard nearby',
};

String incidentTitle(TrackedIncident incident) => incident.isSos
    ? 'SOS'
    : switch (incident.typeCode) {
        'medical' => 'Medical emergency',
        'fire' => 'Fire',
        'flood' => 'Flood',
        'buildingCollapse' => 'Building collapse',
        'violence' => 'Violence or security threat',
        'missingOrTrapped' => 'Missing or trapped person',
        'road' => 'Road incident',
        _ => 'Other emergency',
      };

IconData incidentIcon(TrackedIncident incident) => incident.isSos
    ? Icons.sos_outlined
    : switch (incident.typeCode) {
        'medical' => Icons.medical_services_outlined,
        'fire' => Icons.local_fire_department_outlined,
        'flood' => Icons.water_damage_outlined,
        'buildingCollapse' => Icons.domain_disabled_outlined,
        'violence' => Icons.shield_outlined,
        'missingOrTrapped' => Icons.person_search_outlined,
        'road' => Icons.car_crash_outlined,
        _ => Icons.emergency_outlined,
      };

/// The state in the words of the list and the report page.
String currentStateText(TrackedIncident incident, DateTime now) => stateText(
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
      ? 'Today, $clock'
      : '${formats.formatMediumDate(local)}, $clock';
}
