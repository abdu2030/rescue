import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/message_envelope.dart';
import 'repositories.dart';

/// Appends events to the local audit chain. They name what happened, never what
/// a report says.
class AuditLog {
  const AuditLog(this._store);

  final DriftRescueMeshLocalStore _store;

  /// Call it in the transaction of the change that it describes.
  Future<void> record(
    String type, {
    required String actorId,
    required String incidentId,
    required DateTime now,
    Map<String, Object?> references = const {},
  }) async {
    final previousHash = await _store.latestAuditEventHash();
    final event = <String, Object?>{
      ...references,
      'eventType': type,
      'actorId': actorId,
      'incidentId': incidentId,
      'occurredAt': protocolTimestamp(now),
      'previousEventHash': previousHash,
    };
    await _store.appendAuditEvent(
      AuditEventDraft(
        eventId: newOpaqueId('aud'),
        eventType: type,
        actorId: actorId,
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
