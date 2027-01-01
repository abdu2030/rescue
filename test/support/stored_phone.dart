import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/carried_files.dart';
import 'package:rescue/core/persistence/delivery_receipts.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/message_inbox.dart';
import 'package:rescue/core/persistence/outgoing_files.dart';
import 'package:rescue/core/persistence/outgoing_messages.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/encrypted_file_codec.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/sealed_payload.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

import 'memory_device_identities.dart';

/// As if the server had told this phone that an organisation blocked another one.
Future<void> blockForEverybody(RescueMeshDatabase database, String deviceId) =>
    database.customStatement('INSERT INTO public_records VALUES (?, ?, ?, 1)', [
      'device/$deviceId',
      PayloadType.deviceRevoked,
      '',
    ]);

/// A phone with the real storage, in memory, and with a key of its own.
class StoredPhone {
  StoredPhone(
    int seed, {
    required CentreKey? centreKey,
    required this.clock,
    this.isExercise = true,
    int mostBytes = 200 * 1024 * 1024,
    ProvenTrustLevel provenTrustLevel = nobodyIsRegistered,
  }) : identities = MemoryDeviceIdentities(seed: seed) {
    outbox = IncidentOutbox(
      store: store,
      signer: signer,
      isExercise: isExercise,
      clock: clock,
    );
    receipts = DeliveryReceipts(
      store: store,
      signer: signer,
      provenTrustLevel: provenTrustLevel,
      clock: clock,
    );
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
    outgoingFiles = WatchedFiles(
      store: store,
      signer: signer,
      centreKey: centreKey,
      directory: evidenceFolder,
      clock: clock,
    );
    openCarried = () => CarriedFiles(
      store: store,
      inbox: inbox,
      directory: carriedFolder,
      mostBytes: mostBytes,
      clock: clock,
    );
    restart();
  }

  /// The app is closed and opened again.
  void restart() {
    carriedFiles = openCarried();
    stock = StoredMessageStock(
      database,
      inbox: inbox,
      outgoing: outgoing,
      files: StoredFileStock(own: outgoingFiles, carried: carriedFiles),
      clock: clock,
    );
  }

  final MemoryDeviceIdentities identities;
  late final signer = DeviceEnvelopeSigner(identities);
  final bool isExercise;
  final DateTime Function() clock;
  final database = RescueMeshDatabase.memory();
  late final store = DriftRescueMeshLocalStore(database);
  late final IncidentOutbox outbox;
  late final DeliveryReceipts receipts;
  late final MessageInbox inbox;
  late final OutgoingMessages outgoing;
  late final WatchedFiles outgoingFiles;
  late final CarriedFiles Function() openCarried;
  late CarriedFiles carriedFiles;
  late StoredMessageStock stock;

  /// Made when a file needs it.
  late final _folder = Directory.systemTemp.createTempSync('rescue_phone_');
  bool _hasFolder = false;
  Directory _inFolder(String name) {
    _hasFolder = true;
    return Directory(p.join(_folder.path, name));
  }

  late final evidenceFolder = _inFolder('evidence');
  late final carriedFolder = _inFolder('carried');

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

  /// With one photo for each of [photos]. Large ones may be locked already,
  /// because that takes time.
  Future<String> writeReport({
    MessagePriority priority = MessagePriority.normal,
    List<Uint8List> photos = const [],
    bool areLocked = false,
  }) async {
    final evidence = DriftEvidenceStore(database);
    final (:incidentId, waitsFor: _) = await outbox.queue(
      payloadType: PayloadType.reportCreated,
      priority: priority,
      details: {'description': 'a wall fell'},
    );
    if (photos.isEmpty) return incidentId;
    final draftId = 'draft $incidentId';
    final now = clock();
    await evidence.upsertDraft(draftId: draftId, draftJson: '{}', now: now);
    for (final (i, photo) in photos.indexed) {
      final attachmentId = 'photo $i of $incidentId';
      final key = EncryptedFileCodec.newKey();
      final file = File(p.join(evidenceFolder.path, '$attachmentId.rmev'));
      await evidenceFolder.create();
      final info = areLocked
          ? EncryptedFileInfo(
              plainLength: photo.length,
              storedLength: (file..writeAsBytesSync(photo)).lengthSync(),
              contentHash: '',
            )
          : await const EncryptedFileCodec().encryptBytes(
              bytes: photo,
              destinationPath: file.path,
              key: key,
              context: '$attachmentId/original',
            );
      await evidence.insertAttachment(
        EvidenceAttachmentRecord(
          attachmentId: attachmentId,
          draftId: draftId,
          kind: 'photo',
          origin: 'camera',
          displayName: 'photo.jpg',
          addedAt: now,
          variants: [
            EvidenceVariantRecord(
              variant: 'original',
              mimeType: 'image/jpeg',
              byteLength: info.plainLength,
              storedLength: info.storedLength,
              contentHash: info.contentHash,
              fileName: p.basename(file.path),
              fileKey: key,
            ),
          ],
        ),
      );
    }
    await evidence.markDraftSaved(draftId, incidentId: incidentId, now: now);
    return incidentId;
  }

  /// The descriptions of the files of [incidentId] on this phone.
  Future<List<StoredMessage>> filesOf(String incidentId) async => [
    for (final message in await store.messagesForIncident(incidentId))
      if (message.payloadType == PayloadType.attachmentAdded) message,
  ];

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

  /// Ends when this phone reads, checks, and writes no file any more. It starts
  /// nothing by itself.
  Future<void> filesAreDone() async {
    await outgoingFiles.last;
    // It waits for its turn, and nobody knows this file.
    await carriedFiles.add(
      keyId: '',
      messageId: '',
      piece: 0,
      data: Uint8List(0),
    );
  }

  Future<void> close() async {
    await filesAreDone();
    await database.close();
    if (_hasFolder) _folder.deleteSync(recursive: true);
  }
}

/// Tells when it has described everything.
class WatchedFiles extends OutgoingFiles {
  WatchedFiles({
    required super.store,
    required super.signer,
    required super.centreKey,
    required super.directory,
    super.clock,
  });

  Future<void> last = Future.value();

  @override
  Future<void> describeNew() => last = super.describeNew();
}

/// Whatever [receipt] says, correctly signed by [phone].
Future<MessageEnvelope> signReceiptOf(
  StoredPhone phone,
  DeliveryReceipt receipt,
  MessageEnvelope about, {
  SenderTrustLevel trustLevel = SenderTrustLevel.guest,
}) => signReceipt(
  phone.signer,
  receipt,
  about: about,
  logicalCounter: 100,
  now: phone.clock(),
  trustLevel: trustLevel,
);
