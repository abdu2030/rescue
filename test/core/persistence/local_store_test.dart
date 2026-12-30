import 'package:flutter_test/flutter_test.dart';

import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/protocol/sender_quota.dart';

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
    Future<InboundOutcome> save(String receiptId) => store.storeInbound(
      inbound: _message('env_in_1', 'msg_1', receiptState: 'received'),
      receivedAt: now,
      receipt: _message(receiptId, 'msg_receipt_1'),
      mostMessages: 10,
    );
    expect(await save('env_out_receipt_1'), InboundOutcome.stored);
    // Two phones hand over the same message.
    expect(await save('env_out_receipt_2'), InboundOutcome.alreadyHere);

    final inbound = await store.inbound(keyId: 'key_dev_1', messageId: 'msg_1');
    final dueOutbound = await store.dueOutbound(now);

    expect(inbound?.receiptState, 'received');
    expect(inbound?.peerId, 'peer_alpha');
    expect(dueOutbound.map((message) => message.envelopeId), [
      'env_out_receipt_1',
    ]);
  });

  test('rolls back inbox write when outbox insert fails', () async {
    await expectLater(
      store.storeInbound(
        inbound: _message('env_in_rollback', 'msg_rollback'),
        receivedAt: now,
        receipt: _message('env_bad_receipt', 'msg_bad', hopLimit: -1),
        mostMessages: 10,
      ),
      throwsA(anything),
    );

    expect(await store.inboundCount(), 0);
    expect(await store.dueOutbound(now), isEmpty);
  });

  group('makes room', () {
    Future<InboundOutcome> keep(
      String id, {
      String writer = 'dev_1',
      String kind = PayloadType.incidentCorrected,
      String priority = 'critical',
      Duration lives = const Duration(hours: 72),
      int most = 1000,
      String? incident,
    }) => store.storeInbound(
      inbound: _message(
        'env_$id',
        id,
        signatureKeyId: 'key_$writer',
        payloadType: kind,
        priority: priority,
        expiresAt: now.add(lives),
        audienceId: incident ?? 'inc_$id',
      ),
      receivedAt: now,
      mostMessages: most,
    );

    Future<List<String>> ids() async => [
      for (final row
          in await database
              .customSelect(
                'SELECT message_id FROM inbound_messages ORDER BY message_id',
              )
              .get())
        row.read<String>('message_id'),
    ];

    test('by giving up what matters least', () async {
      const hour = Duration(hours: 1);
      await keep('a', priority: 'low');
      await keep('b', priority: 'normal');
      await keep('c', kind: PayloadType.messageReceipt);
      await keep('d', lives: hour);
      await keep('e');
      for (final (i, left) in ['bcde', 'cde', 'de', 'e'].indexed) {
        expect(await keep('x$i', most: 5), InboundOutcome.stored);
        expect((await ids()).where((id) => id.length == 1).join(), left);
      }

      // What ends sooner than all others does not come in. A date far in the
      // future does not help either.
      expect(await keep('f', lives: hour, most: 5), InboundOutcome.noRoom);
      expect(await ids(), isNot(contains('f')));
      await keep('y', lives: const Duration(days: 9000), most: 5);
      await keep('z', most: 5);
      expect(await ids(), hasLength(5));
    });

    test('a cancelled report goes first', () async {
      await keep('sos', kind: PayloadType.sosCreated, incident: 'i');
      await keep('low', priority: 'low');
      await keep('end', kind: PayloadType.incidentCancelled, incident: 'i');
      expect(await keep('new', most: 3), InboundOutcome.stored);
      expect(await ids(), ['end', 'low', 'new']);

      // It also does not use up the share of its writer.
      const reports = SenderQuota.carriedReports;
      for (var i = 0; i < reports + 1; i++) {
        await keep('r$i', kind: PayloadType.reportCreated);
        if (i > 0) continue;
        await keep(
          'e',
          kind: PayloadType.incidentCancelled,
          incident: 'inc_r0',
        );
      }
      expect(await ids(), isNot(contains('r0')));
      expect(
        (await ids()).where((id) => id.startsWith('r')),
        hasLength(reports),
      );
    });

    test('one writer never fills the phone', () async {
      await keep('other', writer: 'dev_2', priority: 'low');
      for (var i = 0; i < SenderQuota.carriedMessages + 5; i++) {
        await keep('m$i', lives: Duration(hours: 1, minutes: i));
      }
      expect(await store.inboundCount(), SenderQuota.carriedMessages + 1);
      expect(await ids(), contains('other'));

      for (var i = 0; i < SenderQuota.carriedReports + 1; i++) {
        await keep(
          'r$i',
          writer: 'dev_3',
          kind: PayloadType.reportCreated,
          lives: Duration(hours: 1, minutes: i),
        );
      }
      final left = await ids();
      expect(left, isNot(contains('r0')));
      expect(
        left.where((id) => id.startsWith('r')),
        hasLength(SenderQuota.carriedReports),
      );

      for (var i = 0; i < SenderQuota.carriedFiles + 1; i++) {
        await keep(
          'f$i',
          writer: 'dev_4',
          kind: PayloadType.attachmentAdded,
          lives: Duration(hours: 1, minutes: i),
        );
      }
      final files = (await ids()).where((id) => id.startsWith('f'));
      expect(files, isNot(contains('f0')));
      expect(files, hasLength(SenderQuota.carriedFiles));
    });
  });

  test('hands out the most important message first', () async {
    for (final (id, priority, counter) in [
      ('env_low', 'low', 1),
      ('env_normal', 'normal', 2),
      ('env_critical_2', 'critical', 4),
      ('env_urgent', 'urgent', 3),
      ('env_critical_1', 'critical', 3),
    ]) {
      await store.enqueueOutbound(
        _message(id, 'msg_$id', priority: priority, logicalCounter: counter),
        now,
      );
    }

    final due = await store.dueOutbound(now);

    expect(due.map((message) => message.envelopeId), [
      'env_critical_1',
      'env_critical_2',
      'env_urgent',
      'env_normal',
      'env_low',
    ]);
  });

  test('queueing a message again does not undo its state', () async {
    await store.enqueueOutbound(_message('env_1', 'msg_1'), now);
    await store.markFailed(
      'env_1',
      reason: PassOnFailure.connectionLost,
      now: now,
      nextAttemptAt: now.add(const Duration(minutes: 1)),
    );
    await store.enqueueOutbound(_message('env_1', 'msg_1'), now);

    expect(await store.dueOutbound(now), isEmpty);
    final due = await store.dueOutbound(now.add(const Duration(minutes: 1)));
    expect(due.single.receiptState, 'failed');
    expect(due.single.stateReason, 'connectionLost');
  });

  test('a proven state can not turn into a failure', () async {
    await store.enqueueOutbound(_message('env_1', 'msg_1'), now);
    Future<void> fail(String envelopeId) =>
        store.markFailed(envelopeId, reason: .refusedByPhone, now: now);
    await fail('env_1');
    await fail('env_1');

    await store.recordReceipt(
      StoredReceipt(
        envelopeId: 'env_receipt',
        messageId: 'msg_1',
        state: ReceiptState.received,
        signerId: 'dev_centre',
        signedAt: now,
        receivedAt: now,
        envelopeJson: '{}',
        payloadJson: '{}',
      ),
    );

    await expectLater(fail('env_1'), throwsStateError);
    await expectLater(fail('env_unknown'), throwsStateError);
    expect(
      (await store.outboundByMessageId('msg_1'))?.receiptState,
      'received',
    );
  });

  test('a waiting time does not grow when the clock is set back', () async {
    await store.enqueueOutbound(
      _message(
        'env_1',
        'msg_1',
        nextAttemptAt: now.add(const Duration(seconds: 10)),
      ),
      now,
    );

    expect(await store.dueOutbound(now), isEmpty);
    final due = await store.dueOutbound(now.subtract(const Duration(days: 1)));
    expect(due, hasLength(1));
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
  String priority = 'critical',
  int hopLimit = 4,
  int logicalCounter = 0,
  DateTime? nextAttemptAt,
  String signatureKeyId = 'key_dev_1',
  String payloadType = 'incident.report.created.v1',
  DateTime? expiresAt,
  String audienceId = 'org_1',
}) {
  return StoredMessageDraft(
    envelopeId: envelopeId,
    messageId: messageId,
    schemaVersion: 'rescuemesh.message-envelope.v1',
    payloadType: payloadType,
    priority: priority,
    audienceType: 'organisation',
    audienceId: audienceId,
    hopLimit: hopLimit,
    payloadHash: 'hash_$envelopeId',
    signatureKeyId: signatureKeyId,
    encryptionMode: 'xchacha20-poly1305',
    receiptState: receiptState,
    expiresAt: expiresAt ?? DateTime.utc(2026, 8, 6),
    envelopeJson: '{"envelopeId":"$envelopeId"}',
    payloadJson: '{"messageId":"$messageId"}',
    fromPeerId: 'peer_alpha',
    logicalCounter: logicalCounter,
    nextAttemptAt: nextAttemptAt,
  );
}
