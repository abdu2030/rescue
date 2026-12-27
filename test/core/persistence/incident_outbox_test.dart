import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/persistence/unsigned_incidents.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';

import '../../support/memory_secure_store.dart';

void main() {
  late RescueMeshDatabase database;
  late DriftRescueMeshLocalStore store;
  late DeviceEnvelopeSigner signer;
  late IncidentOutbox outbox;
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2026, 8, 7, 12);
    database = RescueMeshDatabase.memory();
    store = DriftRescueMeshLocalStore(database);
    signer = DeviceEnvelopeSigner(
      SecureStorageDeviceIdentityRepository(store: MemorySecureStore()),
    );
    outbox = IncidentOutbox(
      store: store,
      signer: signer,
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

  group('an SOS that is stored first', () {
    const wait = Duration(seconds: 10);
    Future<UnsignedIncident> storeSos() => outbox.storeUnsigned(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: const {'language': 'am'},
      holdFor: wait,
    );

    test('is signed with what became known later', () async {
      final stored = await storeSos();
      expect(await count('unsigned_incidents'), 1);

      now = now.add(const Duration(seconds: 3));
      await outbox.queueStored(stored, moreDetails: {'batteryPercent': 37});
      expect(await count('unsigned_incidents'), 0);
      // The time to cancel begins when the person can see it.
      now = now.add(wait - const Duration(seconds: 1));
      expect(await store.dueOutbound(now), isEmpty);
      now = now.add(const Duration(seconds: 1));
      final message = (await store.dueOutbound(now)).single;
      expect(message.payloadJson, contains('"batteryPercent":37'));
      expect(message.incidentId, stored.incidentId);
      final envelope = MessageEnvelope.fromJson(
        jsonDecode(message.envelopeJson) as Map<String, Object?>,
      );
      expect(envelope.content['createdAt'], '2026-08-07T12:00:00.000Z');
    });

    test('is queued once, even when it is tried twice', () async {
      final stored = await storeSos();
      await Future.wait([
        outbox.queueEarlier([stored]),
        outbox.queueEarlier([stored]),
      ]);
      expect(await count('outbound_messages'), 1);
      expect(await count('incident_revisions'), 1);
      expect(await count('unsigned_incidents'), 0);
    });

    test('is gone when the person was told that it failed', () async {
      final stored = await storeSos();
      final broken = IncidentOutbox(
        store: store,
        signer: DeviceEnvelopeSigner(_BrokenIdentities()),
        isExercise: true,
        clock: () => now,
      );
      await expectLater(broken.queueStored(stored), throwsStateError);
      expect(await count('unsigned_incidents'), 0);
    });

    test('stays a practice SOS in a later version', () async {
      final stored = await storeSos();
      final production = IncidentOutbox(
        store: store,
        signer: signer,
        isExercise: false,
        clock: () => now,
      );
      await production.queueEarlier(await production.unsigned());
      final message = (await store.messagesForIncident(
        stored.incidentId,
      )).single;
      expect(message.envelopeJson, contains('"exercise":true'));
    });
  });

  group('waiting time', () {
    const wait = Duration(seconds: 10);

    test('holds the message back and then ends by itself', () async {
      final queued = await queue(holdFor: wait);
      expect(queued.waitsFor, wait);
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

    test('holds back what was added meanwhile, for the same time', () async {
      final queued = await queue(holdFor: wait);
      now = now.add(const Duration(seconds: 4));
      await outbox.correct(queued.incidentId, changes: const {'x': 1});

      now = now.add(const Duration(milliseconds: 5900));
      expect(await store.dueOutbound(now), isEmpty);
      now = now.add(const Duration(milliseconds: 100));
      expect(
        (await store.dueOutbound(now)).map((message) => message.payloadType),
        [PayloadType.sosCreated, PayloadType.incidentCorrected],
      );

      now = now.add(const Duration(minutes: 1));
      await outbox.correct(queued.incidentId, changes: const {'x': 2});
      expect(await store.dueOutbound(now), hasLength(3));
    });

    test('holds nothing back for days after the clock was set back', () async {
      final queued = await queue(holdFor: wait);
      now = now.subtract(const Duration(days: 2));
      await outbox.correct(queued.incidentId, changes: const {'x': 1});
      expect(
        (await store.dueOutbound(now)).map((message) => message.payloadType),
        unorderedEquals([
          PayloadType.sosCreated,
          PayloadType.incidentCorrected,
        ]),
      );
    });

    test('ends early for additions too, and a cancel removes them', () async {
      final queued = await queue(holdFor: wait);
      await outbox.correct(queued.incidentId, changes: const {'x': 1});
      expect(await outbox.release(queued.incidentId), isTrue);
      expect(await store.dueOutbound(now), hasLength(2));

      expect(await outbox.withdraw(queued.incidentId), isTrue);
      expect(await count('outbound_messages'), 0);
      expect(await count('incident_revisions'), 0);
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

    for (final (name, attempt) in <(String, Future<void> Function(String))>[
      ('an attempt began', (id) => store.recordAttempt(id)),
      (
        // It may still have reached the other phone.
        'an attempt failed',
        (id) => store.markFailed(id, reason: .connectionLost, now: now),
      ),
    ]) {
      test('keeps a report after $name', () async {
        final queued = await queue();
        final message = (await store.dueOutbound(now)).single;
        await attempt(message.envelopeId);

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

  group('changes after saving', () {
    Future<List<Map<String, Object?>>> payloads(String incidentId) async => [
      for (final revision in await store.revisionsForIncident(incidentId))
        (jsonDecode(revision.revisionJson) as Map<String, Object?>)['payload']!
            as Map<String, Object?>,
    ];

    test('a correction is a signed revision next to the first one', () async {
      final queued = await queue();
      final before = await store.revisionsForIncident(queued.incidentId);

      now = now.add(const Duration(minutes: 5));
      await outbox.correct(
        queued.incidentId,
        changes: const {'peopleAffected': 5},
      );

      final [first, second] = await store.revisionsForIncident(
        queued.incidentId,
      );
      expect(first.revisionJson, before.single.revisionJson);
      expect(second.parentRevisionId, first.revisionId);
      expect((await payloads(queued.incidentId)).last, {
        'changes': {'peopleAffected': 5},
        'incidentId': queued.incidentId,
        'revisionId': second.revisionId,
        'parentRevisionId': first.revisionId,
        'revisionNumber': 2,
        'reporterScope': 'guest',
      });

      final [report, correction] = await store.dueOutbound(now);
      expect(report.payloadType, PayloadType.sosCreated);
      expect(correction.payloadType, PayloadType.incidentCorrected);
      expect(correction.priority, 'critical');
      final envelope = MessageEnvelope.fromJson(
        jsonDecode(correction.envelopeJson) as Map<String, Object?>,
      );
      expect(await hasValidSignature(envelope), isTrue);
      expect(envelope.isExercise, isTrue);
    });

    test('a correction that was not passed on can still be removed', () async {
      final queued = await queue();
      await outbox.correct(queued.incidentId, changes: const {'x': 1});

      expect(await outbox.withdraw(queued.incidentId), isTrue);
      expect(await count('outbound_messages'), 0);
      expect(await count('incident_revisions'), 0);
    });

    test('a cancellation stops the report and keeps the history', () async {
      final queued = await queue();
      await store.recordAttempt(
        (await store.dueOutbound(now)).single.envelopeId,
      );
      await outbox.correct(queued.incidentId, changes: const {'x': 1});

      await outbox.cancel(
        queued.incidentId,
        reason: CancellationReason.noLongerNeeded,
      );

      final due = (await store.dueOutbound(now)).single;
      expect(due.payloadType, PayloadType.incidentCancelled);
      expect(due.priority, 'critical');
      expect(await payloads(queued.incidentId), hasLength(3));
      expect((await payloads(queued.incidentId)).last, {
        'reason': 'noLongerNeeded',
        'incidentId': queued.incidentId,
        'revisionId': startsWith('rev_'),
        'parentRevisionId': startsWith('rev_'),
        'revisionNumber': 3,
        'reporterScope': 'guest',
      });
      expect(
        [
          for (final event in await store.auditEventsForIncident(
            queued.incidentId,
          ))
            event.eventType,
        ],
        ['incident.queued', 'incident.corrected', 'incident.cancelled'],
      );
      await expectLater(
        database.customStatement('DELETE FROM incident_revisions'),
        throwsA(anything),
      );
    });

    test('nothing follows a cancellation', () async {
      final queued = await queue();
      Future<void> cancel() =>
          outbox.cancel(queued.incidentId, reason: CancellationReason.mistake);
      await cancel();

      await expectLater(cancel(), throwsStateError);
      await expectLater(
        outbox.correct(queued.incidentId, changes: const {'x': 1}),
        throwsStateError,
      );
      expect(await outbox.withdraw(queued.incidentId), isFalse);
      expect(await store.revisionsForIncident(queued.incidentId), hasLength(2));
    });

    test('two changes at the same moment can not share a number', () async {
      final queued = await queue();
      final results = await Future.wait([
        for (var i = 0; i < 2; i++)
          outbox
              .correct(queued.incidentId, changes: {'x': i})
              .then((_) => true, onError: (_) => false),
      ]);

      final revisions = await store.revisionsForIncident(queued.incidentId);
      expect(
        revisions.map((revision) => revision.revisionNumber),
        List.generate(revisions.length, (i) => i + 1),
      );
      expect(
        revisions,
        hasLength(1 + results.where((isStored) => isStored).length),
      );
      expect(await count('outbound_messages'), revisions.length);
    });

    test('only reports of this phone can be changed', () async {
      await expectLater(
        outbox.correct('inc_other', changes: const {'x': 1}),
        throwsStateError,
      );
      await expectLater(
        outbox.correct('inc_other', changes: const {}),
        throwsArgumentError,
      );
    });
  });
}

class _BrokenIdentities implements DeviceIdentityRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('no key');
}
