import 'package:flutter_test/flutter_test.dart';

import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';

void main() {
  late RescueMeshDatabase database;
  late DriftRescueMeshLocalStore store;
  final now = DateTime.utc(2026, 8, 5, 12);

  setUp(() {
    database = RescueMeshDatabase.memory();
    store = DriftRescueMeshLocalStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('stores inbound envelope and queued receipt transactionally', () async {
    await store.storeInboundAndQueueReceipt(
      inbound: _message('env_in_1', 'msg_1', receiptState: 'received'),
      receivedAt: now,
      receipt: _message('env_out_receipt_1', 'msg_receipt_1'),
      queuedAt: now,
    );

    final inbound = await store.inboundByEnvelopeId('env_in_1');
    final dueOutbound = await store.dueOutbound(now);

    expect(inbound?.receiptState, 'received');
    expect(inbound?.peerId, 'peer_alpha');
    expect(dueOutbound.map((message) => message.envelopeId), [
      'env_out_receipt_1',
    ]);
  });

  test('rolls back inbox write when outbox insert fails', () async {
    await expectLater(
      store.storeInboundAndQueueReceipt(
        inbound: _message('env_in_rollback', 'msg_rollback'),
        receivedAt: now,
        receipt: _message('env_bad_receipt', 'msg_bad', hopLimit: -1),
        queuedAt: now,
      ),
      throwsA(anything),
    );

    expect(await store.inboundByEnvelopeId('env_in_rollback'), isNull);
    expect(await store.dueOutbound(now), isEmpty);
  });

  test('keeps incident revisions immutable and ordered', () async {
    await store.appendRevision(
      IncidentRevisionDraft(
        revisionId: 'rev_1',
        incidentId: 'inc_1',
        revisionNumber: 1,
        actorId: 'dev_1',
        organisationId: 'org_1',
        payloadHash: 'hash_rev_1',
        revisionJson: '{"status":"draft"}',
        createdAt: now,
      ),
    );
    await store.appendRevision(
      IncidentRevisionDraft(
        revisionId: 'rev_2',
        incidentId: 'inc_1',
        parentRevisionId: 'rev_1',
        revisionNumber: 2,
        actorId: 'dev_1',
        organisationId: 'org_1',
        payloadHash: 'hash_rev_2',
        revisionJson: '{"status":"queued"}',
        createdAt: now.add(const Duration(minutes: 1)),
      ),
    );

    final revisions = await store.revisionsForIncident('inc_1');

    expect(revisions.map((revision) => revision.revisionId), [
      'rev_1',
      'rev_2',
    ]);
    await expectLater(
      database.customStatement(
        "UPDATE incident_revisions SET revision_json = '{}' WHERE revision_id = 'rev_1'",
      ),
      throwsA(anything),
    );
    await expectLater(
      database.customStatement(
        "DELETE FROM incident_revisions WHERE revision_id = 'rev_1'",
      ),
      throwsA(anything),
    );
  });

  test('stores audit events for incident scope', () async {
    await store.appendAuditEvent(
      AuditEventDraft(
        eventId: 'audit_1',
        eventType: 'incident.revision.appended',
        actorId: 'dev_1',
        actorRole: 'guest',
        organisationId: 'org_1',
        incidentId: 'inc_1',
        eventJson: '{"revisionId":"rev_1"}',
        eventHash: 'hash_audit_1',
        occurredAt: now,
      ),
    );

    final events = await store.auditEventsForIncident('inc_1');

    expect(events.single.eventType, 'incident.revision.appended');
    expect(events.single.organisationId, 'org_1');
  });

  test('upserts peer checkpoints and sync cursors by scope', () async {
    await store.upsertPeerCheckpoint(
      PeerCheckpointDraft(
        peerId: 'peer_alpha',
        organisationId: 'org_1',
        lastEnvelopeId: 'env_1',
        lastLogicalCounter: 12,
        lastSeenAt: now,
        trustedUntil: now.add(const Duration(hours: 2)),
        checkpointJson: '{"counter":12}',
      ),
    );
    await store.upsertSyncCursor(
      SyncCursorDraft(
        cursorId: 'cursor_1',
        scopeType: 'organisation',
        scopeId: 'org_1',
        direction: 'pull',
        position: 'server-token-1',
        updatedAt: now,
        cursorJson: '{"position":"server-token-1"}',
      ),
    );
    await store.upsertSyncCursor(
      SyncCursorDraft(
        cursorId: 'cursor_2',
        scopeType: 'organisation',
        scopeId: 'org_1',
        direction: 'pull',
        position: 'server-token-2',
        updatedAt: now.add(const Duration(minutes: 5)),
        cursorJson: '{"position":"server-token-2"}',
      ),
    );

    final checkpoint = await store.peerCheckpoint('peer_alpha');
    final cursor = await store.syncCursor(
      scopeType: 'organisation',
      scopeId: 'org_1',
      direction: 'pull',
    );

    expect(checkpoint?.lastLogicalCounter, 12);
    expect(cursor?.cursorId, 'cursor_2');
    expect(cursor?.position, 'server-token-2');
  });
}

StoredMessageDraft _message(
  String envelopeId,
  String messageId, {
  String receiptState = 'queued',
  int hopLimit = 4,
}) {
  return StoredMessageDraft(
    envelopeId: envelopeId,
    messageId: messageId,
    schemaVersion: 'rescuemesh.message-envelope.v1',
    payloadType: 'incident.report.created.v1',
    priority: 'critical',
    audienceType: 'organisation',
    audienceId: 'org_1',
    hopLimit: hopLimit,
    payloadHash: 'hash_$envelopeId',
    signatureKeyId: 'key_dev_1',
    encryptionMode: 'xchacha20-poly1305',
    receiptState: receiptState,
    expiresAt: DateTime.utc(2026, 8, 6),
    envelopeJson: '{"envelopeId":"$envelopeId"}',
    payloadJson: '{"messageId":"$messageId"}',
    fromPeerId: 'peer_alpha',
  );
}
