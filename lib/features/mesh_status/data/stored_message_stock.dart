import 'package:drift/drift.dart';

import '../../../core/persistence/local_database.dart';
import '../../../core/persistence/message_inbox.dart';
import '../../../core/persistence/outgoing_messages.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../domain/file_stock.dart';
import '../domain/message_stock.dart';

/// The messages in the encrypted storage of this phone.
class StoredMessageStock implements MessageStock {
  const StoredMessageStock(
    this._database, {
    required MessageInbox inbox,
    required OutgoingMessages outgoing,
    required this.files,
    this.clock = DateTime.now,
  }) : _inbox = inbox,
       _outgoing = outgoing;

  final RescueMeshDatabase _database;
  final MessageInbox _inbox;
  final OutgoingMessages _outgoing;
  @override
  final FileStock files;
  final DateTime Function() clock;

  @override
  Future<Set<String>> takes() => _inbox.takes();

  @override
  Future<List<StockItem>> load() async {
    final now = clock().toUtc().toIso8601String();
    final states = travellingStates
        .map((state) => "'${state.name}'")
        .join(', ');
    final ofPhones = DeliveryReceipt.wordsOfPhones
        .map((state) => "'${state.name}'")
        .join(', ');
    // A message from the future means that the clock was set back. Its waiting
    // time has no meaning then.
    final rows = await _database
        .customSelect(
          '''
          SELECT * FROM (
            SELECT signature_key_id, message_id, payload_type, schema_version,
              priority, expires_at, logical_counter AS place, envelope_id,
              CASE
                WHEN sealed_envelope_json IS NOT NULL THEN
                  ${_bytes('sealed_envelope_json', 'sealed_payload_json')}
                WHEN encryption_mode = ?2 AND payload_type != ?3
                  THEN $_bytesOnceLocked
                ELSE ${_bytes('envelope_json', 'payload_json')}
              END AS bytes,
              CASE
                WHEN expires_at <= ?1 OR hop_limit < 1
                  OR receipt_state NOT IN ($states) THEN NULL
                WHEN encryption_mode = ?2 AND payload_type != ?3
                  AND sealed_envelope_json IS NULL AND NOT ?4 THEN NULL
                WHEN next_attempt_at IS NULL OR queued_at > ?1 THEN ?1
                ELSE next_attempt_at
              END AS leaves_at,
              -- Whoever brought a report has got the receipt already. That for
              -- a file comes later, so another carrier can take it along.
              CASE WHEN payload_type = ?3
                AND json_extract(payload_json, '\$.state') = 'relayed'
                AND NOT EXISTS (
                  SELECT 1 FROM inbound_messages AS about
                  WHERE about.message_id
                      = json_extract(own.payload_json, '\$.messageId')
                    AND about.payload_type = ?5
                )
                THEN audience_id END AS only_for,
              0 AS is_spent
            FROM outbound_messages AS own
            UNION ALL
            SELECT signature_key_id, message_id, payload_type, schema_version,
              priority, expires_at, 0, envelope_id, bytes,
              CASE
                WHEN expires_at <= ?1
                  OR (encryption_mode = ?2 AND payload_type != ?3)
                  OR hops_made >= hop_limit OR ${mustStaySql('message')}
                  THEN NULL
                ELSE ?1
              END,
              CASE WHEN payload_type = ?3
                AND json_extract(payload_json, '\$.state') IN ($ofPhones)
                THEN audience_id END,
              hops_made >= hop_limit AND NOT ${mustStaySql('message')}
            FROM inbound_messages AS message
            UNION ALL
            -- Receipts for reports of this phone. They are at their goal.
            SELECT json_extract(envelope_json, '\$.signature.keyId'),
              json_extract(envelope_json, '\$.messageId'), ?3,
              json_extract(envelope_json, '\$.schemaVersion'), 'low', '', 0,
              envelope_id, ${_bytes('envelope_json', 'payload_json')}, NULL,
              NULL, 0
            FROM message_receipts
          )
          ORDER BY $priorityRank,
            -- A report helps more people than the news that it arrived.
            payload_type = ?3, expires_at, place, envelope_id
          ''',
          variables: [
            Variable.withString(now),
            Variable.withString('${unsealedEncryption['mode']}'),
            Variable.withString(PayloadType.messageReceipt),
            Variable.withBool(_outgoing.canLock),
            Variable.withString(PayloadType.attachmentAdded),
          ],
        )
        .get();
    return [
      for (final row in rows)
        StockItem(
          keyId: row.read<String>('signature_key_id'),
          messageId: row.read<String>('message_id'),
          payloadType: row.read<String>('payload_type'),
          priority: MessagePriority.values.byName(row.read<String>('priority')),
          schemaVersion: row.read<String>('schema_version'),
          bytes: row.read<int>('bytes'),
          leavesAt: switch (row.readNullable<String>('leaves_at')) {
            final time? => DateTime.parse(time),
            null => null,
          },
          onlyFor: row.readNullable<String>('only_for'),
          isSpent: row.read<bool>('is_spent'),
        ),
    ];
  }

  static String _bytes(String envelope, String payload) =>
      'length(CAST($envelope AS BLOB)) + length(CAST($payload AS BLOB))';

  /// At most. Base64 needs 4 bytes for 3, and the rest is the name of the key
  /// and the empty space at the end.
  static const _bytesOnceLocked =
      'length(CAST(envelope_json AS BLOB)) + 512'
      ' + length(CAST(payload_json AS BLOB)) * 4 / 3';

  @override
  Stream<void> get changes => _database.tableUpdates(
    TableUpdateQuery.allOf([
      TableUpdateQuery.onTableName('outbound_messages'),
      TableUpdateQuery.onTableName('inbound_messages'),
    ]),
  );

  @override
  Future<SignedMessage?> give(StockItem item) =>
      _outgoing.give(keyId: item.keyId, messageId: item.messageId);

  @override
  Future<void> wasTaken(
    SignedMessage message, {
    required SignedMessage? receipt,
    required String deviceId,
  }) async {
    final envelope = message.envelope;
    if (envelope.payloadType == PayloadType.messageReceipt) {
      return _inbox.receiptArrived(message, deviceId: deviceId);
    }
    final isProven =
        receipt != null &&
        await _inbox.takeAnswer(receipt, about: envelope, deviceId: deviceId);
    // The receipt for a file comes once all of it is there.
    final comesLater =
        receipt == null && envelope.payloadType == PayloadType.attachmentAdded;
    if (isProven || comesLater) return;
    await _outgoing.failed(
      keyId: envelope.signature.keyId,
      messageId: envelope.messageId,
      reason: PassOnFailure.refusedByPhone,
    );
  }

  @override
  Future<void> wasNotTaken(StockItem item, PassOnFailure reason) => _outgoing
      .failed(keyId: item.keyId, messageId: item.messageId, reason: reason);

  @override
  Future<TakenMessage> take(SignedMessage message) async {
    try {
      return (isHere: true, receipt: await _inbox.take(message));
    } on MessageRefusedException {
      return (isHere: false, receipt: null);
    }
  }

  @override
  Future<void> gotUnreadable() => _inbox.countUnreadable();
}
