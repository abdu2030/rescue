import 'dart:convert';
import 'dart:developer' as developer;

import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/incident_payload.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../protocol/sender_quota.dart';
import '../security/envelope_signing.dart';
import 'audit_log.dart';
import 'emergency_reserve.dart';
import 'repositories.dart';
import 'unsigned_incidents.dart';

const _followUps = {
  PayloadType.incidentCorrected,
  PayloadType.incidentCancelled,
  PayloadType.attachmentAdded,
};

/// [waitsFor] is how long the incident still stays on this phone.
typedef QueuedIncident = ({String incidentId, Duration waitsFor});

/// Turns reports, corrections, and cancellations into signed revisions and
/// queues them on this phone.
class IncidentOutbox {
  const IncidentOutbox({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    required this.isExercise,
    this.reserve = const EmergencyReserve.none(),
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final DateTime Function() _clock;

  /// Signed into every new incident, so practice never looks like an emergency.
  final bool isExercise;

  /// Space that is given up when the phone is too full to save a report.
  final EmergencyReserve reserve;

  UnsignedIncidents get _unsigned => UnsignedIncidents(_store.database);

  /// Stores an incident in one small write, so that it is safe before the slow
  /// part begins. Follow it with [queueStored].
  Future<UnsignedIncident> storeUnsigned({
    required String payloadType,
    required MessagePriority priority,
    required Map<String, Object?> details,
    Duration holdFor = Duration.zero,
  }) async {
    final incident = (
      incidentId: newOpaqueId('inc'),
      payloadType: payloadType,
      priority: priority,
      details: details,
      isExercise: isExercise,
      holdFor: holdFor,
      savedAt: _clock().toUtc(),
    );
    await reserve.guard(() => _unsigned.add(incident));
    return incident;
  }

  /// Signs and queues [incident], with [moreDetails] that were not known yet.
  /// It keeps the time at which it was stored.
  ///
  /// When this fails nothing stays behind, because the person is told that
  /// nothing was saved.
  Future<QueuedIncident> queueStored(
    UnsignedIncident incident, {
    Map<String, Object?> moreDetails = const {},
  }) async {
    try {
      return await _queueStored(incident, moreDetails);
    } on Object {
      try {
        await _unsigned.remove(incident.incidentId);
      } on Object {
        // The next start signs it. That is better than losing it.
      }
      rethrow;
    }
  }

  /// Incidents that were stored but not signed before the app was closed.
  Future<List<UnsignedIncident>> unsigned() => _unsigned.all();

  /// Queues [incidents]. What cannot be signed stays for the next start.
  Future<void> queueEarlier(List<UnsignedIncident> incidents) async {
    for (final incident in incidents) {
      try {
        await _queueStored(incident, const {});
      } on Object catch (error) {
        developer.log(
          'An earlier SOS could not be queued',
          name: 'rescuemesh.storage',
          error: error.runtimeType,
        );
      }
    }
  }

  Future<QueuedIncident> _queueStored(
    UnsignedIncident incident,
    Map<String, Object?> moreDetails,
  ) async {
    final waitsFor = await reserve.guard(
      () => _save(
        incidentId: incident.incidentId,
        revisionNumber: 1,
        payloadType: incident.payloadType,
        priority: incident.priority,
        isExercise: incident.isExercise,
        details: {...incident.details, ...moreDetails},
        holdFor: incident.holdFor,
        savedAt: incident.savedAt,
        auditType: 'incident.queued',
        alsoStore: (_, _) async {
          if (await _unsigned.remove(incident.incidentId)) return;
          throw StateError('${incident.incidentId} is already queued.');
        },
      ),
    );
    return (incidentId: incident.incidentId, waitsFor: waitsFor);
  }

  /// Stores the first revision, its message, and an audit event together or not
  /// at all. [alsoStore] runs in the same transaction.
  ///
  /// The message waits for [holdFor] before it may be passed on. A report waits
  /// longer when there were too many before it, see [SenderQuota]. The waiting
  /// time is stored too, so it also ends if the app is closed.
  Future<QueuedIncident> queue({
    required String payloadType,
    required MessagePriority priority,
    required Map<String, Object?> details,
    Duration holdFor = Duration.zero,
    Future<void> Function(String incidentId, DateTime now)? alsoStore,
  }) async {
    final incidentId = newOpaqueId('inc');
    final waitsFor = await reserve.guard(
      () => _save(
        incidentId: incidentId,
        revisionNumber: 1,
        payloadType: payloadType,
        priority: priority,
        isExercise: isExercise,
        details: details,
        holdFor: holdFor,
        auditType: 'incident.queued',
        alsoStore: (_, now) async => alsoStore?.call(incidentId, now),
      ),
    );
    return (incidentId: incidentId, waitsFor: waitsFor);
  }

  /// Ends the waiting time. Returns false when the incident is not waiting.
  Future<bool> release(String incidentId) =>
      _store.releaseIncident(incidentId, _clock());

  /// Removes the incident from this phone. Returns false once there was an
  /// attempt to pass it on; that needs [cancel] instead. [alsoRemove] runs in
  /// the same transaction.
  Future<bool> withdraw(
    String incidentId, {
    Future<void> Function()? alsoRemove,
  }) async {
    final nodeId = (await _signer.identity()).deviceId;
    return _store.database.transaction(() async {
      if (!await _store.withdrawIncident(incidentId)) return false;
      await alsoRemove?.call();
      await AuditLog(_store).record(
        'incident.withdrawn',
        actorId: nodeId,
        incidentId: incidentId,
        now: _clock(),
      );
      return true;
    });
  }

  /// Adds a signed correction with only the changed details. Earlier revisions
  /// stay as they are, here and on every phone that has them.
  Future<void> correct(
    String incidentId, {
    required Map<String, Object?> changes,
  }) async {
    if (changes.isEmpty) throw ArgumentError('There is nothing to correct.');
    await _follow(
      incidentId,
      payloadType: PayloadType.incidentCorrected,
      details: {'changes': changes},
      auditType: 'incident.corrected',
    );
  }

  /// Adds a signed cancellation, which follows the report to every phone that
  /// may have it. Messages that are still waiting here are not passed on.
  Future<void> cancel(
    String incidentId, {
    required CancellationReason reason,
  }) => _follow(
    incidentId,
    payloadType: PayloadType.incidentCancelled,
    details: {'reason': reason.name},
    auditType: 'incident.cancelled',
    alsoStore: (envelopeId, now) => _store.cancelMessages(
      incidentId,
      exceptEnvelopeId: envelopeId,
      now: now,
    ),
  );

  Future<void> _follow(
    String incidentId, {
    required String payloadType,
    required Map<String, Object?> details,
    required String auditType,
    Future<void> Function(String envelopeId, DateTime now)? alsoStore,
  }) async {
    final messages = await _store.messagesForIncident(incidentId);
    final revisions = await _store.revisionsForIncident(incidentId);
    if (messages.isEmpty || revisions.isEmpty) {
      throw StateError('$incidentId is not a report of this phone.');
    }
    final report = messages.singleWhere(
      (message) => !_followUps.contains(message.payloadType),
    );
    if (messages.any(
          (message) => message.payloadType == PayloadType.incidentCancelled,
        ) ||
        report.receiptState == ReceiptState.rejected.name) {
      throw StateError('$incidentId is closed.');
    }
    final original = MessageEnvelope.fromJson(
      jsonDecode(report.envelopeJson) as Map<String, Object?>,
    );
    final latest = revisions.last;
    final now = _clock().toUtc();

    // Two changes at the same time get the same number. The database accepts
    // only one of them.
    await reserve.guard(
      () => _save(
        incidentId: incidentId,
        parentRevisionId: latest.revisionId,
        revisionNumber: latest.revisionNumber + 1,
        payloadType: payloadType,
        priority: MessagePriority.values.byName(report.priority),
        isExercise: original.isExercise,
        details: details,
        holdFor: _remainingHold(report, now),
        auditType: auditType,
        alsoStore: alsoStore,
      ),
    );
  }

  /// A change never leaves before the report that it belongs to.
  Duration _remainingHold(StoredMessage report, DateTime now) {
    final waitsUntil = report.nextAttemptAt;
    if (waitsUntil == null || report.attemptCount > 0) return Duration.zero;
    final rest = waitsUntil.difference(now);
    if (rest.isNegative) return Duration.zero;
    // Longer than the whole waiting time means that the clock was set back.
    final whole = waitsUntil.difference(report.createdAt);
    return rest > whole ? Duration.zero : rest;
  }

  /// Returns how long the message waits.
  Future<Duration> _save({
    required String incidentId,
    required int revisionNumber,
    required String payloadType,
    required MessagePriority priority,
    required bool isExercise,
    required Map<String, Object?> details,
    required String auditType,
    String? parentRevisionId,
    Duration holdFor = Duration.zero,
    DateTime? savedAt,
    Future<void> Function(String envelopeId, DateTime now)? alsoStore,
  }) async {
    final nodeId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(nodeId);
    final now = (savedAt ?? _clock()).toUtc();
    final waitsFor = payloadType == PayloadType.reportCreated
        ? _longer(
            holdFor,
            SenderQuota.reportLeaves(
              await _store.reportTimes(now),
              now,
            ).difference(now),
          )
        : holdFor;
    final revisionId = newOpaqueId('rev');
    const trustLevel = SenderTrustLevel.guest;

    final payload = <String, Object?>{
      ...details,
      'incidentId': incidentId,
      'revisionId': revisionId,
      'parentRevisionId': ?parentRevisionId,
      'revisionNumber': revisionNumber,
      'reporterScope': trustLevel.name,
    };
    final content = EnvelopeContent(
      envelopeId: newOpaqueId('env'),
      messageId: newOpaqueId('msg'),
      createdAt: now,
      expiresAt: now.add(incidentLifetime),
      nodeId: nodeId,
      logicalCounter: counter,
      priority: priority,
      trustLevel: trustLevel,
      isExercise: isExercise,
      audience: {'type': 'incident', 'incidentId': incidentId},
      hopLimit: SenderQuota.hops,
      payloadType: payloadType,
      payloadHash: payloadHashOf(payload),
      encryption: unsealedEncryption,
    );
    final envelope = await _signer.sign(content);
    final envelopeJson = envelope.toJson();

    await _store.database.transaction(() async {
      await _store.appendRevision(
        IncidentRevisionDraft(
          revisionId: revisionId,
          incidentId: incidentId,
          parentRevisionId: parentRevisionId,
          revisionNumber: revisionNumber,
          actorId: nodeId,
          payloadHash: content.payloadHash,
          revisionJson: canonicalizeJson({
            'envelope': envelopeJson,
            'payload': payload,
          }),
          createdAt: now,
        ),
      );
      await _store.enqueueOutbound(
        StoredMessageDraft(
          envelopeId: content.envelopeId,
          messageId: content.messageId,
          schemaVersion: envelopeSchemaVersion,
          payloadType: payloadType,
          priority: priority.name,
          audienceType: 'incident',
          audienceId: incidentId,
          hopLimit: content.hopLimit,
          payloadHash: content.payloadHash,
          signatureKeyId: envelope.signature.keyId,
          encryptionMode: '${unsealedEncryption['mode']}',
          receiptState: ReceiptState.queued.name,
          expiresAt: envelope.expiresAt,
          envelopeJson: canonicalizeJson(envelopeJson),
          payloadJson: canonicalizeJson(payload),
          // From now, because signing took a part of the time.
          nextAttemptAt: _clock().toUtc().add(waitsFor),
          incidentId: incidentId,
          logicalCounter: counter,
        ),
        now,
      );
      await AuditLog(_store).record(
        auditType,
        actorId: nodeId,
        incidentId: incidentId,
        now: _clock().toUtc(),
        references: {
          'revisionId': revisionId,
          'messageId': content.messageId,
          'payloadHash': content.payloadHash,
        },
      );
      await alsoStore?.call(content.envelopeId, now);
    });
    return waitsFor;
  }

  static Duration _longer(Duration a, Duration b) => a > b ? a : b;
}
