import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/storage_counts.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import '../../support/stored_phone.dart';

void main() {
  late RescueMeshDatabase database;
  late DateTime now;
  late StoredKnownPhones phones;

  setUp(() {
    database = RescueMeshDatabase.memory();
    now = DateTime.utc(2026, 12, 28, 11);
    phones = StoredKnownPhones(database, clock: () => now);
  });
  tearDown(() => database.close());

  DeviceIdentity device(int number) => DeviceIdentity.fromPublicKey(
    List.filled(32, number),
    createdAt: DateTime.utc(2026),
  );

  Future<List<(String, PhoneTrust)>> stored() async => [
    for (final phone in await phones.load()) (phone.deviceId, phone.trust),
  ];

  test('keeps a decision, and when the phone was seen', () async {
    await phones.decide(device(1), PhoneTrust.compared);
    now = now.add(const Duration(hours: 1));
    await phones.decide(device(2), PhoneTrust.blocked);
    expect(await stored(), [
      (device(2).deviceId, PhoneTrust.blocked),
      (device(1).deviceId, PhoneTrust.compared),
    ]);

    now = now.add(const Duration(hours: 1));
    await phones.see(device(1).deviceId);
    await phones.see(device(3).deviceId);
    final [first, second] = await phones.load();
    expect(first.deviceId, device(1).deviceId);
    expect(first.decidedAt, DateTime.utc(2026, 12, 28, 11));
    expect(first.seenAt, now);
    expect(second.deviceId, device(2).deviceId);

    await phones.decide(device(1), PhoneTrust.blocked);
    await phones.forget(device(2).deviceId);
    expect(await stored(), [(device(1).deviceId, PhoneTrust.blocked)]);
  });

  test('a person cannot undo that an organisation blocked a phone', () async {
    final blocked = device(1).deviceId;
    await phones.decide(device(1), PhoneTrust.compared);
    expect(await phones.loadWithdrawn(), isEmpty);
    await blockForEverybody(database, blocked);
    await database.customStatement(
      "INSERT INTO public_records VALUES ('settings', 'other', '', 0)",
    );
    expect(await phones.loadWithdrawn(), {blocked});
    await phones.decide(device(1), PhoneTrust.compared);
    await phones.forget(blocked);
    expect(await phones.loadWithdrawn(), {blocked});
  });

  test('counts refusals without the phone', () async {
    for (final reason in Refusal.values) {
      await phones.countRefusal(reason);
    }
    expect(
      (await readStorageCounts(database, now)).refusedSessions.keys,
      unorderedEquals(Refusal.values.map((it) => it.name)),
    );
    await database.customStatement('DELETE FROM refused_sessions');
    for (final reason in [Refusal.silent, Refusal.notProven, Refusal.silent]) {
      await phones.countRefusal(reason);
    }
    expect((await readStorageCounts(database, now)).refusedSessions, {
      'notProven': 1,
      'silent': 2,
    });
    final rows = await database
        .customSelect('SELECT * FROM refused_sessions')
        .get();
    expect(rows.first.data.keys, ['reason', 'times', 'last_at']);
  });
}
