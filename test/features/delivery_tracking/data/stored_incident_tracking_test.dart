import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/delivery_receipts.dart';
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/persistence/storage_counts.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/data/stored_incident_tracking.dart';
import 'package:rescue/features/delivery_tracking/domain/entities/tracked_incident.dart';

import '../../../support/fake_positions.dart';
import '../../../support/memory_secure_store.dart';
import '../../../support/signed_receipts.dart';

void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  late DeviceStorage storage;
  late StoredIncidentTracking tracking;
  late DateTime now;

  Future<DeviceStorage> open() => openDeviceStorage(
    supportDirectory: directory,
    secureStore: secureStore,
    isExercise: true,
    clock: () => now,
  );

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('tracking-test');
    secureStore = MemorySecureStore();
    now = DateTime.utc(2026, 8, 7, 12);
    storage = await open();
    tracking = StoredIncidentTracking(storage);
  });
  tearDown(() async {
    await storage.close();
    directory.deleteSync(recursive: true);
  });

  Future<String> saveReport({String draftId = 'drf_1'}) async {
    await storage.evidence.upsertDraft(
      draftId: draftId,
      draftJson: '{}',
      now: now.subtract(const Duration(minutes: 4)),
    );
    final queued = await storage.outbox.queue(
      payloadType: PayloadType.reportCreated,
      priority: MessagePriority.urgent,
      details: {
        'incidentType': 'flood',
        'location': const ReportedPlace(words: 'Low crossing').toJson(),
        'description': 'Water is rising',
        'peopleAffected': 2,
        'hasInjuredOrTrapped': false,
        'hasAccessibilityNeeds': false,
        'hasImmediateHazard': true,
      },
      alsoStore: (incidentId, now) => storage.evidence.markDraftSaved(
        draftId,
        incidentId: incidentId,
        now: now,
      ),
    );
    return queued.incidentId;
  }

  Future<TrackedIncident> incident() async =>
      (await tracking.load()).incidents.single;

  Future<MessageEnvelope> firstMessage() async => MessageEnvelope.fromJson(
    jsonDecode((await storage.messages.incidentMessages()).first.envelopeJson)
        as Map<String, Object?>,
  );

  test('lists what was saved and what is unfinished', () async {
    expect((await tracking.load()).incidents, isEmpty);
    await saveReport();
    for (final (i, json) in const [
      '{}',
      '{"type":"fire"}',
      'damaged',
    ].indexed) {
      await storage.evidence.upsertDraft(
        draftId: 'drf_1$i',
        draftJson: json,
        now: now.add(Duration(minutes: i)),
      );
    }

    final reports = await tracking.load();
    final report = reports.incidents.single;
    expect(
      [
        for (final draft in reports.unfinished)
          (draft.draftId, draft.typeCode, draft.changedAt),
      ],
      [
        ('drf_12', null, now.add(const Duration(minutes: 2))),
        ('drf_11', 'fire', now.add(const Duration(minutes: 1))),
        ('drf_10', null, now),
      ],
    );
    expect(report.isSos, isFalse);
    expect(report.typeCode, 'flood');
    expect(report.isExercise, isTrue);
    expect(report.startedAt, now.subtract(const Duration(minutes: 4)));
    expect(report.details.place.words, 'Low crossing');
    expect(report.details.peopleAffected, 2);
    expect(report.stateAt(now), ReceiptState.queued);
    expect(report.canBeRemoved, isTrue);
  });

  test('a report whose time nobody knows is on top', () async {
    final first = await saveReport();
    final right = now;
    now = DateTime.utc(1970);
    final unknown = await saveReport(draftId: 'drf_2');
    now = right.add(const Duration(hours: 1));
    final last = await saveReport(draftId: 'drf_3');
    final shown = (await tracking.load()).incidents;
    expect([for (final it in shown) it.incidentId], [unknown, last, first]);
    expect(shown.first.stateAt(now), ReceiptState.queued);
  });

  test('the sixth report in a day waits for its turn', () async {
    final start = now;
    for (var i = 0; i < 6; i++) {
      now = start.add(Duration(hours: i));
      await saveReport(draftId: 'drf_day_$i');
    }
    now = start.add(const Duration(hours: 6));
    final waiting = [
      for (final incident in (await tracking.load()).incidents)
        if (incident.waitsUntil case final time? when time.isAfter(now)) time,
    ];
    expect(waiting, [start.add(const Duration(hours: 24))]);
  });

  test('applies corrections in order, also after a restart', () async {
    await saveReport();
    final first = await incident();
    await tracking.correct(
      first,
      first.details.copyWith(
        place: const ReportedPlace(words: 'Roof of the school'),
        peopleAffected: 5,
      ),
    );
    // A clock that was set back must not change the order.
    now = now.subtract(const Duration(days: 1));
    final second = await incident();
    await tracking.correct(second, second.details.copyWith(peopleAffected: 6));

    await storage.close();
    storage = await open();
    tracking = StoredIncidentTracking(storage);

    final corrected = await incident();
    expect(corrected.typeCode, 'flood');
    expect(corrected.details.place.words, 'Roof of the school');
    expect(corrected.details.description, 'Water is rising');
    expect(corrected.details.peopleAffected, 6);
    expect(corrected.updates.map((update) => update.changedFields), [
      <IncidentField>{},
      {IncidentField.place, IncidentField.peopleAffected},
      {IncidentField.peopleAffected},
    ]);
  });

  test('a position is stored with its accuracy, time, and source', () async {
    await saveReport();
    var report = await incident();
    final place = report.details.place.withPosition(
      Position(
        addis,
        accuracyMeters: 18,
        capturedAt: now,
        source: PositionSource.gps,
      ).rounded(),
    );
    await tracking.correct(report, report.details.copyWith(place: place));
    report = await incident();
    expect(report.details.place, place);
    expect(report.details.place.words, 'Low crossing');
    expect(report.updates.last.changedFields, {IncidentField.place});
  });

  test('knows an answer from a correction', () async {
    final queued = await storage.outbox.queue(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: {'language': 'am', 'location': const ReportedPlace().toJson()},
    );
    Future<void> add(Map<String, Object?> changes) =>
        storage.outbox.correct(queued.incidentId, changes: changes);
    await add({'incidentType': 'fire'});
    await add({'mobility': 'canMove'});
    await add({'peopleAffected': 6, 'peopleAffectedIsMinimum': true});

    var sos = await incident();
    expect(sos.isActiveSos(now), isTrue);
    expect(sos.typeCode, 'fire');
    expect(sos.details.mobility, PersonMobility.canMove);
    expect(sos.details.peopleAffected, 6);
    expect(sos.details.isPeopleMinimum, isTrue);

    await tracking.correct(
      sos,
      sos.details.copyWith(
        mobility: PersonMobility.trapped,
        peopleAffected: 7,
        isPeopleMinimum: false,
        place: const ReportedPlace(words: 'Behind the school'),
      ),
    );
    // A later version may have an answer that this one does not know.
    await add({'mobility': 'inTheWater'});
    sos = await incident();
    expect(sos.details.mobility, PersonMobility.trapped);
    expect(sos.details.isPeopleMinimum, isFalse);
    expect(sos.updates.map((update) => update.kind), [
      IncidentUpdateKind.created,
      IncidentUpdateKind.added,
      IncidentUpdateKind.added,
      IncidentUpdateKind.added,
      IncidentUpdateKind.corrected,
      IncidentUpdateKind.corrected,
    ]);

    await tracking.cancel(sos.incidentId, CancellationReason.noLongerNeeded);
    expect((await incident()).isActiveSos(now), isFalse);
  });

  test('a signed receipt moves the state, a forged one does not', () async {
    await saveReport();
    final report = await firstMessage();
    Future<ReceiptOutcome> accept(OtherDevice from, ReceiptState state) async {
      final receipt = await from.receipt(state, about: report, at: now);
      return storage.receipts.accept(receipt.envelope, receipt.payload);
    }

    final carrier = OtherDevice(trustLevel: SenderTrustLevel.organisation);
    expect(
      await accept(carrier, ReceiptState.received),
      ReceiptOutcome.notAuthorised,
    );
    expect((await incident()).stateAt(now), ReceiptState.queued);
    expect((await incident()).canBeRemoved, isTrue);

    await accept(carrier, ReceiptState.relayed);
    final carried = await incident();
    expect(carried.stateAt(now), ReceiptState.relayed);
    expect(carried.updates.single.carrierCount, 1);
    expect(carried.canBeRemoved, isFalse);
  });

  test('each photo has its own way, which begins after the report', () async {
    final id = await saveReport();
    await storage.evidence.insertAttachment(
      EvidenceAttachmentRecord(
        attachmentId: 'att_1',
        draftId: 'drf_1',
        kind: 'photo',
        origin: 'camera',
        displayName: 'a.jpg',
        addedAt: now,
        variants: [
          for (final (variant, bytes) in [
            ('original', 900),
            ('thumbnail', 5),
            ('transfer', 300),
          ])
            EvidenceVariantRecord(
              variant: variant,
              mimeType: 'image/jpeg',
              byteLength: bytes,
              storedLength: bytes + 50,
              contentHash: '',
              fileName: '$variant.rmev',
              fileKey: Uint8List(32),
            ),
        ],
      ),
    );
    var file = (await incident()).files.single;
    expect((file.kind, file.bytes, file.way), ('photo', 300, null));
    expect((await incident()).fileStateAt(file, now), ReceiptState.queued);

    // Its description, as OutgoingFiles writes it.
    final report = (await storage.messages.messagesForIncident(id)).single;
    await storage.messages.enqueueOutbound(
      StoredMessageDraft(
        envelopeId: 'env_file',
        messageId: 'msg_file',
        schemaVersion: report.schemaVersion,
        payloadType: PayloadType.attachmentAdded,
        priority: report.priority,
        audienceType: report.audienceType,
        audienceId: report.audienceId,
        hopLimit: report.hopLimit,
        payloadHash: report.payloadHash,
        signatureKeyId: report.signatureKeyId,
        encryptionMode: report.encryptionMode,
        receiptState: ReceiptState.queued.name,
        expiresAt: report.expiresAt,
        envelopeJson: report.envelopeJson,
        payloadJson: '{}',
        incidentId: id,
        logicalCounter: 99,
      ),
      now,
    );
    await storage.database.customStatement(
      "INSERT INTO described_files VALUES ('att_1', 'transfer', 'msg_file')",
    );
    final tracked = await incident();
    file = tracked.files.single;
    expect(tracked.updates, hasLength(1));
    expect(file.way?.stateAt(now), ReceiptState.queued);
    expect(file.way?.stateAt(report.expiresAt), ReceiptState.expired);
    // It is no report of its own.
    final counts = await readStorageCounts(storage.database, now);
    expect(counts.waitingReports, 1);
    expect(counts.messages, {ReceiptState.queued: 1});

    await tracking.cancel(id, CancellationReason.mistake);
    expect(
      (await incident()).fileStateAt((await incident()).files.single, now),
      ReceiptState.cancelled,
    );
  });

  test('removing deletes the report with its evidence', () async {
    final incidentId = await saveReport();
    storage.evidenceDirectory.createSync(recursive: true);
    final file = File(p.join(storage.evidenceDirectory.path, 'photo.rmev'))
      ..writeAsStringSync('encrypted');
    await storage.evidence.insertAttachment(
      EvidenceAttachmentRecord(
        attachmentId: 'att_1',
        draftId: 'drf_1',
        kind: 'photo',
        origin: 'capturedInApp',
        displayName: 'photo.jpg',
        addedAt: now,
        variants: [
          EvidenceVariantRecord(
            variant: 'original',
            mimeType: 'image/jpeg',
            byteLength: 9,
            storedLength: 9,
            contentHash: 'sha256:x',
            fileName: 'photo.rmev',
            fileKey: Uint8List(32),
          ),
        ],
      ),
    );

    expect(await tracking.remove(incidentId), isTrue);

    expect((await tracking.load()).incidents, isEmpty);
    expect(file.existsSync(), isFalse);
    expect(await storage.evidence.allFileNames(), isEmpty);
    expect(await storage.evidence.startTimesByIncident(), isEmpty);
    expect(await tracking.remove(incidentId), isFalse);
  });

  test('a report that was passed on is cancelled, not deleted', () async {
    final incidentId = await saveReport();
    await storage.messages.recordAttempt((await firstMessage()).envelopeId);

    expect(await tracking.remove(incidentId), isFalse);
    expect(await storage.evidence.startTimesByIncident(), hasLength(1));

    await tracking.cancel(incidentId, CancellationReason.duplicate);
    final cancelled = await incident();
    expect(cancelled.stateAt(now), ReceiptState.cancelled);
    expect(
      cancelled.cancellation?.cancellationReason,
      CancellationReason.duplicate,
    );
    expect(cancelled.cancellation?.stateAt(now), ReceiptState.queued);
    expect(cancelled.details.place.words, 'Low crossing');
  });

  test('announces a saved and a removed report', () async {
    Stream<int> counts() => tracking.changes.asyncMap(
      (_) async => (await tracking.load()).incidents.length,
    );

    final saved = expectLater(counts(), emitsThrough(1));
    final incidentId = await saveReport();
    await saved;

    final removed = expectLater(counts(), emitsThrough(0));
    await tracking.remove(incidentId);
    await removed;
    // Lets a load that is still running finish before the storage closes.
    await tracking.load();
  });
}
