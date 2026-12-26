import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../security/envelope_signing.dart';
import 'repositories.dart';

/// How long a report may travel before phones stop passing it on.
const incidentLifetime = Duration(hours: 72);
const incidentHopLimit = 7;

typedef QueuedIncident = ({
  String incidentId,
  DateTime savedAt,
  DateTime passOnFrom,
});

/// Turns a report into a signed first revision and queues it on this phone.
class IncidentOutbox {
  const IncidentOutbox({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    required this.isExercise,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final DateTime Function() _clock;

  /// Signed into every message, so practice never looks like an emergency.
  final bool isExercise;

  /// Stores the revision, its message, and an audit event together or not at
  /// all. [alsoStore] runs in the same transaction.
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
    final nodeId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(nodeId);
    final now = _clock().toUtc();
    final passOnFrom = now.add(holdFor);
    final incidentId = newOpaqueId('inc');
    final revisionId = newOpaqueId('rev');
    const trustLevel = SenderTrustLevel.guest;

    final payload = <String, Object?>{
      ...details,
      'incidentId': incidentId,
      'revisionId': revisionId,
      'revisionNumber': 1,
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
          revisionNumber: 1,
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
          nextAttemptAt: passOnFrom,
          incidentId: incidentId,
          logicalCounter: counter,
        ),
        now,
      );
      await _audit('incident.queued', nodeId, incidentId, now, {
        'revisionId': revisionId,
        'messageId': content.messageId,
        'payloadHash': content.payloadHash,
      });
      await alsoStore?.call(incidentId, now);
    });
    return (incidentId: incidentId, savedAt: now, passOnFrom: passOnFrom);
  }

  /// Ends the waiting time. Returns false when the incident is not waiting.
  Future<bool> release(String incidentId) =>
      _store.releaseIncident(incidentId, _clock());

  /// Removes the incident from this phone. Returns false once there was an
  /// attempt to pass it on; that needs a signed cancellation instead.
  Future<bool> withdraw(String incidentId) async {
    final nodeId = (await _signer.identity()).deviceId;
    return _store.database.transaction(() async {
      if (!await _store.withdrawIncident(incidentId)) return false;
      await _audit('incident.withdrawn', nodeId, incidentId, _clock(), {});
      return true;
    });
  }

  /// Audit events name what happened, never what the report says.
  Future<void> _audit(
    String type,
    String nodeId,
    String incidentId,
    DateTime now,
    Map<String, Object?> references,
  ) async {
    final previousHash = await _store.latestAuditEventHash();
    final event = <String, Object?>{
      ...references,
      'eventType': type,
      'actorId': nodeId,
      'incidentId': incidentId,
      'occurredAt': protocolTimestamp(now),
      'previousEventHash': previousHash,
    };
    await _store.appendAuditEvent(
      AuditEventDraft(
        eventId: newOpaqueId('aud'),
        eventType: type,
        actorId: nodeId,
        actorRole: SenderTrustLevel.guest.name,
        incidentId: incidentId,
        eventJson: canonicalizeJson(event),
        eventHash: payloadHashOf(event),
        previousEventHash: previousHash,
        occurredAt: now,
      ),
    );
  }
}
