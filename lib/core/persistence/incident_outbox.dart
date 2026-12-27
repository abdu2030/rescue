import 'dart:convert';

import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/incident_payload.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../security/envelope_signing.dart';
import 'audit_log.dart';
import 'emergency_reserve.dart';
import 'repositories.dart';

/// How long a report may travel before phones stop passing it on.
const incidentLifetime = Duration(hours: 72);
const incidentHopLimit = 7;

const _followUps = {
  PayloadType.incidentCorrected,
  PayloadType.incidentCancelled,
};

typedef QueuedIncident = ({
  String incidentId,
  DateTime savedAt,
  DateTime passOnFrom,
});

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

  /// Stores the first revision, its message, and an audit event together or not
  /// at all. [alsoStore] runs in the same transaction.
  ///
  /// The message waits for [holdFor] before it may be passed on. The waiting
  /// time is stored too, so it also ends if the app is closed.
  Future<QueuedIncident> queue({
    required String payloadType,
    required MessagePriority priority,
    required Map<String, Object?> details,
    Duration holdFor = Duration.zero,
    Future<void> Function(String incidentId, DateTime now)? alsoStore,
  }) async {
    final incidentId = newOpaqueId('inc');
    final savedAt = await reserve.guard(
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
    return (
      incidentId: incidentId,
      savedAt: savedAt,
      passOnFrom: savedAt.add(holdFor),
    );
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
        auditType: auditType,
        alsoStore: alsoStore,
      ),
    );
  }

  Future<DateTime> _save({
    required String incidentId,
    required int revisionNumber,
    required String payloadType,
    required MessagePriority priority,
    required bool isExercise,
    required Map<String, Object?> details,
    required String auditType,
    String? parentRevisionId,
    Duration holdFor = Duration.zero,
    Future<void> Function(String envelopeId, DateTime now)? alsoStore,
  }) async {
    final nodeId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(nodeId);
    final now = _clock().toUtc();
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
      hopLimit: incidentHopLimit,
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
          expiresAt: content.expiresAt,
          envelopeJson: canonicalizeJson(envelopeJson),
          payloadJson: canonicalizeJson(payload),
          nextAttemptAt: now.add(holdFor),
          incidentId: incidentId,
          logicalCounter: counter,
        ),
        now,
      );
      await AuditLog(_store).record(
        auditType,
        actorId: nodeId,
        incidentId: incidentId,
        now: now,
        references: {
          'revisionId': revisionId,
          'messageId': content.messageId,
          'payloadHash': content.payloadHash,
        },
      );
      await alsoStore?.call(content.envelopeId, now);
    });
    return now;
  }
}
