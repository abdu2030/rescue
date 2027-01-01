import '../../../core/persistence/local_database.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/device_identity.dart';
import '../domain/known_phones.dart';

/// Keeps the known devices in the encrypted storage of this phone.
class StoredKnownPhones implements KnownPhones {
  const StoredKnownPhones(this._database, {this.clock = DateTime.now});

  final RescueMeshDatabase _database;
  final DateTime Function() clock;

  @override
  Future<List<KnownPhone>> load() async {
    final rows = await _database
        .customSelect('SELECT * FROM trusted_devices ORDER BY seen_at DESC')
        .get();
    return [
      for (final row in rows)
        KnownPhone(
          deviceId: row.read<String>('device_id'),
          trust: PhoneTrust.values.byName(row.read<String>('trust_state')),
          decidedAt: DateTime.parse(row.read<String>('decided_at')),
          seenAt: DateTime.parse(row.read<String>('seen_at')),
        ),
    ];
  }

  @override
  Future<Set<String>> loadWithdrawn() async {
    final rows = await _database
        .customSelect(
          'SELECT substr(subject, 8) AS id FROM public_records '
          "WHERE payload_type = '${PayloadType.deviceRevoked}'",
        )
        .get();
    return {for (final row in rows) row.read<String>('id')};
  }

  @override
  Future<void> decide(DeviceIdentity device, PhoneTrust trust) =>
      _database.customStatement(
        '''
          INSERT INTO trusted_devices
            (device_id, public_key, trust_state, decided_at, seen_at)
          VALUES (?1, ?2, ?3, ?4, ?4)
          ON CONFLICT (device_id) DO UPDATE SET
            trust_state = excluded.trust_state,
            decided_at = excluded.decided_at,
            seen_at = excluded.seen_at
        ''',
        [device.deviceId, device.publicKey, trust.name, _now()],
      );

  @override
  Future<void> see(String deviceId) => _database.customStatement(
    'UPDATE trusted_devices SET seen_at = ? WHERE device_id = ?',
    [_now(), deviceId],
  );

  @override
  Future<void> forget(String deviceId) => _database.customStatement(
    'DELETE FROM trusted_devices WHERE device_id = ?',
    [deviceId],
  );

  @override
  Future<void> countRefusal(Refusal reason) => _database.customStatement(
    '''
      INSERT INTO refused_sessions (reason, times, last_at) VALUES (?1, 1, ?2)
      ON CONFLICT (reason) DO UPDATE SET times = times + 1, last_at = ?2
    ''',
    [reason.name, _now()],
  );

  String _now() => clock().toUtc().toIso8601String();
}
