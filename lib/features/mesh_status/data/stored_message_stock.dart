import 'package:drift/drift.dart';

import '../../../core/persistence/local_database.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../domain/message_stock.dart';

/// Knows which messages are in the encrypted storage of this phone, and which
/// of them may leave it.
class StoredMessageStock implements MessageStock {
  const StoredMessageStock(this._database, {this.clock = DateTime.now});

  final RescueMeshDatabase _database;
  final DateTime Function() clock;

  /// Nothing yet: this version cannot store what other phones hand over.
  @override
  Set<String> get takes => const {};

  /// Once a coordinator has it, other phones need not carry it any more. That
  /// a phone uploaded it is only the word of that phone.
  static const _stillTravels = {
    ReceiptState.queued,
    ReceiptState.failed,
    ReceiptState.relayed,
    ReceiptState.uploaded,
  };

  @override
  Future<List<StockItem>> load() async {
    final now = clock().toUtc().toIso8601String();
    final states = _stillTravels.map((state) => "'${state.name}'").join(', ');
    // An unsealed message can be read by everybody, so it stays here. A message
    // from the future means that the clock was set back. Its waiting time has
    // no meaning then.
    final rows = await _database
        .customSelect(
          '''
          SELECT * FROM (
            SELECT signature_key_id, message_id, payload_type, schema_version,
              priority, expires_at, logical_counter AS place, envelope_id,
              $_bytes AS bytes,
              CASE
                WHEN encryption_mode = ?2 OR expires_at <= ?1 OR hop_limit < 1
                  OR receipt_state NOT IN ($states) THEN NULL
                WHEN next_attempt_at IS NULL OR queued_at > ?1 THEN ?1
                ELSE next_attempt_at
              END AS leaves_at
            FROM outbound_messages
            UNION ALL
            SELECT signature_key_id, message_id, payload_type, schema_version,
              priority, expires_at, 0, envelope_id, $_bytes,
              CASE
                WHEN encryption_mode = ?2 OR expires_at <= ?1
                  OR json_extract(envelope_json, '\$.hopsMade') >= hop_limit
                  THEN NULL
                ELSE ?1
              END
            FROM inbound_messages
          )
          ORDER BY
            CASE priority
              WHEN 'critical' THEN 0
              WHEN 'urgent' THEN 1
              WHEN 'normal' THEN 2
              ELSE 3
            END,
            expires_at, place, envelope_id
          ''',
          variables: [
            Variable.withString(now),
            Variable.withString('${unsealedEncryption['mode']}'),
          ],
        )
        .get();
    return [
      for (final row in rows)
        StockItem(
          keyId: row.read<String>('signature_key_id'),
          messageId: row.read<String>('message_id'),
          payloadType: row.read<String>('payload_type'),
          schemaVersion: row.read<String>('schema_version'),
          bytes: row.read<int>('bytes'),
          leavesAt: switch (row.readNullable<String>('leaves_at')) {
            final time? => DateTime.parse(time),
            null => null,
          },
        ),
    ];
  }

  static const _bytes =
      'length(CAST(envelope_json AS BLOB)) + length(CAST(payload_json AS BLOB))';

  @override
  Stream<void> get changes => _database.tableUpdates(
    TableUpdateQuery.allOf([
      TableUpdateQuery.onTableName('outbound_messages'),
      TableUpdateQuery.onTableName('inbound_messages'),
    ]),
  );
}
