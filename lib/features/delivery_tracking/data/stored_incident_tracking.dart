import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/persistence/device_storage.dart';
import '../../../core/persistence/evidence_store.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../core/protocol/unknown_time.dart';
import '../domain/entities/tracked_incident.dart';
import '../domain/incident_tracking.dart';

/// Builds the report list from signed messages and checked receipts only.
class StoredIncidentTracking implements IncidentTracking {
  const StoredIncidentTracking(this._storage);

  final DeviceStorage _storage;

  @override
  Stream<void> get changes => _storage.changes;

  @override
  Future<TrackedReports> load() async {
    // One moment for all of it, so that a state never appears without its proof.
    return _storage.database.transaction(() async {
      final messages = <String, List<StoredMessage>>{};
      final descriptions = <String, StoredMessage>{};
      for (final message in await _storage.messages.incidentMessages()) {
        if (message.payloadType == PayloadType.attachmentAdded) {
          descriptions[message.messageId] = message;
        } else {
          (messages[message.incidentId!] ??= []).add(message);
        }
      }
      final receipts = <String, List<StoredReceipt>>{};
      for (final receipt in await _storage.messages.incidentReceipts()) {
        (receipts[receipt.messageId] ??= []).add(receipt);
      }
      final startTimes = await _storage.evidence.startTimesByIncident();
      final drafts = await _storage.evidence.editingDrafts();
      final evidence = await _storage.evidence.evidenceByIncident();

      final incidents = [
        for (final MapEntry(:key, :value) in messages.entries)
          _incident(key, value, receipts, startTimes[key], [
            for (final file in evidence[key] ?? const <EvidenceOfIncident>[])
              TrackedFile(
                kind: file.kind,
                bytes: file.byteLength,
                way: switch (descriptions[file.messageId]) {
                  final message? => ProvenWay(
                    expiresAt: message.expiresAt,
                    state: ReceiptState.values.byName(message.receiptState),
                    receipts: _checked(receipts[message.messageId]),
                  ),
                  null => null,
                },
              ),
          ]),
      ]..sort((a, b) => _place(b).compareTo(_place(a)));
      return (
        unfinished: [
          for (final draft in drafts)
            UnfinishedReport(
              draftId: draft.draftId,
              typeCode: _typeCode(draft.draftJson),
              changedAt: draft.updatedAt,
            ),
        ],
        incidents: incidents,
        damagedAt: _storage.putAsideAt,
      );
    });
  }

  /// The newest is on top. One whose time nobody knows may be the newest.
  static DateTime _place(TrackedIncident incident) =>
      isUnknownTime(incident.savedAt) ? noEnd : incident.savedAt;

  @override
  Future<void> correct(TrackedIncident incident, IncidentDetails corrected) {
    final fields = incident.details.differences(corrected);
    return _storage.outbox.correct(
      incident.incidentId,
      changes: {
        // The person entered an exact number.
        if (fields.contains(IncidentField.peopleAffected) &&
            incident.details.isPeopleMinimum)
          'peopleAffectedIsMinimum': false,
        for (final field in fields)
          _fieldNames[field]!: switch (field) {
            IncidentField.place => describedLocation(corrected.place),
            IncidentField.description => corrected.description.trim(),
            IncidentField.type => corrected.typeCode,
            IncidentField.urgency => corrected.urgency?.name,
            IncidentField.mobility => corrected.mobility?.name,
            IncidentField.peopleAffected => corrected.peopleAffected,
            IncidentField.injuredOrTrapped => corrected.hasInjuredOrTrapped,
            IncidentField.accessibilityNeeds => corrected.hasAccessibilityNeeds,
            IncidentField.immediateHazard => corrected.hasImmediateHazard,
          },
      },
    );
  }

  @override
  Future<bool> remove(String incidentId) async {
    var fileNames = const <String>[];
    final isRemoved = await _storage.outbox.withdraw(
      incidentId,
      alsoRemove: () async =>
          fileNames = await _storage.evidence.deleteDraftOfIncident(incidentId),
    );
    // Their keys are gone, so a file that stays behind is unreadable. It is
    // deleted at the next start.
    for (final fileName in fileNames) {
      try {
        await File(p.join(_storage.evidenceDirectory.path, fileName)).delete();
      } on FileSystemException {
        continue;
      }
    }
    return isRemoved;
  }

  @override
  Future<void> cancel(String incidentId, CancellationReason reason) =>
      _storage.outbox.cancel(incidentId, reason: reason);
}

/// Null when it is missing or not known. The report can be continued anyway.
String? _typeCode(String draftJson) {
  try {
    final draft = jsonDecode(draftJson) as Map<String, Object?>;
    return IncidentType.values.asNameMap()[draft['type']]?.name;
  } on FormatException {
    return null;
  }
}

const _fieldNames = {
  IncidentField.type: 'incidentType',
  IncidentField.urgency: 'urgency',
  IncidentField.mobility: 'mobility',
  IncidentField.place: 'location',
  IncidentField.description: 'description',
  IncidentField.peopleAffected: 'peopleAffected',
  IncidentField.injuredOrTrapped: 'hasInjuredOrTrapped',
  IncidentField.accessibilityNeeds: 'hasAccessibilityNeeds',
  IncidentField.immediateHazard: 'hasImmediateHazard',
};

TrackedIncident _incident(
  String incidentId,
  List<StoredMessage> messages,
  Map<String, List<StoredReceipt>> receipts,
  DateTime? startedAt,
  List<TrackedFile> files,
) {
  final revisions = [
    for (final message in messages)
      (message: message, payload: _payload(message)),
  ]..sort((a, b) => _revisionNumber(a.payload) - _revisionNumber(b.payload));
  final (message: report, payload: reported) = revisions.first;

  var details = const IncidentDetails();
  final updates = <IncidentUpdate>[];
  for (final (:message, :payload) in revisions) {
    final changes = switch (message.payloadType) {
      PayloadType.incidentCorrected =>
        payload['changes']! as Map<String, Object?>,
      PayloadType.incidentCancelled => const <String, Object?>{},
      _ => payload,
    };
    final before = details;
    details = _apply(details, changes);
    updates.add(_update(message, payload, changes, receipts, before));
  }

  return TrackedIncident(
    incidentId: incidentId,
    isSos: report.payloadType == PayloadType.sosCreated,
    isExercise: MessageEnvelope.fromJson(
      jsonDecode(report.envelopeJson) as Map<String, Object?>,
    ).isExercise,
    startedAt: startedAt,
    waitsUntil:
        report.payloadType == PayloadType.reportCreated &&
            report.attemptCount == 0
        ? report.nextAttemptAt
        : null,
    details: details,
    updates: updates,
    files: files,
    canBeRemoved: messages.every(
      (message) =>
          message.receiptState == ReceiptState.queued.name &&
          message.attemptCount == 0,
    ),
  );
}

List<CheckedReceipt> _checked(List<StoredReceipt>? receipts) => [
  for (final receipt in receipts ?? const <StoredReceipt>[])
    CheckedReceipt(
      state: receipt.state,
      signedAt: receipt.signedAt,
      receivedAt: receipt.receivedAt,
      reason: RefusalReason.values.asNameMap()[receipt.reason],
    ),
];

IncidentUpdate _update(
  StoredMessage message,
  Map<String, Object?> payload,
  Map<String, Object?> changes,
  Map<String, List<StoredReceipt>> receipts,
  IncidentDetails before,
) {
  final state = ReceiptState.values.byName(message.receiptState);
  final changedFields = {
    if (message.payloadType == PayloadType.incidentCorrected)
      for (final MapEntry(:key, :value) in _fieldNames.entries)
        if (changes.containsKey(value)) key,
  };
  final kind = switch (message.payloadType) {
    PayloadType.incidentCorrected
        when changedFields.isNotEmpty && changedFields.every(before.isUnsaid) =>
      IncidentUpdateKind.added,
    PayloadType.incidentCorrected => IncidentUpdateKind.corrected,
    PayloadType.incidentCancelled => IncidentUpdateKind.cancelled,
    _ => IncidentUpdateKind.created,
  };
  return IncidentUpdate(
    kind: kind,
    savedAt: message.createdAt,
    expiresAt: message.expiresAt,
    state: state,
    receipts: _checked(receipts[message.messageId]),
    failedAt: state == ReceiptState.failed ? message.stateChangedAt : null,
    failure: PassOnFailure.values.asNameMap()[message.stateReason],
    changedFields: changedFields,
    cancellationReason: CancellationReason.values
        .asNameMap()[payload['reason']],
  );
}

IncidentDetails _apply(IncidentDetails details, Map<String, Object?> changes) =>
    details.copyWith(
      typeCode: changes['incidentType'] as String?,
      urgency: IncidentUrgency.values.asNameMap()[changes['urgency']],
      mobility: PersonMobility.values.asNameMap()[changes['mobility']],
      place: switch (changes['location']) {
        {'source': 'reporterDescription', 'description': final String place} =>
          place,
        {'source': 'unknown'} => '',
        _ => null,
      },
      description: changes['description'] as String?,
      peopleAffected: changes['peopleAffected'] as int?,
      isPeopleMinimum: changes['peopleAffectedIsMinimum'] as bool?,
      hasInjuredOrTrapped: changes['hasInjuredOrTrapped'] as bool?,
      hasAccessibilityNeeds: changes['hasAccessibilityNeeds'] as bool?,
      hasImmediateHazard: changes['hasImmediateHazard'] as bool?,
    );

int _revisionNumber(Map<String, Object?> payload) =>
    payload['revisionNumber']! as int;

Map<String, Object?> _payload(StoredMessage message) =>
    jsonDecode(message.payloadJson) as Map<String, Object?>;
