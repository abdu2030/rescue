import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import '../../support/memory_device_identities.dart';

void main() {
  late RescueMeshDatabase database;
  late DriftRescueMeshLocalStore store;
  late StoredMessageStock stock;
  late DateTime now;

  setUp(() {
    database = RescueMeshDatabase.memory();
    store = DriftRescueMeshLocalStore(database);
    now = DateTime.utc(2026, 12, 28, 12);
    stock = StoredMessageStock(database, clock: () => now);
  });
  tearDown(() => database.close());

  StoredMessageDraft message(
    String id, {
    String priority = 'normal',
    String encryption = 'xchacha20-poly1305',
    int hopLimit = 7,
    int hopsMade = 0,
    String payload = '{}',
    Duration lives = const Duration(hours: 1),
    DateTime? waitsUntil,
  }) => StoredMessageDraft(
    envelopeId: 'env $id',
    messageId: id,
    schemaVersion: envelopeSchemaVersion,
    payloadType: PayloadType.sosCreated,
    priority: priority,
    audienceType: 'incident',
    hopLimit: hopLimit,
    payloadHash: 'hash',
    signatureKeyId: 'key',
    encryptionMode: encryption,
    receiptState: 'queued',
    expiresAt: now.add(lives),
    envelopeJson: '{"hopsMade":$hopsMade}',
    payloadJson: payload,
    nextAttemptAt: waitsUntil,
  );

  Future<void> write(StoredMessageDraft message) =>
      store.enqueueOutbound(message, now);

  Future<void> carry(StoredMessageDraft message) =>
      store.saveInbound(message, now);

  /// The messages that may leave now.
  Future<List<String>> leaving() async => [
    for (final item in await stock.load())
      if (!(item.leavesAt?.isAfter(now) ?? true)) item.messageId,
  ];

  test('own and other messages, the most important first', () async {
    await write(message('low', priority: 'low'));
    await carry(message('critical', priority: 'critical'));
    await write(message('later', priority: 'urgent'));
    await carry(
      message('sooner', priority: 'urgent', lives: const Duration(minutes: 30)),
    );
    await carry(message('alert', encryption: 'none'));
    expect(await leaving(), ['critical', 'sooner', 'later', 'alert', 'low']);
  });

  test('knows what must stay, and that it is here', () async {
    await write(message('unsealed', encryption: 'unsealed'));
    await carry(message('unsealed of others', encryption: 'unsealed'));
    await write(message('too old', lives: Duration.zero));
    await carry(message('too old of others', lives: Duration.zero));
    await write(message('no hops', hopLimit: 0));
    await carry(message('last hop', hopLimit: 3, hopsMade: 3));
    await carry(message('one more hop', hopLimit: 3, hopsMade: 2));
    expect(await leaving(), ['one more hop']);
    expect(await stock.load(), hasLength(7));
  });

  test('a report of this version never leaves the phone', () async {
    final outbox = IncidentOutbox(
      store: store,
      signer: DeviceEnvelopeSigner(MemoryDeviceIdentities()),
      isExercise: false,
      clock: () => now,
    );
    await outbox.queue(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: const {'location': 'unknown'},
    );
    final [item] = await stock.load();
    expect(item.payloadType, PayloadType.sosCreated);
    expect(item.leavesAt, isNull);
    expect(stock.takes, isEmpty);
  });

  test('a message waits for its time', () async {
    final time = now.add(const Duration(seconds: 10));
    await write(message('sos', waitsUntil: time));
    expect((await stock.load()).single.leavesAt, time);
    now = time;
    expect(await leaving(), ['sos']);

    // Somebody set the clock back. Its waiting time has no meaning then.
    now = now.subtract(const Duration(days: 1));
    expect(await leaving(), ['sos']);
  });

  test('carries a message on until a coordinator has it', () async {
    await write(message('sos'));
    await store.recordAttempt('env sos');
    await store.markFailed(
      'env sos',
      reason: PassOnFailure.connectionLost,
      now: now,
    );
    expect(await leaving(), ['sos']);
    for (final (state, stillTravels) in [
      ('relayed', true),
      ('uploaded', true),
      ('received', false),
      ('acknowledged', false),
      ('verified', false),
      ('rejected', false),
      ('cancelled', false),
    ]) {
      if (state != 'cancelled') {
        await database.customStatement('''
          INSERT INTO message_receipts VALUES
            ('$state', 'sos', NULL, '$state', NULL, 's', '', '', '', '')
        ''');
      }
      await database.customStatement(
        "UPDATE outbound_messages SET receipt_state = '$state'",
      );
      expect(await leaving(), [if (stillTravels) 'sos'], reason: state);
    }
  });

  test('counts bytes, not letters', () async {
    await write(message('sos', payload: '{"d":"እርዳታ"}'));
    final item = (await stock.load()).single;
    expect(item.bytes, '{"hopsMade":0}'.length + '{"d":""}'.length + 4 * 3);
  });

  test('tells when a message comes', () async {
    var changes = 0;
    final listening = stock.changes.listen((_) => changes++);
    await write(message('own'));
    await pumpEventQueue();
    expect(changes, 1);
    await carry(message('other'));
    await pumpEventQueue();
    expect(changes, 2);
    await listening.cancel();
  });
}
