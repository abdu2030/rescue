import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/delivery_receipts.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';

import '../../support/memory_secure_store.dart';
import '../../support/signed_receipts.dart';

void main() {
  late RescueMeshDatabase database;
  late DriftRescueMeshLocalStore store;
  late DeliveryReceipts receipts;
  late DeviceEnvelopeSigner signer;
  late OtherDevice centre;
  late String incidentId;
  late MessageEnvelope sos;
  final now = DateTime.utc(2026, 8, 7, 12);

  setUp(() async {
    database = RescueMeshDatabase.memory();
    store = DriftRescueMeshLocalStore(database);
    signer = DeviceEnvelopeSigner(
      SecureStorageDeviceIdentityRepository(store: MemorySecureStore()),
    );
    centre = OtherDevice(trustLevel: SenderTrustLevel.organisation);
    final centreId = await centre.id;
    receipts = DeliveryReceipts(
      store: store,
      signer: signer,
      provenTrustLevel: (deviceId) async => deviceId == centreId
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
      clock: () => now,
    );
    incidentId =
        (await IncidentOutbox(
              store: store,
              signer: signer,
              isExercise: true,
              clock: () => now,
            ).queue(
              payloadType: PayloadType.sosCreated,
              priority: MessagePriority.critical,
              details: const {},
            ))
            .incidentId;
    sos = MessageEnvelope.fromJson(
      jsonDecode((await store.incidentMessages()).single.envelopeJson)
          as Map<String, Object?>,
    );
  });
  tearDown(() => database.close());

  Future<String> state() async =>
      (await store.incidentMessages()).single.receiptState;

  Future<List<String>> log() async => [
    for (final event in await store.auditEventsForIncident(incidentId))
      event.eventType,
  ];

  Future<ReceiptOutcome> accept(SignedReceipt receipt) =>
      receipts.accept(receipt.envelope, receipt.payload);

  test('counts each phone that carries the message once', () async {
    final phones = [OtherDevice(), OtherDevice()];
    for (final phone in [...phones, phones.first]) {
      await accept(
        await phone.receipt(ReceiptState.relayed, about: sos, at: now),
      );
    }

    expect(await state(), 'relayed');
    expect(await store.receiptCount(sos.messageId, ReceiptState.relayed), 2);
    expect(await log(), [
      'incident.queued',
      'receipt.accepted',
      'receipt.accepted',
    ]);
  });

  test('accepts a confirmation when earlier receipts were lost', () async {
    // Phones may bring the receipts in any order.
    for (final (index, step) in [
      ReceiptState.received,
      ReceiptState.verified,
      ReceiptState.acknowledged,
    ].indexed) {
      expect(
        await accept(await centre.receipt(step, about: sos, at: now)),
        ReceiptOutcome.accepted,
      );
      expect(await state(), index == 0 ? 'received' : 'verified');
    }
    expect(
      await accept(
        await OtherDevice().receipt(ReceiptState.relayed, about: sos, at: now),
      ),
      ReceiptOutcome.accepted,
    );

    expect(await state(), 'verified');
    expect(await store.incidentReceipts(), hasLength(4));
  });

  test('stores the reason of a refusal', () async {
    await accept(
      await centre.receipt(
        ReceiptState.rejected,
        about: sos,
        at: now,
        reason: RefusalReason.duplicate,
      ),
    );

    expect(await state(), 'rejected');
    expect((await store.incidentReceipts()).single.reason, 'duplicate');
  });

  group('a receipt that proves nothing changes nothing:', () {
    Future<void> expectRefused(
      SignedReceipt receipt,
      ReceiptOutcome outcome, {
      bool isLogged = true,
    }) async {
      expect(await accept(receipt), outcome);
      expect(await state(), 'queued');
      expect(await store.incidentReceipts(), isEmpty);
      expect(await log(), ['incident.queued', if (isLogged) 'receipt.refused']);
    }

    for (final step in [
      ReceiptState.received,
      ReceiptState.acknowledged,
      ReceiptState.verified,
      ReceiptState.rejected,
    ]) {
      test('a carrier that claims to be the centre: ${step.name}', () async {
        final carrier = OtherDevice(trustLevel: SenderTrustLevel.organisation);
        await expectRefused(
          await carrier.receipt(
            step,
            about: sos,
            at: now,
            reason: step == ReceiptState.rejected ? RefusalReason.other : null,
          ),
          ReceiptOutcome.notAuthorised,
        );
      });
    }

    test('a changed state', () async {
      final receipt = await centre.receipt(
        ReceiptState.received,
        about: sos,
        at: now,
      );
      await expectRefused((
        envelope: receipt.envelope,
        payload: {...receipt.payload, 'state': 'verified'},
      ), ReceiptOutcome.invalidSignature);
    });

    test('a signature by somebody else', () async {
      final forged = await OtherDevice().receipt(
        ReceiptState.received,
        about: sos,
        at: now,
      );
      final real = await centre.receipt(
        ReceiptState.received,
        about: sos,
        at: now,
      );
      await expectRefused((
        envelope: {...real.envelope, 'signature': forged.envelope['signature']},
        payload: real.payload,
      ), ReceiptOutcome.invalidSignature);
    });

    test('this phone as its own carrier', () async {
      final receipt = DeliveryReceipt(
        messageId: sos.messageId,
        state: ReceiptState.relayed,
      );
      final envelope = await signReceipt(
        signer,
        receipt,
        about: sos,
        logicalCounter: 9,
        now: now,
      );
      await expectRefused((
        envelope: envelope.toJson(),
        payload: receipt.toPayload(),
      ), ReceiptOutcome.notAuthorised);
    });

    test('a real receipt for a practice message', () async {
      final real = MessageEnvelope(
        content: {...sos.content, 'exercise': false},
        signature: sos.signature,
      );
      await expectRefused(
        await centre.receipt(ReceiptState.received, about: real, at: now),
        ReceiptOutcome.exerciseMismatch,
      );
    });

    test('a receipt that is meant for another phone', () async {
      final other = MessageEnvelope(
        content: {
          ...sos.content,
          'logicalClock': {'nodeId': await OtherDevice().id, 'counter': 1},
        },
        signature: sos.signature,
      );
      await expectRefused(
        await centre.receipt(ReceiptState.received, about: other, at: now),
        ReceiptOutcome.notAuthorised,
      );
    });

    test('a receipt for a message of another phone', () async {
      final other = MessageEnvelope(
        content: {...sos.content, 'messageId': 'msg_other'},
        signature: sos.signature,
      );
      await expectRefused(
        await centre.receipt(ReceiptState.received, about: other, at: now),
        ReceiptOutcome.unknownMessage,
        isLogged: false,
      );
    });

    test('something that is not a receipt', () async {
      final receipt = await centre.receipt(
        ReceiptState.received,
        about: sos,
        at: now,
      );
      for (final broken in <SignedReceipt>[
        (envelope: sos.toJson(), payload: receipt.payload),
        (envelope: const {}, payload: receipt.payload),
        for (final change in <Map<String, Object?>>[
          {'state': 'queued'},
          {'state': 7},
          {'messageId': ''},
          {'reason': 'duplicate'},
          {'note': 'help is coming'},
        ])
          (
            envelope: receipt.envelope,
            payload: {...receipt.payload, ...change},
          ),
      ]) {
        await expectRefused(broken, ReceiptOutcome.malformed, isLogged: false);
      }
    });
  });

  test('nobody can speak for the centre before registration exists', () async {
    final outcome =
        await DeliveryReceipts(
          store: store,
          signer: signer,
          clock: () => now,
        ).accept(
          (await centre.receipt(
            ReceiptState.received,
            about: sos,
            at: now,
          )).envelope,
          {'messageId': sos.messageId, 'state': 'received'},
        );

    expect(outcome, ReceiptOutcome.notAuthorised);
    expect(await state(), 'queued');
  });

  test('invented phones and forgeries can not fill the storage', () async {
    for (var i = 0; i < maxUnprovenReceipts + 2; i++) {
      await accept(
        await OtherDevice().receipt(ReceiptState.relayed, about: sos, at: now),
      );
    }
    expect(await store.incidentReceipts(), hasLength(maxUnprovenReceipts));

    for (var i = 0; i < maxRefusalsInLog + 2; i++) {
      await accept(
        await OtherDevice().receipt(ReceiptState.verified, about: sos, at: now),
      );
    }
    expect(
      (await log()).where((type) => type == 'receipt.refused'),
      hasLength(maxRefusalsInLog),
    );

    // The centre still gets through.
    expect(
      await accept(
        await centre.receipt(ReceiptState.received, about: sos, at: now),
      ),
      ReceiptOutcome.accepted,
    );
  });

  test('the database itself refuses a state without a receipt', () async {
    for (final step in [
      'relayed',
      'uploaded',
      'received',
      'acknowledged',
      'verified',
      'rejected',
    ]) {
      await expectLater(
        database.customStatement(
          "UPDATE outbound_messages SET receipt_state = '$step'",
        ),
        throwsA(anything),
        reason: step,
      );
    }
    await accept(
      await OtherDevice().receipt(ReceiptState.relayed, about: sos, at: now),
    );
    for (final statement in [
      "UPDATE message_receipts SET state = 'received'",
      'DELETE FROM message_receipts',
    ]) {
      await expectLater(
        database.customStatement(statement),
        throwsA(anything),
        reason: statement,
      );
    }
  });
}
