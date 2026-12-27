import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';

import '../../support/memory_secure_store.dart';
import '../../support/signed_receipts.dart';

void main() {
  const keepFor = Duration(days: 30);
  late Directory directory;
  late DeviceStorage storage;
  late DateTime now;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('retention-test');
    now = DateTime.utc(2026, 8, 7, 12);
    storage = await openDeviceStorage(
      supportDirectory: directory,
      secureStore: MemorySecureStore(),
      isExercise: true,
      clock: () => now,
    );
  });
  tearDown(() async {
    await storage.close();
    directory.deleteSync(recursive: true);
  });

  Future<void> addEvidence(String draftId) async {
    await storage.evidence.upsertDraft(
      draftId: draftId,
      draftJson: '{}',
      now: now,
    );
    await storage.evidence.insertAttachment(
      EvidenceAttachmentRecord(
        attachmentId: 'att_$draftId',
        draftId: draftId,
        kind: 'photo',
        origin: 'capturedInApp',
        displayName: 'photo.jpg',
        addedAt: now,
        variants: [
          EvidenceVariantRecord(
            variant: 'original',
            mimeType: 'image/jpeg',
            byteLength: 10,
            storedLength: 20,
            contentHash: 'sha256:x',
            fileName: '$draftId.rmev',
            fileKey: Uint8List(32),
          ),
        ],
      ),
    );
  }

  Future<String> report(String draftId) async {
    await addEvidence(draftId);
    final queued = await storage.outbox.queue(
      payloadType: PayloadType.reportCreated,
      priority: MessagePriority.urgent,
      details: const {'description': 'Water is rising'},
      alsoStore: (incidentId, now) => storage.evidence.markDraftSaved(
        draftId,
        incidentId: incidentId,
        now: now,
      ),
    );
    return queued.incidentId;
  }

  Future<void> passDays(int days) async {
    now = now.add(Duration(days: days));
    await storage.retention.removeClosed(keepFor: keepFor);
  }

  test(
    'keeps the evidence of waiting, expired, and unfinished reports',
    () async {
      await report('drf_waiting');
      await addEvidence('drf_editing');

      // Long expired. This phone still has the only copy.
      await passDays(400);

      expect(await storage.evidence.allFileNames(), {
        'drf_waiting.rmev',
        'drf_editing.rmev',
      });
    },
  );

  test('deletes the evidence of a cancelled report after 30 days', () async {
    final cancelled = await report('drf_cancelled');
    await report('drf_other');
    await storage.outbox.cancel(
      cancelled,
      reason: CancellationReason.values.first,
    );

    await passDays(29);
    expect(await storage.evidence.allFileNames(), hasLength(2));

    await passDays(2);
    expect(await storage.evidence.allFileNames(), {'drf_other.rmev'});

    // The report and its history stay.
    expect(await storage.messages.messagesForIncident(cancelled), hasLength(2));
    expect(
      await storage.messages.revisionsForIncident(cancelled),
      hasLength(2),
    );
    final events = await storage.messages.auditEventsForIncident(cancelled);
    expect(events.last.eventType, 'evidence.expired');

    await passDays(1);
    expect(
      await storage.messages.auditEventsForIncident(cancelled),
      hasLength(events.length),
    );
  });

  test('deletes the evidence of a refused report after 30 days', () async {
    final incidentId = await report('drf_refused');
    final message = (await storage.messages.messagesForIncident(
      incidentId,
    )).single;
    // Only the coordination centre can refuse a report, and this version does
    // not know its key yet. So the checked receipt is stored directly.
    await storage.messages.recordReceipt(
      StoredReceipt(
        envelopeId: 'env_receipt',
        messageId: message.messageId,
        incidentId: incidentId,
        state: ReceiptState.rejected,
        signerId: 'dev_centre',
        signedAt: now,
        receivedAt: now,
        envelopeJson: '{}',
        payloadJson: '{}',
      ),
    );

    await passDays(29);
    expect(await storage.evidence.allFileNames(), hasLength(1));
    await passDays(2);
    expect(await storage.evidence.allFileNames(), isEmpty);
  });

  test('a receipt for the report does not give up its evidence', () async {
    final incidentId = await report('drf_1');
    final message = (await storage.messages.messagesForIncident(
      incidentId,
    )).single;
    final envelope = MessageEnvelope.fromJson(
      jsonDecode(message.envelopeJson) as Map<String, Object?>,
    );
    await storage.messages.recordAttempt(message.envelopeId);
    final receipt = await OtherDevice().receipt(
      ReceiptState.relayed,
      about: envelope,
      at: now,
    );
    await storage.receipts.accept(receipt.envelope, receipt.payload);
    expect(
      (await storage.messages.messagesForIncident(
        incidentId,
      )).single.receiptState,
      ReceiptState.relayed.name,
    );

    await passDays(400);
    expect(await storage.evidence.allFileNames(), {'drf_1.rmev'});
  });
}
