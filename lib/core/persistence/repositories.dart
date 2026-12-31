import 'package:drift/drift.dart';

import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../protocol/sender_quota.dart';
import 'local_database.dart';

class StoredMessageDraft {
  const StoredMessageDraft({
    required this.envelopeId,
    required this.messageId,
    required this.schemaVersion,
    required this.payloadType,
    required this.priority,
    required this.audienceType,
    required this.hopLimit,
    required this.payloadHash,
    required this.signatureKeyId,
    required this.encryptionMode,
    required this.receiptState,
    required this.expiresAt,
    required this.envelopeJson,
    required this.payloadJson,
    this.audienceId,
    this.fromPeerId,
    this.nextAttemptAt,
    this.attemptCount = 0,
    this.incidentId,
    this.logicalCounter = 0,
  });

  final String envelopeId;
  final String messageId;
  final String schemaVersion;
  final String payloadType;
  final String priority;
  final String audienceType;
  final String? audienceId;
  final int hopLimit;
  final String payloadHash;
  final String signatureKeyId;
  final String encryptionMode;
  final String receiptState;
  final DateTime expiresAt;
  final String envelopeJson;
  final String payloadJson;
  final String? fromPeerId;
  final DateTime? nextAttemptAt;
  final int attemptCount;
  final String? incidentId;
  final int logicalCounter;
}

class StoredMessage {
  const StoredMessage({
    required this.envelopeId,
    required this.messageId,
    required this.schemaVersion,
    required this.payloadType,
    required this.priority,
    required this.audienceType,
    required this.hopLimit,
    required this.payloadHash,
    required this.signatureKeyId,
    required this.encryptionMode,
    required this.receiptState,
    required this.createdAt,
    required this.expiresAt,
    required this.envelopeJson,
    required this.payloadJson,
    this.audienceId,
    this.peerId,
    this.nextAttemptAt,
    this.attemptCount = 0,
    this.incidentId,
    this.stateChangedAt,
    this.stateReason,
    this.sealedEnvelopeJson,
    this.sealedPayloadJson,
  });

  final String envelopeId;
  final String messageId;
  final String schemaVersion;
  final String payloadType;
  final String priority;
  final String audienceType;
  final String? audienceId;
  final int hopLimit;
  final String payloadHash;
  final String signatureKeyId;
  final String encryptionMode;
  final String receiptState;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String envelopeJson;
  final String payloadJson;
  final String? peerId;
  final DateTime? nextAttemptAt;
  final int attemptCount;
  final String? incidentId;

  /// Set when a state was reached without a receipt: failed or cancelled.
  final DateTime? stateChangedAt;
  final String? stateReason;

  /// The copy that only the coordination centre can open. Null until it is
  /// needed for the first time.
  final String? sealedEnvelopeJson;
  final String? sealedPayloadJson;
}

/// A checked receipt together with the signed message that proves it.
class StoredReceipt {
  const StoredReceipt({
    required this.envelopeId,
    required this.messageId,
    required this.state,
    required this.signerId,
    required this.signedAt,
    required this.receivedAt,
    required this.envelopeJson,
    required this.payloadJson,
    this.incidentId,
    this.reason,
  });

  final String envelopeId;

  /// The message that the receipt is about.
  final String messageId;
  final String? incidentId;
  final ReceiptState state;
  final String? reason;
  final String signerId;
  final DateTime signedAt;
  final DateTime receivedAt;
  final String envelopeJson;
  final String payloadJson;
}

class IncidentRevisionDraft {
  const IncidentRevisionDraft({
    required this.revisionId,
    required this.incidentId,
    required this.revisionNumber,
    required this.actorId,
    required this.payloadHash,
    required this.revisionJson,
    required this.createdAt,
    this.parentRevisionId,
    this.organisationId,
  });

  final String revisionId;
  final String incidentId;
  final String? parentRevisionId;
  final int revisionNumber;
  final String? organisationId;
  final String actorId;
  final String payloadHash;
  final String revisionJson;
  final DateTime createdAt;
}

class IncidentRevisionRecord extends IncidentRevisionDraft {
  const IncidentRevisionRecord({
    required super.revisionId,
    required super.incidentId,
    required super.revisionNumber,
    required super.actorId,
    required super.payloadHash,
    required super.revisionJson,
    required super.createdAt,
    super.parentRevisionId,
    super.organisationId,
  });
}

class AuditEventDraft {
  const AuditEventDraft({
    required this.eventId,
    required this.eventType,
    required this.actorId,
    required this.actorRole,
    required this.eventJson,
    required this.eventHash,
    required this.occurredAt,
    this.organisationId,
    this.incidentId,
    this.previousEventHash,
  });

  final String eventId;
  final String eventType;
  final String actorId;
  final String actorRole;
  final String? organisationId;
  final String? incidentId;
  final String eventJson;
  final String eventHash;
  final String? previousEventHash;
  final DateTime occurredAt;
}

class AuditEventRecord extends AuditEventDraft {
  const AuditEventRecord({
    required super.eventId,
    required super.eventType,
    required super.actorId,
    required super.actorRole,
    required super.eventJson,
    required super.eventHash,
    required super.occurredAt,
    super.organisationId,
    super.incidentId,
    super.previousEventHash,
  });
}

class PeerCheckpointDraft {
  const PeerCheckpointDraft({
    required this.peerId,
    required this.lastSeenAt,
    required this.checkpointJson,
    this.organisationId,
    this.lastEnvelopeId,
    this.lastLogicalCounter = 0,
    this.trustedUntil,
  });

  final String peerId;
  final String? organisationId;
  final String? lastEnvelopeId;
  final int lastLogicalCounter;
  final DateTime lastSeenAt;
  final DateTime? trustedUntil;
  final String checkpointJson;
}

class PeerCheckpointRecord extends PeerCheckpointDraft {
  const PeerCheckpointRecord({
    required super.peerId,
    required super.lastSeenAt,
    required super.checkpointJson,
    super.organisationId,
    super.lastEnvelopeId,
    super.lastLogicalCounter,
    super.trustedUntil,
  });
}

class SyncCursorDraft {
  const SyncCursorDraft({
    required this.cursorId,
    required this.scopeType,
    required this.scopeId,
    required this.direction,
    required this.position,
    required this.updatedAt,
    required this.cursorJson,
  });

  final String cursorId;
  final String scopeType;
  final String scopeId;
  final String direction;
  final String position;
  final DateTime updatedAt;
  final String cursorJson;
}

class SyncCursorRecord extends SyncCursorDraft {
  const SyncCursorRecord({
    required super.cursorId,
    required super.scopeType,
    required super.scopeId,
    required super.direction,
    required super.position,
    required super.updatedAt,
    required super.cursorJson,
  });
}

/// When a message of another phone arrived, and over how many phones. Which phone
/// brought it is not kept, because that would show who met whom.
typedef MessageWay = ({DateTime arrivedAt, int hopsMade});

/// What became of a message of another phone.
enum InboundOutcome {
  stored,

  /// It was here before, and is still here once.
  alreadyHere,

  /// Its writer used the number of a message or of an incident for something
  /// else before. Nothing changed.
  contradicts,

  /// Its sender has used its share, or this phone is full of messages that
  /// matter more. Nothing changed.
  noRoom,
}

abstract interface class InboxRepository {
  /// Returns false, and changes nothing, when it is already here.
  Future<bool> saveInbound(StoredMessageDraft message, DateTime receivedAt);

  /// A message is known by its number and the key that signed it. Anybody can
  /// repeat a number.
  Future<StoredMessage?> inbound({
    required String keyId,
    required String messageId,
  });

  /// Whether this phone carries the message with this number that the device
  /// [authorId] wrote.
  Future<bool> hasInboundOf(String authorId, {required String messageId});

  Future<int> inboundCount();

  /// Deletes messages of others, and own receipts for them, that expired or
  /// arrived before [receivedBefore].
  Future<void> removeOldMessages({
    required DateTime now,
    required DateTime receivedBefore,
  });

  /// Whether nobody else may get this message of another phone any more: its
  /// writer cancelled the incident, or an organisation withdrew the device that
  /// wrote it.
  Future<bool> mustStay(StoredMessage message);

  Future<void> countRefusedMessage(String reason, DateTime now);

  Future<bool> isRevoked(String deviceId);
}

abstract interface class OutboxRepository {
  /// Adding the same envelope again changes nothing, so it cannot undo a state
  /// that was reached in the meantime.
  Future<void> enqueueOutbound(StoredMessageDraft message, DateTime queuedAt);

  /// When the reports of this phone were written that did not expire yet, the
  /// oldest first. Times after [now] mean that the clock was set back.
  Future<List<DateTime>> reportTimes(DateTime now);

  /// Messages that may be passed on now, most important first.
  Future<List<StoredMessage>> dueOutbound(DateTime now, {int limit = 50});

  /// Call it before the first byte leaves this phone. From then on another phone
  /// may have the message, so it can no longer be removed without a trace.
  Future<void> recordAttempt(String envelopeId);

  /// Records that an attempt did not work. Throws a [StateError] when the
  /// protocol does not allow it.
  Future<void> markFailed(
    String envelopeId, {
    required PassOnFailure reason,
    required DateTime now,
    DateTime? nextAttemptAt,
  });

  /// Keeps the copy of a message that may leave this phone. The first one stays.
  Future<void> keepSealed(
    String envelopeId, {
    required String envelopeJson,
    required String payloadJson,
  });

  /// All messages about one incident of this phone, in no special order. Their
  /// payloads have the revision number.
  Future<List<StoredMessage>> messagesForIncident(String incidentId);

  /// The same for all incidents of this phone.
  Future<List<StoredMessage>> incidentMessages();

  /// Stops passing on every message about the incident except [exceptEnvelopeId],
  /// which tells the other phones that it was cancelled.
  Future<void> cancelMessages(
    String incidentId, {
    required String exceptEnvelopeId,
    required DateTime now,
  });

  /// Ends the waiting time of an incident that was never passed on. Returns
  /// false when there is none.
  Future<bool> releaseIncident(String incidentId, DateTime now);

  /// Removes an incident and its history from this phone. Returns false, and
  /// changes nothing, once there was an attempt to pass it on.
  Future<bool> withdrawIncident(String incidentId);

  /// Never returns the same number twice for one device.
  Future<int> nextLogicalCounter(String nodeId);
}

abstract interface class InboxOutboxRepository
    implements InboxRepository, OutboxRepository {
  /// Both or neither. Afterwards nobody has more than a [SenderQuota] here, and
  /// there are at most [mostMessages]. What matters least is deleted for that.
  Future<InboundOutcome> storeInbound({
    required StoredMessageDraft inbound,
    required DateTime receivedAt,
    required int mostMessages,
    StoredMessageDraft? receipt,
  });

  /// Notes that a message came once more, and keeps the copy that came over the
  /// fewest phones. Null when it is not here.
  Future<InboundOutcome?> storeAgain(
    StoredMessageDraft message,
    DateTime arrivedAt,
  );

  /// Whether the same message is here with the same content. Only the number of
  /// phones on its way may differ, because nobody signed that.
  Future<bool> hasSameInbound(StoredMessageDraft message);

  /// The first ones, at most three.
  Future<List<MessageWay>> waysOf({
    required String keyId,
    required String messageId,
  });

  /// What the receipts say that this phone carries for one message of the device
  /// [authorId].
  Future<List<ReceiptState>> carriedReceipts({
    required String messageId,
    required String authorId,
  });

  /// Deletes them all except [exceptMessageId], which says more. The word of this
  /// phone that it uploaded the message goes too.
  Future<void> removeOlderReceipts({
    required String messageId,
    required String authorId,
    required String exceptMessageId,
  });

  /// The receipt with this [state] that this phone signed for a message of the
  /// device [authorId].
  Future<StoredMessage?> sentReceipt({
    required String messageId,
    required String authorId,
    required ReceiptState state,
  });

  Future<void> removeInbound({
    required String keyId,
    required String messageId,
  });
}

abstract interface class ReceiptRepository {
  Future<StoredMessage?> outboundByMessageId(String messageId);

  /// Stores a checked receipt and moves the message to the proven state, unless
  /// a later one was reached before. Returns false when the signer already said
  /// the same.
  Future<bool> recordReceipt(StoredReceipt receipt);

  Future<int> receiptCount(String messageId, ReceiptState state);

  /// Receipts for all incidents of this phone.
  Future<List<StoredReceipt>> incidentReceipts();
}

abstract interface class IncidentRevisionRepository {
  Future<void> appendRevision(IncidentRevisionDraft revision);

  Future<List<IncidentRevisionRecord>> revisionsForIncident(String incidentId);
}

abstract interface class AuditEventRepository {
  Future<void> appendAuditEvent(AuditEventDraft event);

  Future<List<AuditEventRecord>> auditEventsForIncident(String incidentId);

  /// Hash of the newest event, which the next one refers to.
  Future<String?> latestAuditEventHash();
}

abstract interface class PeerCheckpointRepository {
  Future<void> upsertPeerCheckpoint(PeerCheckpointDraft checkpoint);

  Future<PeerCheckpointRecord?> peerCheckpoint(String peerId);
}

abstract interface class SyncCursorRepository {
  Future<void> upsertSyncCursor(SyncCursorDraft cursor);

  Future<SyncCursorRecord?> syncCursor({
    required String scopeType,
    required String scopeId,
    required String direction,
  });
}

class DriftRescueMeshLocalStore
    implements
        InboxOutboxRepository,
        ReceiptRepository,
        IncidentRevisionRepository,
        AuditEventRepository,
        PeerCheckpointRepository,
        SyncCursorRepository {
  DriftRescueMeshLocalStore(this.database);

  final RescueMeshDatabase database;

  void _announceChange() =>
      database.notifyUpdates({const TableUpdate('outbound_messages')});

  @override
  Future<bool> saveInbound(
    StoredMessageDraft message,
    DateTime receivedAt,
  ) async {
    final added = await database.customUpdate(
      _insertInboundSql,
      variables: [
        for (final value in _inboundValues(message, receivedAt))
          Variable(value),
      ],
    );
    if (added > 0) _announceInbound();
    return added > 0;
  }

  void _announceInbound() =>
      database.notifyUpdates({const TableUpdate('inbound_messages')});

  @override
  Future<StoredMessage?> inbound({
    required String keyId,
    required String messageId,
  }) async {
    final row = await database
        .customSelect(
          '''
        SELECT * FROM inbound_messages
        WHERE signature_key_id = ? AND message_id = ?
      ''',
          variables: [
            Variable.withString(keyId),
            Variable.withString(messageId),
          ],
        )
        .getSingleOrNull();
    return row == null ? null : _storedInbound(row);
  }

  @override
  Future<bool> hasInboundOf(
    String authorId, {
    required String messageId,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT 1 FROM inbound_messages
        WHERE message_id = ?
          AND instr(signature_key_id, 'key_' || ? || '_ed25519_') = 1
      ''',
          variables: [
            Variable.withString(messageId),
            Variable.withString(authorId),
          ],
        )
        .get();
    return rows.isNotEmpty;
  }

  @override
  Future<int> inboundCount() async {
    final row = await database
        .customSelect('SELECT count(*) AS n FROM inbound_messages')
        .getSingle();
    return row.read<int>('n');
  }

  @override
  Future<void> removeOldMessages({
    required DateTime now,
    required DateTime receivedBefore,
  }) async {
    final inbound = await database.customUpdate(
      '''
        DELETE FROM inbound_messages AS message
        WHERE expires_at <= ?1 OR received_at <= ?2
          -- Without its cancellation, a report would travel again.
          OR ${_isCancelled('message', 'AND (ending.expires_at <= ?1 OR ending.received_at <= ?2)')}
      ''',
      variables: [
        Variable.withString(_encodeDate(now)),
        Variable.withString(_encodeDate(receivedBefore)),
      ],
    );
    if (inbound > 0) _announceInbound();
    final receipts = await database.customUpdate(
      'DELETE FROM outbound_messages WHERE payload_type = ? AND expires_at <= ?',
      variables: [
        Variable.withString(PayloadType.messageReceipt),
        Variable.withString(_encodeDate(now)),
      ],
    );
    if (receipts > 0) _announceChange();
  }

  @override
  Future<bool> mustStay(StoredMessage message) async {
    final rows = await database
        .customSelect(
          '''
        SELECT 1 FROM inbound_messages AS message
        WHERE signature_key_id = ? AND message_id = ?
          AND ${mustStaySql('message')}
      ''',
          variables: [
            Variable.withString(message.signatureKeyId),
            Variable.withString(message.messageId),
          ],
        )
        .get();
    return rows.isNotEmpty;
  }

  @override
  Future<void> countRefusedMessage(String reason, DateTime now) =>
      database.customStatement(
        '''
          INSERT INTO refused_messages (reason, times, last_at)
          VALUES (?1, 1, ?2)
          ON CONFLICT (reason) DO UPDATE SET times = times + 1, last_at = ?2
        ''',
        [reason, _encodeDate(now)],
      );

  @override
  Future<bool> isRevoked(String deviceId) async {
    final rows = await database
        .customSelect(
          '''
        SELECT 1 FROM trusted_devices
        WHERE device_id = ? AND trust_state = 'revoked'
      ''',
          variables: [Variable.withString(deviceId)],
        )
        .get();
    return rows.isNotEmpty;
  }

  @override
  Future<StoredMessage?> sentReceipt({
    required String messageId,
    required String authorId,
    required ReceiptState state,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM outbound_messages
        WHERE payload_type = ? AND audience_id = ?
          AND json_extract(payload_json, '\$.messageId') = ?
          AND json_extract(payload_json, '\$.state') = ?
      ''',
          variables: [
            Variable.withString(PayloadType.messageReceipt),
            Variable.withString(authorId),
            Variable.withString(messageId),
            Variable.withString(state.name),
          ],
        )
        .get();
    return rows.isEmpty ? null : _storedOutbound(rows.first);
  }

  @override
  Future<void> keepSealed(
    String envelopeId, {
    required String envelopeJson,
    required String payloadJson,
  }) => database.customStatement(
    '''
      UPDATE outbound_messages
      SET sealed_envelope_json = ?, sealed_payload_json = ?
      WHERE envelope_id = ? AND sealed_envelope_json IS NULL
    ''',
    [envelopeJson, payloadJson, envelopeId],
  );

  @override
  Future<void> enqueueOutbound(
    StoredMessageDraft message,
    DateTime queuedAt,
  ) async {
    await database.customStatement(
      _insertOutboundSql,
      _outboundValues(message, queuedAt),
    );
    _announceChange();
  }

  @override
  Future<List<DateTime>> reportTimes(DateTime now) async {
    final rows = await database
        .customSelect(
          '''
        SELECT queued_at FROM outbound_messages
        WHERE payload_type = ?1 AND queued_at <= ?2 AND expires_at > ?2
        ORDER BY queued_at
      ''',
          variables: [
            Variable.withString(PayloadType.reportCreated),
            Variable.withString(_encodeDate(now)),
          ],
        )
        .get();
    return [for (final row in rows) _decodeDate(row.read('queued_at'))];
  }

  @override
  Future<List<StoredMessage>> dueOutbound(
    DateTime now, {
    int limit = 50,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM outbound_messages
        WHERE expires_at > ?1
          -- A message from the future means that the phone's clock was set
          -- back. Its waiting time is meaningless then.
          AND (next_attempt_at IS NULL OR next_attempt_at <= ?1
            OR queued_at > ?1)
          AND receipt_state IN ('queued', 'failed')
        ORDER BY $priorityRank, expires_at, logical_counter, envelope_id
        LIMIT ?2
      ''',
          variables: [
            Variable.withString(_encodeDate(now)),
            Variable.withInt(limit),
          ],
        )
        .get();

    return rows.map(_storedOutbound).toList(growable: false);
  }

  @override
  Future<void> recordAttempt(String envelopeId) async {
    final changed = await database.customUpdate(
      '''
        UPDATE outbound_messages SET attempt_count = attempt_count + 1
        WHERE envelope_id = ?
      ''',
      variables: [Variable.withString(envelopeId)],
    );
    if (changed != 1) throw StateError('$envelopeId is not in the outbox.');
    _announceChange();
  }

  @override
  Future<void> markFailed(
    String envelopeId, {
    required PassOnFailure reason,
    required DateTime now,
    DateTime? nextAttemptAt,
  }) {
    return database.transaction(() async {
      final row = await database
          .customSelect(
            'SELECT receipt_state FROM outbound_messages WHERE envelope_id = ?',
            variables: [Variable.withString(envelopeId)],
          )
          .getSingleOrNull();
      if (row == null) throw StateError('$envelopeId is not in the outbox.');

      const failed = ReceiptState.failed;
      final current = ReceiptState.values.byName(row.read('receipt_state'));
      if (current != failed && !current.canBecome(failed)) {
        throw StateError('A ${current.name} message cannot fail.');
      }
      await database.customStatement(
        '''
          UPDATE outbound_messages
          SET receipt_state = ?, state_reason = ?, state_changed_at = ?,
            next_attempt_at = ?, attempt_count = max(attempt_count, 1)
          WHERE envelope_id = ?
        ''',
        [
          failed.name,
          reason.name,
          _encodeDate(now),
          _encodeNullableDate(nextAttemptAt),
          envelopeId,
        ],
      );
      _announceChange();
    });
  }

  @override
  Future<List<StoredMessage>> messagesForIncident(String incidentId) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM outbound_messages WHERE incident_id = ?
      ''',
          variables: [Variable.withString(incidentId)],
        )
        .get();
    return rows.map(_storedOutbound).toList(growable: false);
  }

  @override
  Future<List<StoredMessage>> incidentMessages() async {
    final rows = await database.customSelect('''
      SELECT * FROM outbound_messages WHERE incident_id IS NOT NULL
    ''').get();
    return rows.map(_storedOutbound).toList(growable: false);
  }

  @override
  Future<void> cancelMessages(
    String incidentId, {
    required String exceptEnvelopeId,
    required DateTime now,
  }) async {
    await database.customUpdate(
      '''
        UPDATE outbound_messages
        SET receipt_state = 'cancelled', state_reason = NULL,
          state_changed_at = ?
        WHERE incident_id = ? AND envelope_id != ?
          AND receipt_state NOT IN ('expired', 'cancelled', 'rejected')
      ''',
      variables: [
        Variable.withString(_encodeDate(now)),
        Variable.withString(incidentId),
        Variable.withString(exceptEnvelopeId),
      ],
    );
    _announceChange();
  }

  @override
  Future<StoredMessage?> outboundByMessageId(String messageId) async {
    final rows = await database
        .customSelect(
          'SELECT * FROM outbound_messages WHERE message_id = ? LIMIT 1',
          variables: [Variable.withString(messageId)],
        )
        .get();
    return rows.isEmpty ? null : _storedOutbound(rows.single);
  }

  @override
  Future<bool> recordReceipt(StoredReceipt receipt) {
    return database.transaction(() async {
      final added = await database.customUpdate(
        '''
          INSERT INTO message_receipts (
            envelope_id, message_id, incident_id, state, reason, signer_id,
            signed_at, received_at, envelope_json, payload_json
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT DO NOTHING
        ''',
        variables: [
          Variable.withString(receipt.envelopeId),
          Variable.withString(receipt.messageId),
          Variable(receipt.incidentId),
          Variable.withString(receipt.state.name),
          Variable(receipt.reason),
          Variable.withString(receipt.signerId),
          Variable.withString(_encodeDate(receipt.signedAt)),
          Variable.withString(_encodeDate(receipt.receivedAt)),
          Variable.withString(receipt.envelopeJson),
          Variable.withString(receipt.payloadJson),
        ],
      );
      if (added == 0) return false;

      final before = [
        for (final state in ReceiptState.values)
          if (state.canBecome(receipt.state)) "'${state.name}'",
      ].join(', ');
      // The receipt also proves that an attempt was made.
      await database.customUpdate(
        '''
          UPDATE outbound_messages
          SET attempt_count = max(attempt_count, 1),
            receipt_state = CASE WHEN receipt_state IN ($before)
              THEN ?1 ELSE receipt_state END
          WHERE message_id = ?2
        ''',
        variables: [
          Variable.withString(receipt.state.name),
          Variable.withString(receipt.messageId),
        ],
      );
      _announceChange();
      return true;
    });
  }

  @override
  Future<int> receiptCount(String messageId, ReceiptState state) async {
    final row = await database
        .customSelect(
          '''
        SELECT count(*) AS n FROM message_receipts
        WHERE message_id = ? AND state = ?
      ''',
          variables: [
            Variable.withString(messageId),
            Variable.withString(state.name),
          ],
        )
        .getSingle();
    return row.read<int>('n');
  }

  @override
  Future<List<StoredReceipt>> incidentReceipts() async {
    final rows = await database.customSelect('''
      SELECT * FROM message_receipts WHERE incident_id IS NOT NULL
      ORDER BY received_at, envelope_id
    ''').get();
    return rows.map(_storedReceipt).toList(growable: false);
  }

  @override
  Future<bool> releaseIncident(String incidentId, DateTime now) async {
    final changed = await database.customUpdate(
      '''
        UPDATE outbound_messages SET next_attempt_at = ?
        WHERE incident_id = ? AND receipt_state = 'queued' AND attempt_count = 0
      ''',
      variables: [
        Variable.withString(_encodeDate(now)),
        Variable.withString(incidentId),
      ],
    );
    return changed > 0;
  }

  @override
  Future<bool> withdrawIncident(String incidentId) {
    final variables = [Variable.withString(incidentId)];
    return database.transaction(() async {
      final row = await database.customSelect('''
        SELECT
          count(*) AS total,
          coalesce(sum(receipt_state = 'queued' AND attempt_count = 0), 0)
            AS untouched
        FROM outbound_messages WHERE incident_id = ?
      ''', variables: variables).getSingle();
      final total = row.read<int>('total');
      if (total == 0 || row.read<int>('untouched') != total) return false;

      for (final statement in [
        "UPDATE outbound_messages SET receipt_state = 'cancelled' WHERE incident_id = ?",
        'DELETE FROM incident_revisions WHERE incident_id = ?',
        'DELETE FROM outbound_messages WHERE incident_id = ?',
      ]) {
        await database.customUpdate(statement, variables: variables);
      }
      _announceChange();
      return true;
    });
  }

  @override
  Future<int> nextLogicalCounter(String nodeId) async {
    final rows = await database.customWriteReturning(
      '''
        INSERT INTO logical_clocks (node_id, counter) VALUES (?, 1)
        ON CONFLICT(node_id) DO UPDATE SET counter = counter + 1
        RETURNING counter
      ''',
      variables: [Variable.withString(nodeId)],
    );
    return rows.single.read<int>('counter');
  }

  @override
  Future<InboundOutcome> storeInbound({
    required StoredMessageDraft inbound,
    required DateTime receivedAt,
    required int mostMessages,
    StoredMessageDraft? receipt,
  }) async {
    try {
      return await database.transaction(() async {
        final again = await _storeAgain(inbound, receivedAt);
        if (again != null) return again;
        if (await _hasBegun(inbound)) return InboundOutcome.contradicts;
        await saveInbound(inbound, receivedAt);
        await _addWay(inbound, receivedAt);
        await _deleteSurplusOf(inbound.signatureKeyId);
        final surplus = await inboundCount() - mostMessages;
        if (surplus > 0) {
          // Some more, because looking for them takes long.
          await _deleteLeastImportant(surplus + mostMessages ~/ 100);
        }
        final stored = await this.inbound(
          keyId: inbound.signatureKeyId,
          messageId: inbound.messageId,
        );
        if (stored == null) throw const _NoRoomException();
        if (receipt != null) await enqueueOutbound(receipt, receivedAt);
        return InboundOutcome.stored;
      });
    } on _NoRoomException {
      return InboundOutcome.noRoom;
    }
  }

  @override
  Future<InboundOutcome?> storeAgain(
    StoredMessageDraft message,
    DateTime arrivedAt,
  ) => database.transaction(() => _storeAgain(message, arrivedAt));

  Future<InboundOutcome?> _storeAgain(
    StoredMessageDraft message,
    DateTime arrivedAt,
  ) async {
    if (!await hasSameInbound(message)) {
      final other = await inbound(
        keyId: message.signatureKeyId,
        messageId: message.messageId,
      );
      return other == null ? null : InboundOutcome.contradicts;
    }
    await _addWay(message, arrivedAt);
    final improved = await database.customUpdate('''
        UPDATE inbound_messages SET envelope_json = ?3,
          hops_made = json_extract(?3, '\$.hopsMade'),
          bytes = length(CAST(?3 AS BLOB)) + length(CAST(payload_json AS BLOB))
        WHERE signature_key_id = ?1 AND message_id = ?2
          AND hops_made > json_extract(?3, '\$.hopsMade')
      ''', variables: _named(message));
    if (improved > 0) _announceInbound();
    return InboundOutcome.alreadyHere;
  }

  static List<Variable> _named(StoredMessageDraft message) => [
    Variable.withString(message.signatureKeyId),
    Variable.withString(message.messageId),
    Variable.withString(message.envelopeJson),
  ];

  @override
  Future<bool> hasSameInbound(StoredMessageDraft message) async {
    final rows = await database
        .customSelect(
          '''
        SELECT 1 FROM inbound_messages
        WHERE signature_key_id = ?1 AND message_id = ?2
          AND json_remove(envelope_json, '\$.hopsMade')
            = json_remove(?3, '\$.hopsMade')
          AND payload_json = ?4
      ''',
          variables: [
            ..._named(message),
            Variable.withString(message.payloadJson),
          ],
        )
        .get();
    return rows.isNotEmpty;
  }

  /// Whether the writer of this SOS or report has already begun the same incident
  /// with another message. Somebody else can use its number too, and that must
  /// not keep anybody from being heard.
  Future<bool> _hasBegun(StoredMessageDraft message) async {
    const beginnings = [PayloadType.sosCreated, PayloadType.reportCreated];
    if (!beginnings.contains(message.payloadType)) return false;
    final rows = await database
        .customSelect(
          '''
        SELECT 1 FROM inbound_messages
        WHERE audience_id = ? AND payload_type IN (?, ?)
          AND signature_key_id = ?
      ''',
          variables: [
            Variable.withString(message.audienceId!),
            for (final type in beginnings) Variable.withString(type),
            Variable.withString(message.signatureKeyId),
          ],
        )
        .get();
    return rows.isNotEmpty;
  }

  /// Only of reports. Nobody needs to know how a receipt came back.
  Future<void> _addWay(StoredMessageDraft message, DateTime arrivedAt) async {
    if (message.payloadType == PayloadType.messageReceipt) return;
    await database.customUpdate(
      '''
        INSERT INTO inbound_ways
        SELECT ?1, ?2, count(*) + 1, ?4,
          coalesce(json_extract(?3, '\$.hopsMade'), 0)
        FROM inbound_ways WHERE signature_key_id = ?1 AND message_id = ?2
        HAVING count(*) < 3
      ''',
      variables: [
        ..._named(message),
        Variable.withString(_encodeDate(arrivedAt)),
      ],
    );
  }

  @override
  Future<List<MessageWay>> waysOf({
    required String keyId,
    required String messageId,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT arrived_at, hops_made FROM inbound_ways
        WHERE signature_key_id = ? AND message_id = ? ORDER BY number
      ''',
          variables: [
            Variable.withString(keyId),
            Variable.withString(messageId),
          ],
        )
        .get();
    return [
      for (final row in rows)
        (
          arrivedAt: _decodeDate(row.read('arrived_at')),
          hopsMade: row.read('hops_made'),
        ),
    ];
  }

  /// Of one writer. The newest of each kind stay. A person who calls for help
  /// again is most likely where the newest SOS says.
  Future<void> _deleteSurplusOf(String keyId) => database.customUpdate(
    '''
      WITH own AS (
        SELECT message_id, payload_type, audience_id, priority, expires_at,
          received_at, signature_key_id
        FROM inbound_messages
        WHERE signature_key_id = ?1 AND payload_type != ?2
      )
      DELETE FROM inbound_messages
      WHERE signature_key_id = ?1 AND message_id IN (
        SELECT * FROM (
          SELECT message_id FROM own AS sos WHERE payload_type = ?3
            AND NOT EXISTS (
              SELECT 1 FROM own
              WHERE payload_type = ?4 AND audience_id = sos.audience_id
            )
          ORDER BY expires_at DESC, message_id LIMIT -1 OFFSET ?5
        )
        UNION SELECT * FROM (
          SELECT message_id FROM own WHERE payload_type = ?6
          ORDER BY ${mustStaySql('own')}, expires_at DESC, message_id
          LIMIT -1 OFFSET ?7
        )
        UNION SELECT * FROM (
          SELECT message_id FROM own WHERE payload_type = ?9
          ORDER BY ${mustStaySql('own')}, expires_at DESC, message_id
          LIMIT -1 OFFSET ?10
        )
        UNION SELECT * FROM (
          SELECT message_id FROM own ORDER BY ${_leastImportantFirst('own')}
          LIMIT max(0, (SELECT count(*) FROM own) - ?8)
        )
      )
    ''',
    variables: [
      Variable.withString(keyId),
      Variable.withString(PayloadType.messageReceipt),
      Variable.withString(PayloadType.sosCreated),
      Variable.withString(PayloadType.incidentCancelled),
      Variable.withInt(SenderQuota.openSos),
      Variable.withString(PayloadType.reportCreated),
      Variable.withInt(SenderQuota.carriedReports),
      Variable.withInt(SenderQuota.carriedMessages),
      Variable.withString(PayloadType.attachmentAdded),
      Variable.withInt(SenderQuota.carriedFiles),
    ],
  );

  Future<void> _deleteLeastImportant(int count) => database.customUpdate(
    '''
      DELETE FROM inbound_messages WHERE rowid IN (
        SELECT rowid FROM inbound_messages AS message
        ORDER BY ${_leastImportantFirst('message')} LIMIT ?
      )
    ''',
    variables: [Variable.withInt(count)],
  );

  @override
  Future<List<ReceiptState>> carriedReceipts({
    required String messageId,
    required String authorId,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT json_extract(payload_json, '\$.state') AS state
        FROM inbound_messages
        WHERE audience_id = ? AND payload_type = ?
          AND json_extract(payload_json, '\$.messageId') = ?
      ''',
          variables: [
            Variable.withString(authorId),
            Variable.withString(PayloadType.messageReceipt),
            Variable.withString(messageId),
          ],
        )
        .get();
    return [
      for (final row in rows) ReceiptState.values.byName(row.read('state')),
    ];
  }

  @override
  Future<void> removeOlderReceipts({
    required String messageId,
    required String authorId,
    required String exceptMessageId,
  }) async {
    const about = '''
      audience_id = ?1 AND payload_type = ?2
        AND json_extract(payload_json, '\$.messageId') = ?3''';
    final variables = [
      Variable.withString(authorId),
      Variable.withString(PayloadType.messageReceipt),
      Variable.withString(messageId),
      Variable.withString(exceptMessageId),
    ];
    final carried = await database.customUpdate(
      'DELETE FROM inbound_messages WHERE $about AND message_id != ?4',
      variables: variables,
    );
    if (carried > 0) _announceInbound();
    final own = await database.customUpdate('''
        DELETE FROM outbound_messages WHERE $about AND message_id != ?4
          AND json_extract(payload_json, '\$.state') = 'uploaded'
      ''', variables: variables);
    if (own > 0) _announceChange();
  }

  @override
  Future<void> removeInbound({
    required String keyId,
    required String messageId,
  }) async {
    final removed = await database.customUpdate(
      '''
        DELETE FROM inbound_messages
        WHERE signature_key_id = ? AND message_id = ?
      ''',
      variables: [Variable.withString(keyId), Variable.withString(messageId)],
    );
    if (removed > 0) _announceInbound();
  }

  @override
  Future<void> appendRevision(IncidentRevisionDraft revision) {
    return database.customStatement(_insertIncidentRevisionSql, [
      revision.revisionId,
      revision.incidentId,
      revision.parentRevisionId,
      revision.revisionNumber,
      revision.organisationId,
      revision.actorId,
      revision.payloadHash,
      revision.revisionJson,
      _encodeDate(revision.createdAt),
    ]);
  }

  @override
  Future<List<IncidentRevisionRecord>> revisionsForIncident(
    String incidentId,
  ) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM incident_revisions
        WHERE incident_id = ?
        ORDER BY revision_number
      ''',
          variables: [Variable.withString(incidentId)],
        )
        .get();

    return rows.map(_incidentRevision).toList(growable: false);
  }

  @override
  Future<void> appendAuditEvent(AuditEventDraft event) {
    return database.customStatement(_insertAuditEventSql, [
      event.eventId,
      event.eventType,
      event.actorId,
      event.actorRole,
      event.organisationId,
      event.incidentId,
      event.eventJson,
      event.eventHash,
      event.previousEventHash,
      _encodeDate(event.occurredAt),
    ]);
  }

  @override
  Future<List<AuditEventRecord>> auditEventsForIncident(
    String incidentId,
  ) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM audit_events
        WHERE incident_id = ?
        ORDER BY occurred_at
      ''',
          variables: [Variable.withString(incidentId)],
        )
        .get();

    return rows.map(_auditEvent).toList(growable: false);
  }

  @override
  Future<String?> latestAuditEventHash() async {
    final row = await database
        .customSelect(
          'SELECT event_hash FROM audit_events ORDER BY rowid DESC LIMIT 1',
        )
        .getSingleOrNull();
    return row?.read<String>('event_hash');
  }

  @override
  Future<void> upsertPeerCheckpoint(PeerCheckpointDraft checkpoint) {
    return database.customStatement(_upsertPeerCheckpointSql, [
      checkpoint.peerId,
      checkpoint.organisationId,
      checkpoint.lastEnvelopeId,
      checkpoint.lastLogicalCounter,
      _encodeDate(checkpoint.lastSeenAt),
      _encodeNullableDate(checkpoint.trustedUntil),
      checkpoint.checkpointJson,
    ]);
  }

  @override
  Future<PeerCheckpointRecord?> peerCheckpoint(String peerId) async {
    final rows = await database
        .customSelect(
          'SELECT * FROM peer_checkpoints WHERE peer_id = ?',
          variables: [Variable.withString(peerId)],
        )
        .get();

    return rows.isEmpty ? null : _peerCheckpoint(rows.single);
  }

  @override
  Future<void> upsertSyncCursor(SyncCursorDraft cursor) {
    return database.customStatement(_upsertSyncCursorSql, [
      cursor.cursorId,
      cursor.scopeType,
      cursor.scopeId,
      cursor.direction,
      cursor.position,
      _encodeDate(cursor.updatedAt),
      cursor.cursorJson,
    ]);
  }

  @override
  Future<SyncCursorRecord?> syncCursor({
    required String scopeType,
    required String scopeId,
    required String direction,
  }) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM sync_cursors
        WHERE scope_type = ? AND scope_id = ? AND direction = ?
      ''',
          variables: [
            Variable.withString(scopeType),
            Variable.withString(scopeId),
            Variable.withString(direction),
          ],
        )
        .get();

    return rows.isEmpty ? null : _syncCursor(rows.single);
  }
}

/// Undoes a transaction.
class _NoRoomException implements Exception {
  const _NoRoomException();
}

/// The place of a priority in the order of messages, as SQL.
const priorityRank = '''
  CASE priority
    WHEN 'critical' THEN 0
    WHEN 'urgent' THEN 1
    WHEN 'normal' THEN 2
    ELSE 3
  END''';

/// True for a message of others about an incident that its own writer cancelled,
/// as SQL. The cancellation itself still has to reach everybody. Somebody else
/// can use the number of an incident too, so only the same key counts.
String _isCancelled(String message, [String when = '']) =>
    '''
  ($message.payload_type != '${PayloadType.incidentCancelled}' AND EXISTS (
    SELECT 1 FROM inbound_messages AS ending
    WHERE ending.audience_id = $message.audience_id
      AND ending.payload_type = '${PayloadType.incidentCancelled}'
      AND ending.signature_key_id = $message.signature_key_id $when
  ))''';

/// The device that wrote a message, as SQL. Its name is in the name of its key.
String writerSql(String message) =>
    '''
  substr($message.signature_key_id, 5,
    instr($message.signature_key_id, '_ed25519_') - 5)''';

/// See [InboxRepository.mustStay].
String mustStaySql(String message) =>
    '''
  (${_isCancelled(message)} OR ${writerSql(message)}
  IN (SELECT device_id FROM trusted_devices WHERE trust_state = 'revoked'))''';

/// Of messages of others. What may not travel on is of no use to anybody else, so
/// it goes first. With the same priority, the news that a report arrived
/// counts less than a report, and then what ends sooner counts less. Nobody can
/// use a message for longer than the three days that it stays here, so a date far
/// in the future gives no better place.
String _leastImportantFirst(String message) =>
    '''
  ${mustStaySql(message)} DESC, $priorityRank DESC, payload_type = '${PayloadType.messageReceipt}' DESC,
  min(expires_at, strftime('%Y-%m-%dT%H:%M:%fZ', received_at, '+3 days')),
  message_id''';

const _insertInboundSql = '''
  INSERT INTO inbound_messages (
    envelope_id, message_id, schema_version, payload_type, priority,
    audience_type, audience_id, hop_limit, payload_hash, signature_key_id,
    encryption_mode, receipt_state, received_at, expires_at, from_peer_id,
    envelope_json, payload_json, bytes, hops_made
  ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15,
    ?16, ?17, length(CAST(?16 AS BLOB)) + length(CAST(?17 AS BLOB)),
    coalesce(json_extract(?16, '\$.hopsMade'), 0))
  ON CONFLICT DO NOTHING
''';

const _insertOutboundSql = '''
  INSERT INTO outbound_messages (
    envelope_id, message_id, schema_version, payload_type, priority,
    audience_type, audience_id, hop_limit, payload_hash, signature_key_id,
    encryption_mode, receipt_state, queued_at, expires_at, next_attempt_at,
    attempt_count, envelope_json, payload_json, incident_id, logical_counter
  ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  ON CONFLICT(envelope_id) DO NOTHING
''';

const _insertIncidentRevisionSql = '''
  INSERT INTO incident_revisions (
    revision_id, incident_id, parent_revision_id, revision_number,
    organisation_id, actor_id, payload_hash, revision_json, created_at
  ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
''';

const _insertAuditEventSql = '''
  INSERT INTO audit_events (
    event_id, event_type, actor_id, actor_role, organisation_id, incident_id,
    event_json, event_hash, previous_event_hash, occurred_at
  ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
''';

const _upsertPeerCheckpointSql = '''
  INSERT INTO peer_checkpoints (
    peer_id, organisation_id, last_envelope_id, last_logical_counter,
    last_seen_at, trusted_until, checkpoint_json
  ) VALUES (?, ?, ?, ?, ?, ?, ?)
  ON CONFLICT(peer_id) DO UPDATE SET
    organisation_id = excluded.organisation_id,
    last_envelope_id = excluded.last_envelope_id,
    last_logical_counter = excluded.last_logical_counter,
    last_seen_at = excluded.last_seen_at,
    trusted_until = excluded.trusted_until,
    checkpoint_json = excluded.checkpoint_json
''';

const _upsertSyncCursorSql = '''
  INSERT INTO sync_cursors (
    cursor_id, scope_type, scope_id, direction, position, updated_at, cursor_json
  ) VALUES (?, ?, ?, ?, ?, ?, ?)
  ON CONFLICT(scope_type, scope_id, direction) DO UPDATE SET
    cursor_id = excluded.cursor_id,
    position = excluded.position,
    updated_at = excluded.updated_at,
    cursor_json = excluded.cursor_json
''';

List<Object?> _inboundValues(StoredMessageDraft message, DateTime receivedAt) {
  return [
    ..._messagePrefixValues(message),
    message.receiptState,
    _encodeDate(receivedAt),
    _encodeDate(message.expiresAt),
    message.fromPeerId,
    message.envelopeJson,
    message.payloadJson,
  ];
}

List<Object?> _outboundValues(StoredMessageDraft message, DateTime queuedAt) {
  return [
    ..._messagePrefixValues(message),
    message.receiptState,
    _encodeDate(queuedAt),
    _encodeDate(message.expiresAt),
    _encodeNullableDate(message.nextAttemptAt),
    message.attemptCount,
    message.envelopeJson,
    message.payloadJson,
    message.incidentId,
    message.logicalCounter,
  ];
}

List<Object?> _messagePrefixValues(StoredMessageDraft message) {
  return [
    message.envelopeId,
    message.messageId,
    message.schemaVersion,
    message.payloadType,
    message.priority,
    message.audienceType,
    message.audienceId,
    message.hopLimit,
    message.payloadHash,
    message.signatureKeyId,
    message.encryptionMode,
  ];
}

StoredMessage _storedInbound(QueryRow row) {
  return StoredMessage(
    envelopeId: row.read<String>('envelope_id'),
    messageId: row.read<String>('message_id'),
    schemaVersion: row.read<String>('schema_version'),
    payloadType: row.read<String>('payload_type'),
    priority: row.read<String>('priority'),
    audienceType: row.read<String>('audience_type'),
    audienceId: row.readNullable<String>('audience_id'),
    hopLimit: row.read<int>('hop_limit'),
    payloadHash: row.read<String>('payload_hash'),
    signatureKeyId: row.read<String>('signature_key_id'),
    encryptionMode: row.read<String>('encryption_mode'),
    receiptState: row.read<String>('receipt_state'),
    createdAt: _decodeDate(row.read<String>('received_at')),
    expiresAt: _decodeDate(row.read<String>('expires_at')),
    envelopeJson: row.read<String>('envelope_json'),
    payloadJson: row.read<String>('payload_json'),
    peerId: row.readNullable<String>('from_peer_id'),
  );
}

StoredMessage _storedOutbound(QueryRow row) {
  return StoredMessage(
    envelopeId: row.read<String>('envelope_id'),
    messageId: row.read<String>('message_id'),
    schemaVersion: row.read<String>('schema_version'),
    payloadType: row.read<String>('payload_type'),
    priority: row.read<String>('priority'),
    audienceType: row.read<String>('audience_type'),
    audienceId: row.readNullable<String>('audience_id'),
    hopLimit: row.read<int>('hop_limit'),
    payloadHash: row.read<String>('payload_hash'),
    signatureKeyId: row.read<String>('signature_key_id'),
    encryptionMode: row.read<String>('encryption_mode'),
    receiptState: row.read<String>('receipt_state'),
    createdAt: _decodeDate(row.read<String>('queued_at')),
    expiresAt: _decodeDate(row.read<String>('expires_at')),
    envelopeJson: row.read<String>('envelope_json'),
    payloadJson: row.read<String>('payload_json'),
    nextAttemptAt: _decodeNullableDate(
      row.readNullable<String>('next_attempt_at'),
    ),
    attemptCount: row.read<int>('attempt_count'),
    incidentId: row.readNullable<String>('incident_id'),
    stateChangedAt: _decodeNullableDate(
      row.readNullable<String>('state_changed_at'),
    ),
    stateReason: row.readNullable<String>('state_reason'),
    sealedEnvelopeJson: row.readNullable<String>('sealed_envelope_json'),
    sealedPayloadJson: row.readNullable<String>('sealed_payload_json'),
  );
}

StoredReceipt _storedReceipt(QueryRow row) {
  return StoredReceipt(
    envelopeId: row.read<String>('envelope_id'),
    messageId: row.read<String>('message_id'),
    incidentId: row.readNullable<String>('incident_id'),
    state: ReceiptState.values.byName(row.read<String>('state')),
    reason: row.readNullable<String>('reason'),
    signerId: row.read<String>('signer_id'),
    signedAt: _decodeDate(row.read<String>('signed_at')),
    receivedAt: _decodeDate(row.read<String>('received_at')),
    envelopeJson: row.read<String>('envelope_json'),
    payloadJson: row.read<String>('payload_json'),
  );
}

IncidentRevisionRecord _incidentRevision(QueryRow row) {
  return IncidentRevisionRecord(
    revisionId: row.read<String>('revision_id'),
    incidentId: row.read<String>('incident_id'),
    parentRevisionId: row.readNullable<String>('parent_revision_id'),
    revisionNumber: row.read<int>('revision_number'),
    organisationId: row.readNullable<String>('organisation_id'),
    actorId: row.read<String>('actor_id'),
    payloadHash: row.read<String>('payload_hash'),
    revisionJson: row.read<String>('revision_json'),
    createdAt: _decodeDate(row.read<String>('created_at')),
  );
}

AuditEventRecord _auditEvent(QueryRow row) {
  return AuditEventRecord(
    eventId: row.read<String>('event_id'),
    eventType: row.read<String>('event_type'),
    actorId: row.read<String>('actor_id'),
    actorRole: row.read<String>('actor_role'),
    organisationId: row.readNullable<String>('organisation_id'),
    incidentId: row.readNullable<String>('incident_id'),
    eventJson: row.read<String>('event_json'),
    eventHash: row.read<String>('event_hash'),
    previousEventHash: row.readNullable<String>('previous_event_hash'),
    occurredAt: _decodeDate(row.read<String>('occurred_at')),
  );
}

PeerCheckpointRecord _peerCheckpoint(QueryRow row) {
  return PeerCheckpointRecord(
    peerId: row.read<String>('peer_id'),
    organisationId: row.readNullable<String>('organisation_id'),
    lastEnvelopeId: row.readNullable<String>('last_envelope_id'),
    lastLogicalCounter: row.read<int>('last_logical_counter'),
    lastSeenAt: _decodeDate(row.read<String>('last_seen_at')),
    trustedUntil: _decodeNullableDate(
      row.readNullable<String>('trusted_until'),
    ),
    checkpointJson: row.read<String>('checkpoint_json'),
  );
}

SyncCursorRecord _syncCursor(QueryRow row) {
  return SyncCursorRecord(
    cursorId: row.read<String>('cursor_id'),
    scopeType: row.read<String>('scope_type'),
    scopeId: row.read<String>('scope_id'),
    direction: row.read<String>('direction'),
    position: row.read<String>('position'),
    updatedAt: _decodeDate(row.read<String>('updated_at')),
    cursorJson: row.read<String>('cursor_json'),
  );
}

String _encodeDate(DateTime dateTime) => dateTime.toUtc().toIso8601String();

String? _encodeNullableDate(DateTime? dateTime) {
  return dateTime == null ? null : _encodeDate(dateTime);
}

DateTime _decodeDate(String value) => DateTime.parse(value).toUtc();

DateTime? _decodeNullableDate(String? value) {
  return value == null ? null : _decodeDate(value);
}
