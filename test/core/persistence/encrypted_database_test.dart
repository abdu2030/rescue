import '../../support/stored_phone.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/battery_log.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/persistence/storage_counts.dart';
import 'package:rescue/core/persistence/unsigned_incidents.dart';
import 'package:rescue/core/security/database_key.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

void main() {
  final key = DatabaseKey(List.generate(32, (i) => i));
  final now = DateTime.utc(2026, 8, 7, 12);
  late Directory directory;
  late File file;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('database-test');
    file = File(p.join(directory.path, 'rescuemesh.sqlite'));
  });
  tearDown(() => directory.deleteSync(recursive: true));

  RescueMeshDatabase open([DatabaseKey? withKey]) =>
      RescueMeshDatabase.openEncrypted(key: withKey ?? key, file: file);

  test('stores no plaintext on disk and reopens with the same key', () async {
    final database = open();
    await DriftEvidenceStore(database).upsertDraft(
      draftId: 'drf_1',
      draftJson: '{"description":"Water near the low crossing"}',
      now: now,
    );

    // Check while open, so the write-ahead log is covered too.
    for (final entry in directory.listSync().whereType<File>()) {
      final text = latin1.decode(entry.readAsBytesSync());
      expect(text, isNot(contains('low crossing')), reason: entry.path);
      expect(text, isNot(contains('SQLite format 3')), reason: entry.path);
      expect(text, isNot(contains('incident_drafts')), reason: entry.path);
    }
    await database.close();

    final reopened = open();
    final drafts = await DriftEvidenceStore(reopened).editingDrafts();
    expect(drafts.single.draftJson, contains('low crossing'));
    await reopened.close();
  });

  test('refuses to open with a different key', () async {
    final database = open();
    await DriftEvidenceStore(database).allFileNames();
    await database.close();

    final wrong = open(DatabaseKey(List.filled(32, 9)));
    await expectLater(
      DriftEvidenceStore(wrong).allFileNames(),
      throwsA(anything),
    );
    await wrong.close();
  });

  /// Turns the open database back into the version 12 layout.
  Future<void> removeVersion13(RescueMeshDatabase database) async {
    await database.customStatement('DROP TABLE public_records');
    await database.customStatement('PRAGMA user_version = 12');
  }

  /// Turns the open database back into the version 11 layout.
  Future<void> removeVersion12(RescueMeshDatabase database) async {
    await removeVersion13(database);
    await database.customStatement('DROP TABLE sync_commands');
    await database.customStatement('DROP TABLE sync_subjects');
    await database.customStatement('PRAGMA user_version = 11');
  }

  Future<void> removeVersion11(RescueMeshDatabase database) async {
    await removeVersion12(database);
    await database.customStatement('DROP TABLE described_files');
    await database.customStatement('DROP TABLE carried_files');
    await database.customStatement('DROP INDEX idx_inbound_files');
    await database.customStatement('PRAGMA user_version = 10');
  }

  /// Turns the open database back into the version 9 layout.
  Future<void> removeVersion10(RescueMeshDatabase database) async {
    await removeVersion11(database);
    await database.customStatement('DROP TABLE inbound_ways');
    await database.customStatement('PRAGMA user_version = 9');
  }

  /// Turns the open database back into the version 8 layout.
  Future<void> removeVersion9(RescueMeshDatabase database) async {
    await removeVersion10(database);
    for (final statement in [
      'DROP INDEX idx_inbound_list',
      'DROP INDEX idx_inbound_audience',
      'ALTER TABLE inbound_messages DROP COLUMN bytes',
      'ALTER TABLE inbound_messages DROP COLUMN hops_made',
      'PRAGMA user_version = 8',
    ]) {
      await database.customStatement(statement);
    }
  }

  /// Turns the open database back into the version 7 layout.
  Future<void> removeVersion8(RescueMeshDatabase database) async {
    await removeVersion9(database);
    for (final statement in [
      'DROP TABLE refused_messages',
      'ALTER TABLE outbound_messages DROP COLUMN sealed_envelope_json',
      'ALTER TABLE outbound_messages DROP COLUMN sealed_payload_json',
      'CREATE TABLE before AS SELECT * FROM inbound_messages',
      'DROP TABLE inbound_messages',
      'ALTER TABLE before RENAME TO inbound_messages',
      'CREATE INDEX idx_inbound_message_id ON inbound_messages(message_id)',
      'PRAGMA user_version = 7',
    ]) {
      await database.customStatement(statement);
    }
  }

  /// Turns the open database back into the version 6 layout.
  Future<void> removeVersion7(RescueMeshDatabase database) async {
    await removeVersion8(database);
    await database.customStatement('DROP TABLE trusted_devices');
    await database.customStatement('DROP TABLE refused_sessions');
    await database.customStatement('PRAGMA user_version = 6');
  }

  /// Turns the open database back into the version 5 layout.
  Future<void> removeVersion6(RescueMeshDatabase database) async {
    await removeVersion7(database);
    await database.customStatement('DROP TABLE unsigned_incidents');
    await database.customStatement('PRAGMA user_version = 5');
  }

  /// Turns the open database back into the version 4 layout.
  Future<void> removeVersion5(RescueMeshDatabase database) async {
    await removeVersion6(database);
    await database.customStatement('DROP TABLE battery_samples');
    await database.customStatement('PRAGMA user_version = 4');
  }

  /// Turns the open database back into the version 3 layout.
  Future<void> removeVersion4(RescueMeshDatabase database) async {
    await removeVersion5(database);
    for (final statement in [
      'DROP TRIGGER outbound_state_proof_insert',
      'DROP TRIGGER outbound_state_proof_update',
      'DROP TABLE message_receipts',
      'ALTER TABLE outbound_messages DROP COLUMN state_changed_at',
      'ALTER TABLE outbound_messages DROP COLUMN state_reason',
      'PRAGMA user_version = 3',
    ]) {
      await database.customStatement(statement);
    }
  }

  /// Turns the open database back into the version 2 layout.
  Future<void> removeVersion3(RescueMeshDatabase database) async {
    await removeVersion4(database);
    for (final statement in [
      'DROP TRIGGER incident_revisions_no_delete',
      'DROP INDEX idx_outbound_incident',
      'DROP TABLE logical_clocks',
      'ALTER TABLE outbound_messages DROP COLUMN incident_id',
      'ALTER TABLE outbound_messages DROP COLUMN logical_counter',
      'ALTER TABLE incident_drafts DROP COLUMN incident_id',
      "CREATE TRIGGER incident_revisions_no_delete BEFORE DELETE ON incident_revisions BEGIN SELECT RAISE(ABORT, 'immutable'); END",
      'PRAGMA user_version = 2',
    ]) {
      await database.customStatement(statement);
    }
  }

  test('upgrades version 9', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).saveInbound(_message, now);
    await removeVersion10(original);
    await original.close();

    // What is here already came at least once.
    final upgraded = open();
    expect(
      await DriftRescueMeshLocalStore(
        upgraded,
      ).waysOf(keyId: 'key_1', messageId: 'msg_1'),
      [(arrivedAt: now, hopsMade: 0)],
    );
    await upgraded.close();
  });

  test('upgrades version 11', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion12(original);
    await original.close();

    final upgraded = open();
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    Future<void> insert(String state, String refusal, String at) =>
        upgraded.customStatement('''
          INSERT INTO sync_commands (message_id, account_id, organisation_id,
            subject, payload_type, envelope_json, payload_json, number,
            written_at, expires_at, state, refusal, received_at)
          VALUES ('msg', '', '', '', '', '', '', 1, '', '', '$state', $refusal,
            $at)
        ''');
    // "Received" needs the time that the server signed.
    await expectLater(insert('received', 'NULL', 'NULL'), throwsA(anything));
    await expectLater(insert('queued', 'NULL', "'2026'"), throwsA(anything));
    await expectLater(insert('refused', 'NULL', 'NULL'), throwsA(anything));
    await insert('received', 'NULL', "'2026'");
    await upgraded.close();
  });

  test('upgrades version 12', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    // What the person decided stays. That an organisation blocked the phone is
    // something else, and only a signed record says it.
    await original.customStatement(
      'INSERT INTO trusted_devices '
      '(device_id, public_key, trust_state, decided_at, seen_at) '
      "VALUES ('dev_a', 'key', 'compared', '2026-08-05T09:00:00.000Z', "
      "'2026-08-05T09:00:00.000Z')",
    );
    await removeVersion13(original);
    await original.close();

    final upgraded = open();
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    final known = StoredKnownPhones(upgraded);
    expect((await known.load()).single.trust, PhoneTrust.compared);
    expect(await known.loadWithdrawn(), isEmpty);
    await blockForEverybody(upgraded, 'dev_a');
    expect(await known.loadWithdrawn(), {'dev_a'});
    await upgraded.close();
  });

  test('waits for another one that has it open', () async {
    final first = open();
    await first.customStatement('BEGIN IMMEDIATE');
    final second = open();
    final waits = await second.customSelect('PRAGMA busy_timeout').getSingle();
    expect(waits.data.values.single, 5000);
    await first.customStatement('COMMIT');
    await second.close();
    await first.close();
  });

  test('upgrades version 10, also when an upgrade was interrupted', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).saveInbound(_message, now);
    await removeVersion11(original);
    await original.customStatement(
      'CREATE TABLE described_files (attachment_id TEXT PRIMARY KEY NOT NULL '
      'REFERENCES evidence_attachments(attachment_id) ON DELETE CASCADE, '
      'variant TEXT NOT NULL, message_id TEXT NOT NULL UNIQUE)',
    );
    await original.close();

    final upgraded = open();
    final counts = await readStorageCounts(upgraded, now);
    expect((counts.schemaVersion, counts.carriedFiles), (14, 0));
    expect(await DriftRescueMeshLocalStore(upgraded).inboundCount(), 1);
    await upgraded.customStatement(
      'INSERT INTO carried_files (signature_key_id, message_id, file_name) '
      "SELECT signature_key_id, message_id, 'a' FROM inbound_messages",
    );
    // Nothing about a file stays without its message.
    await upgraded.customStatement('DELETE FROM inbound_messages');
    expect(
      await upgraded.customSelect('SELECT * FROM carried_files').get(),
      isEmpty,
    );
    await upgraded.close();
  });

  test('upgrades version 8', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).saveInbound(_message, now);
    await removeVersion9(original);
    await original.close();

    final upgraded = open();
    final row = await upgraded
        .customSelect('SELECT bytes, hops_made FROM inbound_messages')
        .getSingle();
    expect(
      row.read<int>('bytes'),
      _message.envelopeJson.length + _message.payloadJson.length,
    );
    expect(row.read<int>('hops_made'), 0);
    // The list must not read the messages themselves.
    final plan = await upgraded
        .customSelect(
          'EXPLAIN QUERY PLAN '
          'SELECT priority, bytes, hops_made FROM inbound_messages',
        )
        .getSingle();
    expect(plan.read<String>('detail'), contains('idx_inbound_list'));
    await upgraded.close();
  });

  test('upgrades version 7, also when an upgrade was interrupted', () async {
    final original = open();
    final store = DriftRescueMeshLocalStore(original);
    await store.enqueueOutbound(_message, now);
    await store.saveInbound(_message, now);
    await removeVersion8(original);
    await original.customStatement(
      'ALTER TABLE outbound_messages ADD COLUMN sealed_envelope_json TEXT',
    );
    await original.close();

    final upgraded = open();
    final upgradedStore = DriftRescueMeshLocalStore(upgraded);
    expect((await upgradedStore.dueOutbound(now)).single.envelopeId, 'env_1');
    // The same message is known, also from another envelope.
    expect(await upgradedStore.saveInbound(_message, now), isFalse);
    expect(await upgradedStore.inboundCount(), 1);
    await upgradedStore.countRefusedMessage('tooOld', now);
    await upgraded.close();
  });

  test('upgrades version 6', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion7(original);
    await original.close();

    final upgraded = open();
    final phones = StoredKnownPhones(upgraded);
    expect(await phones.load(), isEmpty);
    await phones.countRefusal(Refusal.silent);
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    await upgraded.close();
  });

  test('upgrades version 5', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion6(original);
    await original.close();

    final upgraded = open();
    expect(await UnsignedIncidents(upgraded).all(), isEmpty);
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    await upgraded.close();
  });

  test('upgrades version 4', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion5(original);
    await original.close();

    final upgraded = open();
    await BatteryLog(upgraded).record(percent: 50, isCharging: false, now: now);
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    await upgraded.close();
  });

  test('upgrades version 3, also when an upgrade was interrupted', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion4(original);
    await original.customStatement(
      'ALTER TABLE outbound_messages ADD COLUMN state_changed_at TEXT',
    );
    await original.close();

    final upgraded = open();
    final store = DriftRescueMeshLocalStore(upgraded);
    expect((await store.dueOutbound(now)).single.envelopeId, 'env_1');
    expect(await store.incidentReceipts(), isEmpty);
    await expectLater(
      upgraded.customStatement(
        "UPDATE outbound_messages SET receipt_state = 'received'",
      ),
      throwsA(anything),
    );
    await upgraded.close();
  });

  test('upgrades version 2, also when an upgrade was interrupted', () async {
    final original = open();
    final store = DriftRescueMeshLocalStore(original);
    await store.enqueueOutbound(_message, now);
    await store.appendRevision(_revision);
    await removeVersion3(original);
    // The app was closed after the first new column was added.
    await original.customStatement(
      'ALTER TABLE outbound_messages ADD COLUMN incident_id TEXT',
    );
    await original.close();

    final upgraded = open();
    final upgradedStore = DriftRescueMeshLocalStore(upgraded);
    final queued = await upgradedStore.dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');
    expect(await upgradedStore.revisionsForIncident('inc_1'), hasLength(1));
    expect(await upgradedStore.nextLogicalCounter('dev_1'), 1);
    await expectLater(
      upgraded.customStatement('DELETE FROM incident_revisions'),
      throwsA(anything),
    );
    await upgraded.close();
  });

  test('upgrades version 1 without losing queued reports', () async {
    final original = open();
    await DriftRescueMeshLocalStore(original).enqueueOutbound(_message, now);
    await removeVersion3(original);
    for (final table in [
      'evidence_variants',
      'evidence_attachments',
      'incident_drafts',
    ]) {
      await original.customStatement('DROP TABLE $table');
    }
    await original.customStatement('PRAGMA user_version = 1');
    await original.close();

    final upgraded = open();
    final queued = await DriftRescueMeshLocalStore(upgraded).dueOutbound(now);
    expect(queued.single.envelopeId, 'env_1');

    final evidence = DriftEvidenceStore(upgraded);
    await evidence.upsertDraft(draftId: 'drf_1', draftJson: '{}', now: now);
    expect((await evidence.editingDrafts()).single.draftId, 'drf_1');
    await upgraded.close();
  });

  group('evidence records', () {
    late RescueMeshDatabase database;
    late DriftEvidenceStore store;

    setUp(() {
      database = RescueMeshDatabase.memory();
      store = DriftEvidenceStore(database);
    });
    tearDown(() => database.close());

    test('requires an existing draft', () async {
      await expectLater(
        store.insertAttachment(_attachment('att_1', 'drf_missing')),
        throwsA(anything),
      );
      expect(await store.allFileNames(), isEmpty);
    });

    test('counts usage per report and in total', () async {
      for (final id in ['drf_1', 'drf_2']) {
        await store.upsertDraft(draftId: id, draftJson: '{}', now: now);
      }
      await store.insertAttachment(_attachment('att_1', 'drf_1'));
      await store.insertAttachment(_attachment('att_2', 'drf_1'));
      await store.insertAttachment(_attachment('att_3', 'drf_2'));

      final usage = await store.usage('drf_1');

      expect(usage.draftFileCount, 2);
      expect(usage.draftBytes, 200);
      expect(usage.totalBytes, 300);
    });

    test('a saved report can no longer be edited as a draft', () async {
      await store.upsertDraft(draftId: 'drf_1', draftJson: '{"a":1}', now: now);
      await store.markDraftSaved('drf_1', incidentId: 'inc_1', now: now);
      await store.upsertDraft(draftId: 'drf_1', draftJson: '{"a":2}', now: now);

      expect(await store.editingDrafts(), isEmpty);
      final row = await database
          .customSelect('SELECT draft_json FROM incident_drafts')
          .getSingle();
      expect(row.read<String>('draft_json'), '{"a":1}');
      await expectLater(
        store.markDraftSaved('drf_1', incidentId: 'inc_2', now: now),
        throwsA(isA<StateError>()),
      );
    });
  });
}

EvidenceAttachmentRecord _attachment(String id, String draftId) {
  return EvidenceAttachmentRecord(
    attachmentId: id,
    draftId: draftId,
    kind: 'photo',
    origin: 'capturedInApp',
    displayName: 'photo.jpg',
    addedAt: DateTime.utc(2026, 8, 7, 12),
    variants: [
      EvidenceVariantRecord(
        variant: 'original',
        mimeType: 'image/jpeg',
        byteLength: 60,
        storedLength: 100,
        contentHash: 'sha256:test',
        fileName: '$id.original.rmev',
        fileKey: Uint8List(32),
      ),
    ],
  );
}

final _revision = IncidentRevisionDraft(
  revisionId: 'rev_1',
  incidentId: 'inc_1',
  revisionNumber: 1,
  actorId: 'dev_1',
  payloadHash: 'hash',
  revisionJson: '{}',
  createdAt: DateTime.utc(2026, 8, 7),
);

final _message = StoredMessageDraft(
  envelopeId: 'env_1',
  messageId: 'msg_1',
  schemaVersion: 'rescuemesh.message-envelope.v1',
  payloadType: 'incident.report.created.v1',
  priority: 'critical',
  audienceType: 'organisation',
  hopLimit: 4,
  payloadHash: 'hash',
  signatureKeyId: 'key_1',
  encryptionMode: 'xchacha20-poly1305',
  receiptState: 'queued',
  expiresAt: DateTime.utc(2026, 8, 9),
  envelopeJson: '{}',
  payloadJson: '{}',
);
