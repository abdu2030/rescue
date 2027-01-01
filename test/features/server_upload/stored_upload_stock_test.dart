import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/protocol/sender_quota.dart';
import 'package:rescue/core/security/sealed_payload.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_upload.dart';
import '../../support/open_sealed.dart';
import '../../support/signed_receipts.dart';
import '../../support/stored_phone.dart';
import '../../support/ticking_clock.dart';

void main() {
  final centre = OtherDevice(trustLevel: SenderTrustLevel.organisation);
  late TestCentre keys;
  late DateTime now;
  late StoredPhone author;
  late StoredPhone carrier;

  StoredPhone phone(int seed, {CentreKey? key}) {
    final phone = StoredPhone(
      seed,
      centreKey: key,
      clock: () => now,
      provenTrustLevel: (deviceId) async => deviceId == await centre.id
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
    );
    addTearDown(phone.close);
    return phone;
  }

  StoredUploadStock uploadsOf(StoredPhone phone) => StoredUploadStock(
    phone.database,
    inbox: phone.inbox,
    outgoing: phone.outgoing,
    clock: () => now,
  );

  setUp(() async {
    keys = await TestCentre.create();
    now = DateTime.utc(2026, 12, 31, 12);
    (author, carrier) = (phone(1, key: keys.key), phone(2, key: keys.key));
  });

  /// From the author to the carrier, as over the radio.
  Future<SignedMessage> pass(String incidentId, {int hopsMade = 1}) async {
    final given = (await author.give(incidentId))!;
    final message = (
      envelope: MessageEnvelope(
        content: given.envelope.content,
        signature: given.envelope.signature,
        hopsMade: hopsMade,
      ),
      payload: given.payload,
    );
    await carrier.inbox.take(message);
    return message;
  }

  Future<SignedMessage> says(
    ReceiptState state, {
    required SignedMessage about,
    OtherDevice? by,
  }) async {
    final (:envelope, :payload) = await (by ?? centre).receipt(
      state,
      about: about.envelope,
      at: now,
    );
    return (envelope: MessageEnvelope.fromJson(envelope), payload: payload);
  }

  Future<List<String>> listed(StoredPhone phone) async => [
    for (final item in await uploadsOf(phone).load()) item.messageId,
  ];

  test('own reports and those of others, the most important first', () async {
    final report = await carrier.writeReport();
    final forOthers = await author.writeSos();
    final sos = await pass(forOthers);
    final urgent = await carrier.writeReport(priority: MessagePriority.urgent);
    expect(await listed(carrier), [
      sos.envelope.messageId,
      (await carrier.message(urgent)).messageId,
      (await carrier.message(report)).messageId,
    ]);
  });

  test('a new SOS leaves at once', () async {
    final sos = await author.message(await author.writeSos());
    final server = FakeCoordinationServer();
    final clock = tickingClock(() => now);
    final uploads = ServerUploads(
      server: server,
      openStock: () async => StoredUploadStock(
        author.database,
        inbox: author.inbox,
        outgoing: author.outgoing,
        clock: clock,
      ),
      readInternet: () async => InternetAccess.working,
      onChange: () {},
      clock: clock,
    );
    addTearDown(uploads.dispose);
    await uploads.workOnce();
    expect(server.asked.first, [sos.messageId]);
  });

  test('leaves locked, and without a further step', () async {
    final own = await author.writeSos();
    final uploads = uploadsOf(author);
    final message = (await uploads.give((await uploads.load()).single))!;
    expect(message.envelope.hopsMade, 0);
    expect(message.payload, isA<String>());
    expect((await keys.open(message))['description'], 'on the roof');
    // The server may have it from now on.
    expect((await author.message(own)).attemptCount, 1);
    // Another phone gets the same copy.
    final forPhones = (await author.give(own))!;
    expect(
      forPhones.envelope.signature.value,
      message.envelope.signature.value,
    );

    // No phone would take this copy any more, but it is at the goal here.
    await pass(own, hopsMade: SenderQuota.hops);
    final carried = uploadsOf(carrier);
    final spent = (await carried.give((await carried.load()).single))!;
    expect(spent.envelope.hopsMade, SenderQuota.hops);
  });

  test('nothing that would stay on this phone', () async {
    final withoutCentre = phone(3);
    await withoutCentre.writeSos();
    expect(await listed(withoutCentre), isEmpty);

    // Its writer cancelled it. Only that still has to arrive.
    final incident = await author.writeSos();
    await pass(incident);
    await author.outbox.cancel(incident, reason: CancellationReason.mistake);
    final [_, cancellation] = await author.store.messagesForIncident(incident);
    expect(await listed(author), [cancellation.messageId]);
    await carrier.inbox.take(
      (await author.outgoing.give(
        keyId: cancellation.signatureKeyId,
        messageId: cancellation.messageId,
      ))!,
    );
    expect(await listed(carrier), [cancellation.messageId]);

    now = now.add(const Duration(hours: 72));
    expect(await listed(author), isEmpty);
    expect(await listed(carrier), isEmpty);
  });

  test('a photo is not promised, because it cannot be uploaded yet', () async {
    final incident = await author.writeReport(photos: [Uint8List(100)]);
    final given = (await author.give(incident))!;
    // The photo follows once somebody has the report.
    await author.inbox.takeAnswer(
      (await carrier.inbox.take(given))!,
      about: given.envelope,
      deviceId: await carrier.deviceId,
    );
    await author.outgoingFiles.describeNew();
    final types = {
      for (final item in await author.stock.load()) item.payloadType,
    };
    expect(types, contains(PayloadType.attachmentAdded));
    expect(await listed(author), hasLength(1));
  });

  test('a report that waits for its turn waits here too', () async {
    for (var i = 0; i < SenderQuota.reportsPerDay + 1; i++) {
      await author.writeReport();
    }
    final waiting = [
      for (final item in await uploadsOf(author).load())
        if (item.leavesAt.isAfter(now)) item,
    ];
    expect(waiting, hasLength(1));
    expect(await uploadsOf(author).give(waiting.single), isNull);
  });

  group('the answer of the centre', () {
    test('is kept for an own report, with the own step before it', () async {
      final incident = await author.writeSos();
      final uploads = uploadsOf(author);
      final message = (await uploads.give((await uploads.load()).single))!;
      final receipt = await says(ReceiptState.received, about: message);
      expect(await uploads.wasReceived(message, receipt), isTrue);
      expect(await author.stateOf(incident), ReceiptState.received);
      expect(
        [
          for (final it in await author.store.incidentReceipts())
            (it.state, it.signerId),
        ],
        unorderedEquals([
          (ReceiptState.uploaded, await author.deviceId),
          (ReceiptState.received, await centre.id),
        ]),
      );
      expect(await listed(author), isEmpty);
      // The same again, because the first answer was slow.
      expect(await uploads.wasReceived(message, receipt), isTrue);
    });

    test('goes back to the writer of a carried report', () async {
      final incident = await author.writeSos();
      await pass(incident);
      final uploads = uploadsOf(carrier);
      final message = (await uploads.give((await uploads.load()).single))!;
      final receipt = await says(ReceiptState.received, about: message);
      expect(await uploads.wasReceived(message, receipt), isTrue);
      expect(await listed(carrier), isEmpty);

      // The word of this phone would say less, and who was near whom.
      final answers = [
        for (final item in await carrier.stock.load())
          if (item.payloadType == PayloadType.messageReceipt &&
              item.onlyFor == null)
            item,
      ];
      final back = (await carrier.stock.give(answers.single))!;
      expect((await author.stock.take(back)).isHere, isTrue);
      expect(await author.stateOf(incident), ReceiptState.received);
      expect(
        await carrier.store.sentReceipt(
          messageId: message.envelope.messageId,
          authorId: await author.deviceId,
          state: ReceiptState.uploaded,
        ),
        isNull,
      );
    });

    test('needs no second upload when it came over another phone', () async {
      final message = await pass(await author.writeSos());
      final receipt = await says(ReceiptState.received, about: message);
      await carrier.inbox.take((
        envelope: receipt.envelope.passedOn(now),
        payload: receipt.payload,
      ));
      expect(await listed(carrier), isEmpty);
    });

    test(
      'is still missing when only a phone that only carries it said so',
      () async {
        final message = await pass(await author.writeSos());
        final word = await says(
          ReceiptState.relayed,
          about: message,
          by: OtherDevice(),
        );
        await carrier.inbox.take(word);
        expect(await listed(carrier), [message.envelope.messageId]);
      },
    );

    test('is not needed twice when there was no room for it', () async {
      final message = await pass(await author.writeSos());
      await carrier.inbox.confirmUpload(
        keyId: message.envelope.signature.keyId,
        messageId: message.envelope.messageId,
      );
      expect(await listed(carrier), isEmpty);
    });

    test('proves nothing from anybody else', () async {
      final incident = await author.writeSos();
      await pass(incident);
      final stranger = OtherDevice(trustLevel: SenderTrustLevel.organisation);
      for (final phone in [author, carrier]) {
        final uploads = uploadsOf(phone);
        final message = (await uploads.give((await uploads.load()).single))!;
        final other = (await author.give(await author.writeReport()))!;
        final right = await says(ReceiptState.received, about: message);
        for (final (name, wrong) in [
          (
            'a stranger',
            await says(ReceiptState.received, about: message, by: stranger),
          ),
          (
            'only a phone',
            await says(
              ReceiptState.uploaded,
              about: message,
              by: OtherDevice(),
            ),
          ),
          (
            'about another report',
            await says(ReceiptState.received, about: other),
          ),
          (
            'changed',
            (
              envelope: right.envelope,
              payload: {
                ...right.payload as Map<String, Object?>,
                'state': 'verified',
              },
            ),
          ),
          ('no receipt', message),
        ]) {
          expect(
            await uploads.wasReceived(message, wrong),
            isFalse,
            reason: name,
          );
        }
        expect(await listed(phone), contains(message.envelope.messageId));
      }
      expect(await author.stateOf(incident), ReceiptState.queued);
    });
  });

  test('says why an own report did not get further', () async {
    final incident = await author.writeSos();
    await pass(incident);
    for (final phone in [author, carrier]) {
      final uploads = uploadsOf(phone);
      final item = (await uploads.load()).single;
      await uploads.give(item);
      await uploads.wasNotReceived(item, PassOnFailure.refusedByServer);
      // It is offered again, and phones nearby still can carry it.
      expect(await listed(phone), hasLength(1));
    }
    final stored = await author.message(incident);
    expect(
      (stored.receiptState, stored.stateReason),
      ('failed', 'refusedByServer'),
    );
  });

  test('tells when there is something new', () async {
    final changes = uploadsOf(author).changes;
    expect(changes, emits(anything));
    await author.writeSos();
  });
}
