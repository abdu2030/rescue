import 'package:drift/drift.dart';

import '../../../core/persistence/local_database.dart';
import '../../../core/persistence/message_inbox.dart';
import '../../../core/persistence/outgoing_messages.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/delivery_receipt.dart';
import '../../../core/protocol/gateway_batch.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../domain/upload_stock.dart';

/// The reports in the encrypted storage of this phone.
class StoredUploadStock implements UploadStock {
  const StoredUploadStock(
    this._database, {
    required MessageInbox inbox,
    required OutgoingMessages outgoing,
    this.clock = DateTime.now,
  }) : _inbox = inbox,
       _outgoing = outgoing;

  final RescueMeshDatabase _database;
  final MessageInbox _inbox;
  final OutgoingMessages _outgoing;
  final DateTime Function() clock;

  @override
  Future<List<UploadItem>> load() async {
    if (!_outgoing.canLock) return const [];
    final types = _list(GatewayBatch.payloadTypes);
    final states = _list(travellingStates.map((state) => state.name));
    final ofPhones = _list(
      DeliveryReceipt.wordsOfPhones.map((state) => state.name),
    );
    // A copy that used up its way from phone to phone can still be uploaded.
    final rows = await _database
        .customSelect(
          '''
          SELECT * FROM (
            SELECT signature_key_id, message_id, priority, expires_at,
              logical_counter AS place, envelope_id,
              CASE WHEN next_attempt_at IS NULL OR queued_at > ?1 THEN ?1
                ELSE next_attempt_at END AS leaves_at
            FROM outbound_messages
            WHERE payload_type IN ($types) AND receipt_state IN ($states)
              AND expires_at > ?1
            UNION ALL
            SELECT signature_key_id, message_id, priority, expires_at, 0,
              envelope_id, ?1
            FROM inbound_messages AS message
            WHERE payload_type IN ($types) AND expires_at > ?1
              AND NOT ${mustStaySql('message')}
              -- The coordination centre has confirmed it.
              AND NOT EXISTS (
                SELECT 1 FROM inbound_messages AS word
                WHERE word.audience_id = ${writerSql('message')}
                  AND word.payload_type = ?2
                  AND json_extract(word.payload_json, '\$.messageId')
                    = message.message_id
                  AND json_extract(word.payload_json, '\$.state')
                    NOT IN ($ofPhones)
              )
              -- This phone has uploaded it, and had no room for the answer.
              AND NOT EXISTS (
                SELECT 1 FROM outbound_messages AS word
                WHERE word.payload_type = ?2
                  AND word.audience_id = ${writerSql('message')}
                  AND json_extract(word.payload_json, '\$.messageId')
                    = message.message_id
                  AND json_extract(word.payload_json, '\$.state') = ?3
              )
          )
          ORDER BY $priorityRank, expires_at, place, envelope_id
          ''',
          variables: [
            Variable.withString(clock().toUtc().toIso8601String()),
            Variable.withString(PayloadType.messageReceipt),
            Variable.withString(ReceiptState.uploaded.name),
          ],
        )
        .get();
    return [
      for (final row in rows)
        UploadItem(
          keyId: row.read('signature_key_id'),
          messageId: row.read('message_id'),
          priority: MessagePriority.values.byName(row.read('priority')),
          leavesAt: DateTime.parse(row.read('leaves_at')),
        ),
    ];
  }

  static String _list(Iterable<String> names) =>
      names.map((name) => "'$name'").join(', ');

  @override
  Stream<void> get changes => _database.tableUpdates(
    TableUpdateQuery.allOf([
      TableUpdateQuery.onTableName('outbound_messages'),
      TableUpdateQuery.onTableName('inbound_messages'),
    ]),
  );

  @override
  Future<SignedMessage?> give(UploadItem item) =>
      _outgoing.giveToCentre(keyId: item.keyId, messageId: item.messageId);

  @override
  Future<bool> wasReceived(SignedMessage message, SignedMessage receipt) =>
      _inbox.takeAnswerOfCentre(receipt, about: message.envelope);

  @override
  Future<void> wasNotReceived(UploadItem item, PassOnFailure reason) =>
      _outgoing.failed(
        keyId: item.keyId,
        messageId: item.messageId,
        reason: reason,
      );
}
