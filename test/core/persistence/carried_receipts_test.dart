import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/message_inbox.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/protocol/sender_quota.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import '../../support/open_sealed.dart';
import '../../support/signed_receipts.dart';
import '../../support/stored_phone.dart';

/// How the news about a message comes back to its writer over phones that it is
/// not for.
void main() {
  final centre = OtherDevice(trustLevel: SenderTrustLevel.organisation);
  late TestCentre keys;
  late DateTime now;
  late StoredPhone author;
  late StoredPhone carrier;
  late StoredPhone other;
  late String incidentId;
  late SignedMessage given;

  StoredPhone phone(int seed, {bool knowsCentre = true}) {
    final phone = StoredPhone(
      seed,
      centreKey: keys.key,
      clock: () => now,
      provenTrustLevel: (deviceId) async =>
          knowsCentre && deviceId == await centre.id
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
    );
    addTearDown(phone.close);
    return phone;
  }

  setUp(() async {
    keys = await TestCentre.create();
    now = DateTime.utc(2026, 12, 31, 12);
    (author, carrier, other) = (phone(1), phone(2), phone(3));
    incidentId = await author.writeSos();
    given = (await author.give(incidentId))!;
    await carrier.inbox.take(given);
  });

  Future<SignedMessage> says(
    ReceiptState state, {
    OtherDevice? by,
    MessageEnvelope? about,
  }) async {
    final (:envelope, :payload) = await (by ?? centre).receipt(
      state,
      about: about ?? given.envelope,
      at: now,
      reason: state == ReceiptState.rejected ? RefusalReason.other : null,
    );
    return (envelope: MessageEnvelope.fromJson(envelope), payload: payload);
  }

  /// As it is when another phone hands it over.
  SignedMessage onItsWay(SignedMessage message, {int over = 1}) {
    var envelope = message.envelope;
    for (var i = 0; i < over; i++) {
      envelope = envelope.passedOn(now);
    }
    return (envelope: envelope, payload: message.payload);
  }

  Future<MessageRefusal?> refusalOf(
    SignedMessage message, {
    StoredPhone? by,
    int over = 1,
  }) async {
    try {
      await (by ?? carrier).inbox.take(onItsWay(message, over: over));
      return null;
    } on MessageRefusedException catch (error) {
      return error.reason;
    }
  }

  Future<List<ReceiptState>> carried([StoredPhone? by]) =>
      (by ?? carrier).store.carriedReceipts(
        messageId: given.envelope.messageId,
        authorId: given.envelope.senderId,
      );

  Future<List<StockItem>> receiptsOn(StoredPhone phone) async => [
    for (final item in await phone.stock.load())
      if (item.payloadType == PayloadType.messageReceipt &&
          item.leavesAt != null)
        item,
  ];

  group('the word of the centre', () {
    test('travels over every phone, and its writer trusts it', () async {
      final received = await says(ReceiptState.received);
      expect(await refusalOf(received), isNull);
      final [answer, own] = await receiptsOn(carrier)
        ..sort((a, b) => a.onlyFor == null ? -1 : 1);
      expect(
        (answer.onlyFor, answer.messageId),
        (null, received.envelope.messageId),
      );
      expect(own.onlyFor, await author.deviceId);

      // This phone never had the report.
      final next = (await carrier.stock.give(answer))!;
      expect((await other.stock.take(next)).isHere, isTrue);
      final last = (await other.stock.give((await receiptsOn(other)).single))!;
      expect(last.envelope.hopsMade, 3);
      expect((await author.stock.take(last)).isHere, isTrue);
      expect(await author.stateOf(incidentId), ReceiptState.received);
      // It is at its goal.
      expect(await receiptsOn(author), isEmpty);
    });

    test('ends after seven phones', () async {
      final received = await says(ReceiptState.received);
      expect(await refusalOf(received, over: SenderQuota.hops), isNull);
      expect(
        (await receiptsOn(carrier)).single.messageId,
        isNot(received.envelope.messageId),
      );
    });

    test('replaces what was said before it, and never goes back', () async {
      await carrier.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      final next = (await other.inbox.take(onItsWay(given)))!;
      await carrier.inbox.takeAnswer(
        next,
        about: given.envelope,
        deviceId: await other.deviceId,
      );
      expect(await carried(), [ReceiptState.relayed]);
      // Its own two, and that of the next phone.
      expect(await receiptsOn(carrier), hasLength(3));

      expect(await refusalOf(await says(ReceiptState.received)), isNull);
      expect(await carried(), [ReceiptState.received]);
      // Whoever brings the report again gets the same answer as before.
      expect(await receiptsOn(carrier), hasLength(2));
      expect(await carrier.inbox.take(given), isNotNull);
      expect(await receiptsOn(carrier), hasLength(2));

      expect(await refusalOf(await says(ReceiptState.acknowledged)), isNull);
      expect(await carried(), [ReceiptState.acknowledged]);
      for (final late in [ReceiptState.received, ReceiptState.acknowledged]) {
        expect(
          await refusalOf(await says(late)),
          MessageRefusal.notNeeded,
          reason: late.name,
        );
      }
      final third = await phone(4).inbox.take(onItsWay(given));
      expect(
        await carrier.inbox.takeAnswer(
          third!,
          about: given.envelope,
          deviceId: third.envelope.senderId,
        ),
        isTrue,
      );
      await carrier.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      expect(await carried(), [ReceiptState.acknowledged]);
      expect(await receiptsOn(carrier), hasLength(2));
      expect(await carrier.refusals, isEmpty);
    });

    test('needs somebody who may speak for it', () async {
      // Any phone can write that it is the centre.
      final liar = OtherDevice(trustLevel: SenderTrustLevel.organisation);
      final forged = await says(ReceiptState.received, by: liar);
      expect(await refusalOf(forged), MessageRefusal.notAllowed);
      expect(await carrier.refusals, {'notAllowed': 1});
      expect(await carried(), isEmpty);

      expect(await refusalOf(forged, by: author), MessageRefusal.notAllowed);
      expect(await author.stateOf(incidentId), ReceiptState.queued);
      expect([
        for (final event in await author.store.auditEventsForIncident(
          incidentId,
        ))
          event.eventType,
      ], contains('receipt.refused'));

      // Before phones know the centre, they carry nothing in its name.
      final today = phone(5, knowsCentre: false);
      expect(
        await refusalOf(await says(ReceiptState.received), by: today),
        MessageRefusal.notAllowed,
      );
    });

    test('is refused when it was changed, too old, or practice', () async {
      final received = await says(ReceiptState.received);
      expect(
        await refusalOf((
          envelope: received.envelope,
          payload: {
            ...received.payload as Map<String, Object?>,
            'state': 'acknowledged',
          },
        )),
        MessageRefusal.notValid,
      );
      final real = phone(6);
      final practice = StoredPhone(
        7,
        centreKey: keys.key,
        clock: () => now,
        isExercise: false,
        provenTrustLevel: (_) async => SenderTrustLevel.organisation,
      );
      addTearDown(practice.close);
      expect(
        await refusalOf(received, by: practice),
        MessageRefusal.notAllowed,
      );
      now = now.add(const Duration(hours: 71, minutes: 59));
      expect(await refusalOf(received, by: real), isNull);
      final last = onItsWay(received);
      now = now.add(const Duration(minutes: 1));
      await expectLater(
        phone(8).inbox.take(last),
        throwsA(
          isA<MessageRefusedException>().having(
            (error) => error.reason,
            'reason',
            MessageRefusal.tooOld,
          ),
        ),
      );
    });
  });

  group('the word of a phone', () {
    test('that it uploaded a report reaches the writer', () async {
      await carrier.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      // Twice is once.
      await carrier.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      final uploaded = (await receiptsOn(
        carrier,
      )).singleWhere((item) => item.onlyFor == null);

      // Another phone with the report takes it along, but only to the writer.
      await other.inbox.take(onItsWay(given));
      final message = (await carrier.stock.give(uploaded))!;
      expect((await other.stock.take(message)).isHere, isTrue);
      final here = await receiptsOn(other);
      expect(here, hasLength(2));
      expect([
        for (final item in here) item.onlyFor,
      ], everyElement(await author.deviceId));

      final item = here.singleWhere(
        (item) => item.messageId == uploaded.messageId,
      );
      final last = (await other.stock.give(item))!;
      expect((await author.stock.take(last)).isHere, isTrue);
      expect(await author.stateOf(incidentId), ReceiptState.uploaded);

      // Then nobody needs to know any more who had it.
      expect(await carried(other), [ReceiptState.uploaded]);
      await other.stock.wasTaken(
        last,
        receipt: null,
        deviceId: await carrier.deviceId,
      );
      expect(await carried(other), [ReceiptState.uploaded]);
      await other.stock.wasTaken(
        last,
        receipt: null,
        deviceId: await author.deviceId,
      );
      expect(await carried(other), isEmpty);
    });

    test('this phone can upload its own report', () async {
      Future<void> confirm() => author.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      await confirm();
      await confirm();
      expect(await author.stateOf(incidentId), ReceiptState.uploaded);
      expect(await receiptsOn(author), isEmpty);
      // It cannot say that about something that it does not have.
      await other.inbox.confirmUpload(
        keyId: given.envelope.signature.keyId,
        messageId: given.envelope.messageId,
      );
      expect(await receiptsOn(other), isEmpty);
    });

    test('goes to one carrier, and no further', () async {
      for (final state in DeliveryReceipt.wordsOfPhones) {
        final word = await says(state, by: OtherDevice());
        expect(
          await refusalOf(word, over: 2),
          MessageRefusal.notAllowed,
          reason: state.name,
        );
        // Without the report, nobody knows whether there is one.
        expect(
          await refusalOf(word, by: other),
          MessageRefusal.notNeeded,
          reason: state.name,
        );
        expect(await refusalOf(word), isNull, reason: state.name);
        // The same one again is no mistake.
        expect(await refusalOf(word), isNull, reason: state.name);
      }
      expect(await carried(), unorderedEquals(DeliveryReceipt.wordsOfPhones));
      expect(await other.refusals, isEmpty);
    });

    test('of three phones is enough', () async {
      final words = [
        for (var i = 0; i < 5; i++)
          await says(ReceiptState.uploaded, by: OtherDevice()),
      ];
      for (final (i, word) in words.indexed) {
        expect(
          await refusalOf(word),
          i < 3 ? isNull : MessageRefusal.notNeeded,
        );
      }
      // This one is here already, so its giver needs no pause.
      expect(await refusalOf(words.first), isNull);
      expect(await carrier.refusals, isEmpty);
      // They leave room for what matters more.
      final received = await says(ReceiptState.received);
      expect(await refusalOf(received), isNull);
      expect(await refusalOf(received), isNull);
      expect(await carried(), [ReceiptState.received]);
    });

    test('about a report that its reader did not write is no use', () async {
      final word = DeliveryReceipt(
        messageId: given.envelope.messageId,
        state: ReceiptState.uploaded,
      );
      final about = (await other.give(await other.writeSos()))!.envelope;
      final receipt = await OtherDevice().receipt(
        ReceiptState.uploaded,
        about: about,
        at: now,
      );
      final forged = MessageEnvelope.fromJson(receipt.envelope);
      expect(forged.addressee, await other.deviceId);
      expect(
        await refusalOf((envelope: forged, payload: word.toPayload())),
        MessageRefusal.notNeeded,
      );
      expect(await carried(), isEmpty);
    });
  });
}
