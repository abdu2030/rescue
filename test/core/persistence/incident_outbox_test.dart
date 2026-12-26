import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';

import '../../support/memory_secure_store.dart';

void main() {
  late RescueMeshDatabase database;
  late DriftRescueMeshLocalStore store;
  late IncidentOutbox outbox;
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2026, 8, 7, 12);
    database = RescueMeshDatabase.memory();
    store = DriftRescueMeshLocalStore(database);
    outbox = IncidentOutbox(
      store: store,
      signer: DeviceEnvelopeSigner(
        SecureStorageDeviceIdentityRepository(store: MemorySecureStore()),
      ),
      isExercise: true,
      clock: () => now,
    );
  });
  tearDown(() => database.close());

  Future<QueuedIncident> queue({
    Duration holdFor = Duration.zero,
    Future<void> Function(String incidentId, DateTime now)? alsoStore,
  }) => outbox.queue(
    payloadType: PayloadType.sosCreated,
    priority: MessagePriority.critical,
    details: const {'language': 'am'},
    holdFor: holdFor,
    alsoStore: alsoStore,
  );

  Future<int> count(String table) async {
    final row = await database
        .customSelect('SELECT count(*) AS n FROM $table')
        .getSingle();
    return row.read<int>('n');
  }

  test('stores a revision whose signature anyone can check', () async {
    final queued = await queue();

    final message = (await store.dueOutbound(now)).single;
    final payload = jsonDecode(message.payloadJson) as Map<String, Object?>;
    final envelope = MessageEnvelope.fromJson(
      jsonDecode(message.envelopeJson) as Map<String, Object?>,
    );
    expect(await hasValidSignature(envelope), isTrue);
    expect(envelope.matchesPayload(payload), isTrue);
    expect(payload, {
      'language': 'am',
      'incidentId': queued.incidentId,
      'revisionId': startsWith('rev_'),
      'revisionNumber': 1,
      'reporterScope': 'guest',
    });
    expect(envelope.content['exercise'], isTrue);
    expect(envelope.content['trustLevel'], 0);
    expect(message.incidentId, queued.incidentId);

    // The history proves itself, also after the outbox entry is gone.
    final revision = (await store.revisionsForIncident(
      queued.incidentId,
    )).single;
    expect(jsonDecode(revision.revisionJson), {
      'envelope': envelope.toJson(),
      'payload': payload,
    });
  });

  test('stays readable, so it can not be handed to another phone', () async {
    await queue();

    final message = (await store.dueOutbound(now)).single;
    final envelope = MessageEnvelope.fromJson(
      jsonDecode(message.envelopeJson) as Map<String, Object?>,
    );
    expect(message.encryptionMode, 'unsealed');
    expect(envelope.canBePassedOn(now), isFalse);
  });

  test('numbers messages and chains the audit events', () async {
    final first = await queue();
    final second = await queue();

    final counters = [
      for (final message in await store.dueOutbound(now))
        (jsonDecode(message.envelopeJson) as Map)['logicalClock']['counter'],
    ];
    expect(counters, [1, 2]);

    final a = (await store.auditEventsForIncident(first.incidentId)).single;
    final b = (await store.auditEventsForIncident(second.incidentId)).single;
    expect(a.eventType, 'incident.queued');
    expect(a.previousEventHash, isNull);
    expect(b.previousEventHash, a.eventHash);
  });

  test('stores everything or nothing', () async {
    await expectLater(
      queue(alsoStore: (_, _) async => throw StateError('draft is gone')),
      throwsStateError,
    );

    for (final table in [
      'incident_revisions',
      'outbound_messages',
      'audit_events',
    ]) {
      expect(await count(table), 0, reason: table);
    }
  });

  group('waiting time', () {
    const wait = Duration(seconds: 10);

    test('holds the message back and then ends by itself', () async {
      final queued = await queue(holdFor: wait);
      expect(queued.passOnFrom, now.add(wait));
      expect(await store.dueOutbound(now), isEmpty);

      now = now.add(wait);
      expect(await store.dueOutbound(now), hasLength(1));
    });

    test('can be ended early', () async {
      final queued = await queue(holdFor: wait);

      expect(await outbox.release(queued.incidentId), isTrue);
      expect(await store.dueOutbound(now), hasLength(1));
      expect(await outbox.release('inc_unknown'), isFalse);
    });
  });

  group('cancelling', () {
    test('removes the report but keeps that it happened', () async {
      final queued = await queue();
      final other = await queue();

      expect(await outbox.withdraw(queued.incidentId), isTrue);

      expect(await store.revisionsForIncident(queued.incidentId), isEmpty);
      expect(
        (await store.dueOutbound(now)).single.incidentId,
        other.incidentId,
      );
      final events = await store.auditEventsForIncident(queued.incidentId);
      expect(events.map((event) => event.eventType), [
        'incident.queued',
        'incident.withdrawn',
      ]);
      expect(await outbox.withdraw(queued.incidentId), isFalse);
    });

    for (final state in [
      ReceiptState.relayed,
      // A failed attempt may still have reached the other phone.
      ReceiptState.failed,
    ]) {
      test('keeps a report after it was ${state.name}', () async {
        final queued = await queue();
        final message = (await store.dueOutbound(now)).single;
        await store.markOutboundReceipt(
          envelopeId: message.envelopeId,
          receiptState: state,
        );

        expect(await outbox.withdraw(queued.incidentId), isFalse);
        expect(await outbox.release(queued.incidentId), isFalse);
        expect(
          await store.revisionsForIncident(queued.incidentId),
          hasLength(1),
        );
        await expectLater(
          database.customStatement('DELETE FROM incident_revisions'),
          throwsA(anything),
        );
      });
    }
  });
}
