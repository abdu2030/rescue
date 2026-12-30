import 'package:rescue/core/persistence/delivery_receipts.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/message_inbox.dart';
import 'package:rescue/core/persistence/outgoing_messages.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/sealed_payload.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import 'memory_device_identities.dart';

/// A phone with the real storage, in memory, and with a key of its own.
class StoredPhone {
  StoredPhone(
    int seed, {
    required CentreKey? centreKey,
    required this.clock,
    this.isExercise = true,
  }) : signer = DeviceEnvelopeSigner(MemoryDeviceIdentities(seed: seed)) {
    outbox = IncidentOutbox(
      store: store,
      signer: signer,
      isExercise: isExercise,
      clock: clock,
    );
    receipts = DeliveryReceipts(store: store, signer: signer, clock: clock);
    inbox = MessageInbox(
      store: store,
      signer: signer,
      receipts: receipts,
      isExercise: isExercise,
      clock: clock,
    );
    outgoing = OutgoingMessages(
      store: store,
      signer: signer,
      centreKey: centreKey,
      clock: clock,
    );
    stock = StoredMessageStock(
      database,
      inbox: inbox,
      outgoing: outgoing,
      clock: clock,
    );
  }

  final DeviceEnvelopeSigner signer;
  final bool isExercise;
  final DateTime Function() clock;
  final database = RescueMeshDatabase.memory();
  late final store = DriftRescueMeshLocalStore(database);
  late final IncidentOutbox outbox;
  late final DeliveryReceipts receipts;
  late final MessageInbox inbox;
  late final OutgoingMessages outgoing;
  late final StoredMessageStock stock;

  Future<String> get deviceId async => (await signer.identity()).deviceId;

  Future<String> writeSos({
    Duration holdFor = Duration.zero,
    String description = 'on the roof',
  }) async => (await outbox.queue(
    payloadType: PayloadType.sosCreated,
    priority: MessagePriority.critical,
    details: {'description': description},
    holdFor: holdFor,
  )).incidentId;

  Future<String> writeReport({
    MessagePriority priority = MessagePriority.normal,
  }) async => (await outbox.queue(
    payloadType: PayloadType.reportCreated,
    priority: priority,
    details: {'description': 'a wall fell'},
  )).incidentId;

  /// The first message about [incidentId].
  Future<StoredMessage> message(String incidentId) async =>
      (await store.messagesForIncident(incidentId)).first;

  Future<ReceiptState> stateOf(String incidentId) async =>
      ReceiptState.values.byName((await message(incidentId)).receiptState);

  /// What leaves the phone.
  Future<SignedMessage?> give(String incidentId) async {
    final own = await message(incidentId);
    return outgoing.give(keyId: own.signatureKeyId, messageId: own.messageId);
  }

  /// How often something was refused, by the name of the reason.
  Future<Map<String, int>> get refusals async => {
    for (final row
        in await database.customSelect('SELECT * FROM refused_messages').get())
      row.read<String>('reason'): row.read<int>('times'),
  };

  Future<void> close() => database.close();
}

/// Whatever [receipt] says, correctly signed by [phone].
Future<MessageEnvelope> signReceiptOf(
  StoredPhone phone,
  DeliveryReceipt receipt,
  MessageEnvelope about,
) => signReceipt(
  phone.signer,
  receipt,
  about: about,
  logicalCounter: 100,
  now: phone.clock(),
);
