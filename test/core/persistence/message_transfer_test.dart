import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/message_inbox.dart';
import 'package:rescue/core/persistence/storage_counts.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/sealed_payload.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import '../../support/memory_device_identities.dart';
import '../../support/open_sealed.dart';
import '../../support/stored_phone.dart';

Map<String, Object?> _laterClock(SignedMessage message) => {
  ...message.envelope.content['logicalClock']! as Map<String, Object?>,
  'counter': 2,
};

/// What leaves one phone, and what another one accepts, with the real storage.
void main() {
  late TestCentre centre;
  late DateTime now;
  late StoredPhone author;
  late StoredPhone carrier;
  late StoredPhone third;

  setUp(() async {
    centre = await TestCentre.create();
    now = DateTime.utc(2026, 12, 30, 12);
    StoredPhone phone(int seed) =>
        StoredPhone(seed, centreKey: centre.key, clock: () => now);
    (author, carrier, third) = (phone(1), phone(2), phone(3));
    for (final phone in [author, carrier, third]) {
      addTearDown(phone.close);
    }
  });

  Future<MessageRefusal?> refusalOf(
    SignedMessage message, {
    StoredPhone? by,
  }) async {
    try {
      await (by ?? carrier).inbox.take(message);
      return null;
    } on MessageRefusedException catch (error) {
      return error.reason;
    }
  }

  group('leaving this phone:', () {
    test('a report is locked, and only the centre can read it', () async {
      final id = await author.writeSos(description: 'on the roof');
      final given = (await author.give(id))!;
      expect(given.payload, isA<String>());
      expect(given.envelope.encryptionMode, sealedMode);
      expect(given.envelope.hopsMade, 1);
      expect(await hasValidSignature(given.envelope), isTrue);
      final opened = await centre.open(given);
      expect(opened['description'], 'on the roof');
      expect(opened['incidentId'], id);

      // The own copy stays readable here, and the number stays the same.
      final own = await author.message(id);
      expect(own.payloadJson, contains('on the roof'));
      expect(own.messageId, given.envelope.messageId);
      expect(own.envelopeId, isNot(given.envelope.envelopeId));
      expect(own.attemptCount, 1);
    });

    test('every phone gets the same locked copy', () async {
      final id = await author.writeSos();
      final first = (await author.give(id))!;
      final second = (await author.give(id))!;
      expect(second.payload, first.payload);
      expect(second.envelope.toJson(), first.envelope.toJson());
    });

    test('nothing leaves without the key of a centre', () async {
      final alone = StoredPhone(9, centreKey: null, clock: () => now);
      addTearDown(alone.close);
      final id = await alone.writeSos();
      expect(await alone.give(id), isNull);
      expect((await alone.message(id)).attemptCount, 0);
      expect((await alone.stock.load()).single.leavesAt, isNull);
      // It can still be removed without a trace.
      expect(await alone.outbox.withdraw(id), isTrue);
    });

    test('nothing leaves before its time or after its end', () async {
      final waiting = await author.writeSos(
        holdFor: const Duration(seconds: 10),
      );
      expect(await author.give(waiting), isNull);
      now = now.add(const Duration(seconds: 10));
      expect(await author.give(waiting), isNotNull);

      final cancelled = await author.writeSos();
      await author.outbox.cancel(cancelled, reason: .mistake);
      expect(await author.give(cancelled), isNull);

      now = now.add(const Duration(hours: 72));
      expect(await author.give(waiting), isNull);
    });

    test('the sixth report in a day waits, and an SOS never does', () async {
      final ids = [for (var i = 0; i < 6; i++) await author.writeReport()];
      for (final id in ids.take(5)) {
        expect(await author.give(id), isNotNull);
      }
      expect(await author.give(ids.last), isNull);
      expect(await author.give(await author.writeSos()), isNotNull);
      // A change does not overtake its report.
      await author.outbox.correct(ids.last, changes: {'peopleAffected': 3});
      final waiting = await author.store.messagesForIncident(ids.last);
      expect(
        {for (final it in waiting) it.nextAttemptAt},
        {now.add(const Duration(hours: 24))},
      );
      now = now.add(const Duration(hours: 24));
      expect(await author.give(ids.last), isNotNull);
    });

    test('failing hides no proof', () async {
      final id = await author.writeSos();
      final given = (await author.give(id))!;
      Future<void> fail() => author.outgoing.failed(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
        reason: PassOnFailure.connectionLost,
      );
      await fail();
      expect(await author.stateOf(id), ReceiptState.failed);
      final receipt = (await carrier.inbox.take(given))!;
      await author.inbox.takeAnswer(
        receipt,
        about: given.envelope,
        deviceId: await carrier.deviceId,
      );
      expect(await author.stateOf(id), ReceiptState.relayed);
      await fail();
      expect(await author.stateOf(id), ReceiptState.relayed);
    });
  });

  group('coming from another phone:', () {
    test('a valid report is stored, and the receipt proves it', () async {
      final id = await author.writeSos();
      final given = (await author.give(id))!;
      final receipt = (await carrier.inbox.take(given))!;
      expect(receipt.envelope.senderId, await carrier.deviceId);
      expect(receipt.envelope.addressee, await author.deviceId);
      expect(await hasValidSignature(receipt.envelope), isTrue);
      expect(await carrier.store.inboundCount(), 1);
      expect(await carrier.refusals, isEmpty);

      // From a second phone, the same message gets the same receipt.
      final again = (await carrier.inbox.take(given))!;
      expect(again.envelope.toJson(), receipt.envelope.toJson());
      expect(await carrier.store.inboundCount(), 1);

      // Nobody can find out here where it came from.
      final stored = await carrier.store.inbound(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      expect(stored!.peerId, isNull);
      expect(stored.payloadJson, isNot(contains('roof')));
    });

    test('a changed report is refused, whatever was changed', () async {
      final given = (await author.give(await author.writeSos()))!;
      final json = given.envelope.toJson();
      MessageEnvelope changed(Map<String, Object?> change) =>
          MessageEnvelope.fromJson({...json, ...change});
      final other = (await third.give(await third.writeSos()))!;
      final messages = <SignedMessage>[
        (envelope: given.envelope, payload: other.payload),
        (envelope: changed({'priority': 'low'}), payload: given.payload),
        (envelope: changed({'hopLimit': 32}), payload: given.payload),
        (envelope: changed({'messageId': 'msg_2'}), payload: given.payload),
        (
          envelope: changed({'signature': other.envelope.signature.toJson()}),
          payload: given.payload,
        ),
        (
          envelope: changed({
            'payloadHash': other.envelope.content['payloadHash'],
          }),
          payload: other.payload,
        ),
      ];
      for (final message in messages) {
        expect(await refusalOf(message), MessageRefusal.notValid);
      }
      expect(await carrier.refusals, {'notValid': messages.length});
      expect(await carrier.store.inboundCount(), 0);
      // The real one is still welcome.
      expect(await refusalOf(given), isNull);
    });

    /// Signed correctly by a phone with another version of the app.
    Future<SignedMessage> signed(
      Map<String, Object?> change, {
      Object? payload,
      bool isReadable = false,
      int seed = 7,
    }) async {
      final signer = DeviceEnvelopeSigner(MemoryDeviceIdentities(seed: seed));
      final content = {
        ...EnvelopeContent(
          envelopeId: 'env_7',
          messageId: 'msg_7',
          createdAt: now,
          expiresAt: now.add(const Duration(hours: 72)),
          nodeId: (await signer.identity()).deviceId,
          logicalCounter: 1,
          priority: MessagePriority.critical,
          trustLevel: SenderTrustLevel.guest,
          isExercise: true,
          audience: const {'type': 'incident', 'incidentId': 'inc_7'},
          hopLimit: 7,
          payloadType: PayloadType.sosCreated,
          payloadHash: payloadHashOf(payload ?? const {'a': 1}),
          encryption: unsealedEncryption,
        ).toJson(),
        ...change,
      };
      if (!isReadable) {
        return sealFor(
          centre.key,
          signer: signer,
          content: content,
          payload: const {'a': 1},
        );
      }
      return (
        envelope: await signer.signJson(content),
        payload: payload ?? const {'a': 1},
      );
    }

    /// The same message after a way over so many phones.
    SignedMessage over(SignedMessage message, int phones) => (
      envelope: MessageEnvelope.fromJson({
        ...message.envelope.toJson(),
        'hopsMade': phones,
      }),
      payload: message.payload,
    );

    Future<List<int>> waysOf(SignedMessage message) async => [
      for (final way in await carrier.store.waysOf(
        keyId: message.envelope.signature.keyId,
        messageId: message.envelope.messageId,
      ))
        way.hopsMade,
    ];

    test('a report that comes again is here once, with three ways', () async {
      final message = await signed({});
      final receipts = <Object>{};
      for (final phones in [2, 4, 3, 5]) {
        final receipt = await carrier.inbox.take(over(message, phones));
        receipts.add(canonicalizeJson(receipt!.envelope.toJson()));
        now = now.add(const Duration(minutes: 1));
      }
      expect(receipts, hasLength(1));
      expect(await carrier.store.inboundCount(), 1);
      // The report and its receipt.
      expect(await carrier.stock.load(), hasLength(2));
      expect(await waysOf(message), [2, 4, 3]);
      final counts = await readStorageCounts(carrier.database, now);
      expect((counts.carriedReports, counts.arrivedAgain), (1, 1));
      expect(await carrier.refusals, isEmpty);
    });

    test('the copy that came over the fewest phones stays', () async {
      final message = await signed({});
      final MessageEnvelope(:signature, :messageId) = message.envelope;
      Future<int?> next() async => (await carrier.outgoing.give(
        keyId: signature.keyId,
        messageId: messageId,
      ))?.envelope.hopsMade;
      Future<bool> isSpent() async => (await carrier.stock.load())
          .singleWhere((item) => item.messageId == messageId)
          .isSpent;

      await carrier.inbox.take(over(message, 7));
      expect((await next(), await isSpent()), (null, true));
      await carrier.inbox.take(over(message, 2));
      expect((await next(), await isSpent()), (3, false));
      await carrier.inbox.take(over(message, 6));
      expect((await next(), await isSpent()), (3, false));
    });

    test('a number stands for one thing only', () async {
      final first = await signed({});
      expect(await refusalOf(first), isNull);
      const other = {'messageId': 'msg_8', 'envelopeId': 'env_8'};
      for (final (what, message) in [
        ('other content', await signed({'logicalClock': _laterClock(first)})),
        ('locked once more', await signed({})),
        ('a second beginning', await signed(other)),
        (
          'a report that began as an SOS',
          await signed({...other, 'payloadType': PayloadType.reportCreated}),
        ),
      ]) {
        expect(await refusalOf(message), MessageRefusal.notValid, reason: what);
      }
      expect(await waysOf(first), [0]);
      expect(await carrier.refusals, {'notValid': 4});

      // A correction is no second beginning. And whoever uses the number of an
      // incident of somebody else keeps nobody from being heard.
      for (final (what, message) in [
        (
          'a correction',
          await signed({
            ...other,
            'payloadType': PayloadType.incidentCorrected,
          }),
        ),
        ('another writer', await signed({}, seed: 8)),
      ]) {
        expect(await refusalOf(message), isNull, reason: what);
      }
      expect(await carrier.store.inboundCount(), 3);
    });

    /// The messages that [phone] may hand to a phone that takes everything.
    Future<List<String>> leaving(StoredPhone phone) async => [
      for (final item in await phone.stock.load())
        if (item.leavesAt != null && item.onlyFor == null) item.payloadType,
    ];

    test('a cancelled report goes no further, but its end does', () async {
      final id = await author.writeSos();
      await author.outbox.correct(id, changes: {'peopleAffected': 3});
      final messages = <SignedMessage>[
        for (final message in await author.store.messagesForIncident(id))
          (await author.outgoing.give(
            keyId: message.signatureKeyId,
            messageId: message.messageId,
          ))!,
      ];
      await author.outbox.cancel(id, reason: .noLongerNeeded);
      expect(await leaving(author), [PayloadType.incidentCancelled]);
      final end = (await author.store.messagesForIncident(
        id,
      )).singleWhere((it) => it.payloadType == PayloadType.incidentCancelled);
      messages.add(
        (await author.outgoing.give(
          keyId: end.signatureKeyId,
          messageId: end.messageId,
        ))!,
      );

      // Whatever comes first. Everything stays here as the history, and so that
      // the phone does not ask for it again.
      for (final (phone, order) in [
        (carrier, messages),
        (third, messages.reversed),
      ]) {
        for (final message in order) {
          expect(await refusalOf(message, by: phone), isNull);
        }
        expect(await phone.store.inboundCount(), 3);
        expect(await leaving(phone), [PayloadType.incidentCancelled]);
        final counts = await readStorageCounts(phone.database, now);
        expect((counts.carriedReports, counts.cancelledReports), (0, 1));
      }
      // Also when it was cancelled after the list was made.
      final sos = messages.first.envelope;
      expect(
        await carrier.outgoing.give(
          keyId: sos.signature.keyId,
          messageId: sos.messageId,
        ),
        isNull,
      );
    });

    test('nobody can cancel the report of somebody else', () async {
      expect(await refusalOf(await signed({})), isNull);
      final end = {'payloadType': PayloadType.incidentCancelled};
      expect(await refusalOf(await signed(end, seed: 8)), isNull);
      expect(
        await leaving(carrier),
        unorderedEquals([
          PayloadType.sosCreated,
          PayloadType.incidentCancelled,
        ]),
      );
      final counts = await readStorageCounts(carrier.database, now);
      expect(counts.carriedReports, 1);
    });

    test('a report never outlives its cancellation', () async {
      const hour = Duration(hours: 1);
      await carrier.inbox.take(
        await signed({'payloadType': PayloadType.incidentCancelled}),
      );
      // Its writer had the wrong time, and it came later.
      now = now.add(hour * 10);
      await carrier.inbox.take(
        await signed({'messageId': 'msg_8', 'envelopeId': 'env_8'}),
      );
      expect(await leaving(carrier), [PayloadType.incidentCancelled]);
      now = now.add(hour * 62);
      await carrier.inbox.removeOld();
      expect(await carrier.store.inboundCount(), 0);
    });

    test('what a withdrawn device wrote before goes no further', () async {
      final given = (await author.give(await author.writeSos()))!;
      final other = (await third.give(await third.writeSos()))!;
      await carrier.inbox.take(given);
      await carrier.inbox.take(other);
      expect(await leaving(carrier), hasLength(2));
      await StoredKnownPhones(
        carrier.database,
      ).decide(await author.signer.identity(), PhoneTrust.revoked);
      expect(await leaving(carrier), hasLength(1));
      Future<SignedMessage?> next(SignedMessage message) =>
          carrier.outgoing.give(
            keyId: message.envelope.signature.keyId,
            messageId: message.envelope.messageId,
          );
      expect(await next(given), isNull);
      expect(await next(other), isNotNull);
    });

    test('a message reaches seven phones, whatever its writer wants', () async {
      for (final limit in [7, 32]) {
        SignedMessage? message = await signed({
          'hopLimit': limit,
          'messageId': 'msg_$limit',
          'audience': {'type': 'incident', 'incidentId': 'inc_$limit'},
        });
        var phones = 0;
        while (message != null) {
          final phone = StoredPhone(
            100 + limit + ++phones,
            centreKey: centre.key,
            clock: () => now,
          );
          addTearDown(phone.close);
          final envelope = message.envelope.passedOn(now);
          await phone.inbox.take((
            envelope: envelope,
            payload: message.payload,
          ));
          final stored = await phone.store.inbound(
            keyId: envelope.signature.keyId,
            messageId: envelope.messageId,
          );
          final here = messageOf(stored!);
          expect(here.envelope.hopsMade, phones);
          expect(await hasValidSignature(here.envelope), isTrue);
          expect(await centre.open(here), {'a': 1});
          final isLast = (await phone.stock.load())
              .singleWhere((item) => item.messageId == envelope.messageId)
              .isSpent;
          message = isLast ? null : here;
        }
        expect(phones, 7, reason: 'limit $limit');
      }
    });

    test('a message from the future does not go around forever', () async {
      SignedMessage? message = await signed({
        'createdAt': '2036-12-30T12:00:00.000Z',
        'expiresAt': '2037-01-02T12:00:00.000Z',
      });
      var times = 0;
      // Two phones get it from each other again after they deleted it.
      for (final phone in [
        for (var i = 0; i < 9; i++) ...[carrier, third],
      ]) {
        await phone.inbox.removeOld();
        expect(await phone.store.inboundCount(), 0);
        expect(await refusalOf(message!, by: phone), isNull);
        times++;
        final envelope = message.envelope;
        now = now.add(const Duration(hours: 71));
        message = await phone.outgoing.give(
          keyId: envelope.signature.keyId,
          messageId: envelope.messageId,
        );
        if (message == null) break;
      }
      // The first time without a phone in between.
      expect(times, 8);
    });

    test('what does not belong here is refused', () async {
      expect(await refusalOf(await signed({})), isNull);
      for (final (reason, what, message) in [
        (
          MessageRefusal.notAllowed,
          'readable by everybody',
          await signed({}, isReadable: true),
        ),
        (
          MessageRefusal.notAllowed,
          'an alert that anybody could write',
          await signed({
            'payloadType': PayloadType.publicAlertIssued,
            'trustLevel': 4,
            'audience': {'type': 'public'},
            'encryption': {'mode': 'none'},
          }, isReadable: true),
        ),
        (
          MessageRefusal.notAllowed,
          'what only the server of an organisation may get',
          await signed({
            'payloadType': PayloadType.availabilityChanged,
            'trustLevel': 2,
            'audience': {'type': 'organisation', 'organisationId': 'org_1'},
            'encryption': {'mode': 'unsealed'},
          }, isReadable: true),
        ),
        (
          MessageRefusal.notAllowed,
          'a rank without a proof',
          await signed({'trustLevel': 3}),
        ),
        (
          MessageRefusal.notAllowed,
          'an unknown kind',
          await signed({'payloadType': 'incident.song.v1'}),
        ),
        (
          MessageRefusal.notAllowed,
          'real use between practice',
          await signed({'exercise': false}),
        ),
        (
          MessageRefusal.notAllowed,
          'nobody knows what it is about',
          await signed({
            'audience': {'type': 'public'},
          }),
        ),
        for (final audience in <Map<String, Object?>>[
          {'type': 'public'},
          {'type': 'guest'},
          {'type': 'organisation', 'organisationId': 'org_1'},
          {'type': 'device', 'deviceId': 'dev_1'},
        ])
          (
            MessageRefusal.notAllowed,
            'a report for $audience',
            await signed({
              'audience': {...audience, 'incidentId': 'inc_7'},
            }),
          ),
        (
          MessageRefusal.notAllowed,
          'a message that never ends',
          await signed({'expiresAt': '2036-01-01T00:00:00.000Z'}),
        ),
        (
          MessageRefusal.tooOld,
          'expired',
          await signed({
            'createdAt': '2026-12-01T00:00:00.000Z',
            'expiresAt': '2026-12-02T00:00:00.000Z',
          }),
        ),
      ]) {
        expect(await refusalOf(message), reason, reason: what);
      }
      expect(await carrier.refusals, {'notAllowed': 12, 'tooOld': 1});
      expect(await carrier.store.inboundCount(), 1);
    });

    test('a phone does not carry its own report as that of another', () async {
      final given = (await author.give(await author.writeSos()))!;
      expect(await refusalOf(given, by: author), MessageRefusal.notAllowed);
    });

    test('a report of a withdrawn device is refused', () async {
      final given = (await author.give(await author.writeSos()))!;
      final device = await author.signer.identity();
      await StoredKnownPhones(
        carrier.database,
      ).decide(device, PhoneTrust.revoked);
      expect(await refusalOf(given), MessageRefusal.revoked);
      // One that the person blocked only may not connect. Its SOS still counts.
      await StoredKnownPhones(
        third.database,
      ).decide(device, PhoneTrust.blocked);
      expect(await refusalOf(given, by: third), isNull);
    });

    test('nobody can keep a place for a message of somebody else', () async {
      final given = (await author.give(await author.writeSos()))!;
      final copied = await signed({
        'envelopeId': given.envelope.envelopeId,
        'messageId': given.envelope.messageId,
      });
      expect(await refusalOf(copied), isNull);
      expect(await refusalOf(given), isNull);
      expect(await carrier.store.inboundCount(), 2);
      final next = (await carrier.outgoing.give(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      ))!;
      expect(next.payload, given.payload);
      expect(next.envelope.hopsMade, 2);
    });

    test('a full phone gives up what matters least for an SOS', () async {
      await carrier.database.customStatement(
        '''
          WITH RECURSIVE n(i) AS
            (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < ?1)
          INSERT INTO inbound_messages
          SELECT i, i, '', '', iif(i = 7, 'normal', 'critical'), '', NULL, 7,
            '', 'k' || i, '', 'relayed', ?2, ?3, NULL, '{}', '{}', 4, 0
            FROM n
        ''',
        [
          MessageInbox.mostMessages,
          now.toIso8601String(),
          now.add(const Duration(hours: 1)).toIso8601String(),
        ],
      );
      expect(await carrier.inbox.takes(), contains(PayloadType.sosCreated));
      final report = (await author.give(
        await author.writeReport(priority: MessagePriority.low),
      ))!;
      expect(await refusalOf(report), MessageRefusal.full);
      expect(
        await carrier.store.inbound(keyId: 'k7', messageId: '7'),
        isNotNull,
      );
      expect(await carrier.store.reportTimes(now), isEmpty);

      final sos = (await author.give(await author.writeSos()))!;
      expect(await refusalOf(sos), isNull);
      expect(await carrier.store.inbound(keyId: 'k7', messageId: '7'), isNull);
      expect(
        await carrier.store.inboundCount(),
        MessageInbox.mostMessages * 0.99,
      );
      expect(await carrier.refusals, {'full': 1});

      // Old messages make place by themselves.
      now = now.add(const Duration(hours: 1));
      await carrier.inbox.takes();
      expect(await refusalOf(report), isNull);
      expect(await carrier.store.inboundCount(), 2);
    });

    test('one writer has three open SOS, and the newest stay', () async {
      final given = <SignedMessage>[];
      final ids = <String>[];
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(minutes: 1));
        ids.add(await author.writeSos());
        given.add((await author.give(ids.last))!);
      }
      for (final message in given) {
        expect(await refusalOf(message), isNull);
      }
      Future<bool> has(SignedMessage message) async =>
          await carrier.store.inbound(
            keyId: message.envelope.signature.keyId,
            messageId: message.envelope.messageId,
          ) !=
          null;
      expect(
        [for (final it in given) await has(it)],
        [false, true, true, true],
      );
      expect(await refusalOf(given.first), MessageRefusal.full);
      // The one that is here gets its receipt again.
      expect(await refusalOf(given.last), isNull);
      // Another writer is not concerned.
      expect(
        await refusalOf((await third.give(await third.writeSos()))!),
        isNull,
      );

      // An SOS that ended leaves its place.
      await author.outbox.cancel(ids.last, reason: .noLongerNeeded);
      final end = (await author.store.messagesForIncident(
        ids.last,
      )).singleWhere((it) => it.payloadType == PayloadType.incidentCancelled);
      final ending = (await author.outgoing.give(
        keyId: end.signatureKeyId,
        messageId: end.messageId,
      ))!;
      expect(await refusalOf(ending), isNull);
      expect(await refusalOf(given.first), isNull);
    });

    test('three receipts of others are enough for one message', () async {
      final given = (await author.give(await author.writeSos()))!;
      await carrier.inbox.take(given);
      for (var seed = 20; seed < 24; seed++) {
        final phone = StoredPhone(
          seed,
          centreKey: centre.key,
          clock: () => now,
        );
        addTearDown(phone.close);
        final receipt = (await phone.inbox.take(given))!;
        // Whoever took it has it, also when nobody keeps the proof.
        expect(
          await carrier.inbox.takeAnswer(
            receipt,
            about: given.envelope,
            deviceId: await phone.deviceId,
          ),
          isTrue,
        );
      }
      expect(await carrier.store.inboundCount(), 4);
      expect(await carrier.refusals, isEmpty);
    });

    test('messages of others stay for 72 hours at most', () async {
      final given = (await author.give(await author.writeSos()))!;
      await carrier.inbox.take(given);
      now = now.add(const Duration(hours: 71));
      await carrier.inbox.removeOld();
      expect(await carrier.stock.load(), hasLength(2));
      now = now.add(const Duration(hours: 1));
      expect(await waysOf(given), hasLength(1));
      await carrier.inbox.removeOld();
      expect(await carrier.stock.load(), isEmpty);
      expect(await waysOf(given), isEmpty);
      // The own report of the author stays.
      await author.inbox.removeOld();
      expect(await author.stock.load(), hasLength(1));
    });
  });

  group('answers:', () {
    late SignedMessage given;
    late String incidentId;

    setUp(() async {
      incidentId = await author.writeSos();
      given = (await author.give(incidentId))!;
    });

    test('the author sees that its report travels', () async {
      final receipt = (await carrier.inbox.take(given))!;
      expect(await author.stateOf(incidentId), ReceiptState.queued);
      final isProven = await author.inbox.takeAnswer(
        receipt,
        about: given.envelope,
        deviceId: await carrier.deviceId,
      );
      expect(isProven, isTrue);
      expect(await author.stateOf(incidentId), ReceiptState.relayed);
    });

    test('a carrier brings the receipt of the next phone back', () async {
      await carrier.inbox.take(given);
      final next = (await carrier.outgoing.give(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      ))!;
      final receipt = (await third.inbox.take(next))!;
      expect(
        await carrier.inbox.takeAnswer(
          receipt,
          about: next.envelope,
          deviceId: await third.deviceId,
        ),
        isTrue,
      );
      final items = [
        for (final item in await carrier.stock.load())
          if (item.payloadType == PayloadType.messageReceipt) item,
      ];
      expect(items, hasLength(2));
      for (final item in items) {
        // Nobody else needs to know who met whom.
        expect(item.onlyFor, await author.deviceId);
        final message = (await carrier.stock.give(item))!;
        expect((await author.stock.take(message)).isHere, isTrue);
      }
      final messageId = given.envelope.messageId;
      expect(await author.store.receiptCount(messageId, .relayed), 2);
      // They are at their goal, so the author does not ask for them again.
      expect(
        (await author.stock.load()).map((item) => item.messageId),
        containsAll(items.map((item) => item.messageId)),
      );
    });

    test('an answer that proves nothing changes nothing', () async {
      final receipt = (await carrier.inbox.take(given))!;
      Future<bool> accept(SignedMessage answer, {String? from}) async =>
          author.inbox.takeAnswer(
            answer,
            about: given.envelope,
            deviceId: from ?? await carrier.deviceId,
          );
      Future<SignedMessage> say(
        ReceiptState state, {
        MessageEnvelope? about,
      }) async {
        final text = DeliveryReceipt(
          messageId: (about ?? given.envelope).messageId,
          state: state,
        );
        return (
          envelope: await signReceiptOf(carrier, text, about ?? given.envelope),
          payload: text.toPayload(),
        );
      }

      expect(await accept(receipt, from: await third.deviceId), isFalse);
      expect(await accept(given), isFalse);
      expect(await accept(await say(ReceiptState.received)), isFalse);
      final other = (await third.give(await third.writeSos()))!;
      expect(
        await accept(await say(ReceiptState.relayed, about: other.envelope)),
        isFalse,
      );
      expect(
        await accept((
          envelope: receipt.envelope,
          payload: {...receipt.payload as Map<String, Object?>, 'x': 1},
        )),
        isFalse,
      );
      expect(await author.stateOf(incidentId), ReceiptState.queued);
      expect(await author.refusals, {'notValid': 5});
    });
  });

  test('the device that signs is the one that is named', () async {
    // Guards the helper, because the tests above depend on it.
    expect(await author.deviceId, isNot(await carrier.deviceId));
    final DeviceIdentity identity = await author.signer.identity();
    expect(identity.keyId, startsWith('key_${identity.deviceId}'));
  });
}
