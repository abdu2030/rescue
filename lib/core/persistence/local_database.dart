import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../security/database_key.dart';

/// The bundled SQLite library has no encryption support, so opening the database
/// would silently store protected data as plaintext.
class DatabaseEncryptionUnavailableException implements Exception {
  const DatabaseEncryptionUnavailableException();

  @override
  String toString() =>
      'DatabaseEncryptionUnavailableException: SQLCipher is not active.';
}

class RescueMeshDatabase extends GeneratedDatabase {
  RescueMeshDatabase(super.executor);

  factory RescueMeshDatabase.memory() {
    return RescueMeshDatabase(NativeDatabase.memory());
  }

  factory RescueMeshDatabase.openEncrypted({
    required DatabaseKey key,
    required File file,
  }) {
    final keyLiteral = key.sqlCipherLiteral;
    return RescueMeshDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: (database) => unlockSqlCipher(database, keyLiteral),
      ),
    );
  }

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async => _createSchema(),
    onUpgrade: (_, from, to) async {
      if (from < 2) {
        await _createEvidenceSchema();
      }
      if (from < 3) {
        await _createSignedOutboxSchema();
      }
      if (from < 4) {
        await _createReceiptSchema();
      }
      if (from < 5) {
        await _createBatterySchema();
      }
      if (from < 6) {
        await _createUnsignedSchema();
      }
      if (from < 7) {
        await _createSessionSchema();
      }
      if (from < 8) {
        await _createTransferSchema();
      }
      if (from < 9) {
        await _createRoomSchema();
      }
      if (from < 10) {
        await _createWaysSchema();
      }
      if (from < 11) {
        await _createFilesSchema();
      }
      if (from < 12) {
        await _createSyncSchema();
      }
      if (from < 13) {
        await _createRecordsSchema();
      }
      if (from < 14) {
        await _createMapsSchema();
      }
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
    },
  );

  Future<void> _createSchema() async {
    await _createTables();
    await _createIntegrityTriggers();
    await _createIndexes();
    await _createEvidenceSchema();
    await _createSignedOutboxSchema();
    await _createReceiptSchema();
    await _createBatterySchema();
    await _createUnsignedSchema();
    await _createSessionSchema();
    await _createTransferSchema();
    await _createRoomSchema();
    await _createWaysSchema();
    await _createFilesSchema();
    await _createSyncSchema();
    await _createRecordsSchema();
    await _createMapsSchema();
  }

  /// Added in schema version 14. What each file in the folder for maps is for, see
  /// `docs/protocol/map-packages-v1.md`.
  Future<void> _createMapsSchema() => customStatement('''
    CREATE TABLE IF NOT EXISTS saved_maps (
      area_id TEXT NOT NULL,
      state TEXT NOT NULL
        CHECK (
          state IN
            ('loading', 'active', 'earlier', 'damaged', 'returned', 'withdrawn')
        ),
      edition_json TEXT NOT NULL,
      file_name TEXT UNIQUE,
      bytes INTEGER NOT NULL CHECK (bytes > 0),
      loaded_bytes INTEGER NOT NULL DEFAULT 0
        CHECK (loaded_bytes BETWEEN 0 AND bytes),
      wish TEXT NOT NULL,
      is_retry INTEGER NOT NULL CHECK (is_retry IN (0, 1)),
      since TEXT NOT NULL,
      PRIMARY KEY (area_id, state),
      CHECK ((file_name IS NULL) = (state IN ('damaged', 'returned', 'withdrawn'))),
      CHECK (state NOT IN ('active', 'earlier') OR loaded_bytes = bytes)
    );
  ''');

  /// Added in schema version 13. What the server tells everybody, see
  /// `docs/protocol/public-records-v1.md`.
  Future<void> _createRecordsSchema() => customStatement('''
    CREATE TABLE IF NOT EXISTS public_records (
      subject TEXT PRIMARY KEY NOT NULL,
      payload_type TEXT NOT NULL,
      message TEXT NOT NULL,
      beginning INTEGER NOT NULL
    );
  ''');

  /// Added in schema version 12. For people who help an organisation, see
  /// `docs/protocol/synchronisation-v1.md`.
  Future<void> _createSyncSchema() async {
    // What this phone tells. Nothing counts as received without the time that
    // the server signed.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_commands (
        message_id TEXT PRIMARY KEY NOT NULL,
        account_id TEXT NOT NULL,
        organisation_id TEXT NOT NULL,
        region_id TEXT,
        subject TEXT NOT NULL,
        payload_type TEXT NOT NULL,
        envelope_json TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        number INTEGER NOT NULL CHECK (number >= 1),
        written_at TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        has_left INTEGER NOT NULL DEFAULT 0 CHECK (has_left IN (0, 1)),
        next_attempt_at TEXT,
        state TEXT NOT NULL DEFAULT 'queued'
          CHECK (state IN ('queued', 'received', 'refused')),
        refusal TEXT,
        received_at TEXT,
        CHECK ((state = 'received') = (received_at IS NOT NULL)),
        CHECK (state != 'refused' OR refusal IS NOT NULL)
      );
    ''');
    // What is new in an organisation, as the server sent it.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_subjects (
        organisation_id TEXT NOT NULL,
        subject TEXT NOT NULL,
        account_id TEXT NOT NULL,
        written_at TEXT NOT NULL,
        message TEXT NOT NULL,
        beginning INTEGER NOT NULL,
        PRIMARY KEY (organisation_id, subject)
      );
    ''');
  }

  /// Added in schema version 11. The files themselves are next to the database.
  Future<void> _createFilesSchema() async {
    // Which message describes a photo or recording of this phone.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS described_files (
        attachment_id TEXT PRIMARY KEY NOT NULL
          REFERENCES evidence_attachments(attachment_id) ON DELETE CASCADE,
        variant TEXT NOT NULL,
        message_id TEXT NOT NULL UNIQUE
      );
    ''');
    // How much of a file of somebody else is here and was checked.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS carried_files (
        signature_key_id TEXT NOT NULL,
        message_id TEXT NOT NULL,
        file_name TEXT NOT NULL UNIQUE,
        checked_pieces INTEGER NOT NULL DEFAULT 0 CHECK (checked_pieces >= 0),
        state TEXT NOT NULL DEFAULT 'open'
          CHECK (state IN ('open', 'complete', 'refused')),
        PRIMARY KEY (signature_key_id, message_id),
        FOREIGN KEY (signature_key_id, message_id)
          REFERENCES inbound_messages(signature_key_id, message_id)
          ON DELETE CASCADE
      );
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_inbound_files
      ON inbound_messages(received_at)
      WHERE payload_type = 'incident.attachment.added.v1';
    ''');
  }

  /// Added in schema version 10. It does not say which phone brought a message.
  Future<void> _createWaysSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS inbound_ways (
        signature_key_id TEXT NOT NULL,
        message_id TEXT NOT NULL,
        number INTEGER NOT NULL CHECK (number BETWEEN 1 AND 3),
        arrived_at TEXT NOT NULL,
        hops_made INTEGER NOT NULL CHECK (hops_made >= 0),
        PRIMARY KEY (signature_key_id, message_id, number),
        FOREIGN KEY (signature_key_id, message_id)
          REFERENCES inbound_messages(signature_key_id, message_id)
          ON DELETE CASCADE
      );
    ''');
    await customStatement('''
      INSERT OR IGNORE INTO inbound_ways
      SELECT signature_key_id, message_id, 1, received_at, hops_made
      FROM inbound_messages WHERE payload_type != 'message.receipt.v1';
    ''');
  }

  /// Added in schema version 9. The list of messages is read after every change,
  /// so everything about it is in an index. Reading the messages themselves
  /// takes more than twice as long.
  Future<void> _createRoomSchema() async {
    const number = 'INTEGER NOT NULL DEFAULT 0';
    await _addColumn('inbound_messages', 'bytes', number);
    await _addColumn('inbound_messages', 'hops_made', number);
    await customStatement('''
      UPDATE inbound_messages
      SET bytes = length(CAST(envelope_json AS BLOB))
          + length(CAST(payload_json AS BLOB)),
        hops_made = coalesce(json_extract(envelope_json, '\$.hopsMade'), 0);
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_inbound_list ON inbound_messages(
        priority, payload_type, expires_at, received_at, signature_key_id,
        message_id, schema_version, envelope_id, hop_limit, hops_made,
        encryption_mode, audience_id, bytes
      );
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_inbound_audience
      ON inbound_messages(audience_id, payload_type);
    ''');
  }

  /// Added in schema version 8.
  Future<void> _createTransferSchema() async {
    // The locked copy, which is the only one that leaves this phone.
    await _addColumn('outbound_messages', 'sealed_envelope_json', 'TEXT');
    await _addColumn('outbound_messages', 'sealed_payload_json', 'TEXT');
    // A message is known by its number and the key that signed it. With the
    // number of the envelope alone, anybody could take the place of another
    // message before it arrives.
    await transaction(() async {
      await customStatement(
        'ALTER TABLE inbound_messages RENAME TO inbound_before',
      );
      await customStatement('''
        CREATE TABLE inbound_messages (
          envelope_id TEXT NOT NULL,
          message_id TEXT NOT NULL,
          schema_version TEXT NOT NULL,
          payload_type TEXT NOT NULL,
          priority TEXT NOT NULL,
          audience_type TEXT NOT NULL,
          audience_id TEXT,
          hop_limit INTEGER NOT NULL CHECK (hop_limit >= 0),
          payload_hash TEXT NOT NULL,
          signature_key_id TEXT NOT NULL,
          encryption_mode TEXT NOT NULL,
          receipt_state TEXT NOT NULL,
          received_at TEXT NOT NULL,
          expires_at TEXT NOT NULL,
          from_peer_id TEXT,
          envelope_json TEXT NOT NULL,
          payload_json TEXT NOT NULL,
          PRIMARY KEY (signature_key_id, message_id)
        );
      ''');
      await customStatement(
        'INSERT OR IGNORE INTO inbound_messages SELECT * FROM inbound_before',
      );
      await customStatement('DROP TABLE inbound_before');
    });
    await customStatement('''
      CREATE TABLE IF NOT EXISTS refused_messages (
        reason TEXT PRIMARY KEY NOT NULL
          CHECK (
            reason IN
              ('notValid', 'notAllowed', 'tooOld', 'revoked', 'full', 'failed')
          ),
        times INTEGER NOT NULL CHECK (times > 0),
        last_at TEXT NOT NULL
      );
    ''');
  }

  /// Added in schema version 7.
  Future<void> _createSessionSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS trusted_devices (
        device_id TEXT PRIMARY KEY NOT NULL,
        public_key TEXT NOT NULL,
        trust_state TEXT NOT NULL
          CHECK (trust_state IN ('compared', 'blocked', 'revoked')),
        decided_at TEXT NOT NULL,
        seen_at TEXT NOT NULL
      );
    ''');
    // One row for each reason, so that nobody can fill the phone with it.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS refused_sessions (
        reason TEXT PRIMARY KEY NOT NULL
          CHECK (
            reason IN
              ('otherVersion', 'notProven', 'blocked', 'silent', 'failed')
          ),
        times INTEGER NOT NULL CHECK (times > 0),
        last_at TEXT NOT NULL
      );
    ''');
  }

  /// Added in schema version 6.
  Future<void> _createUnsignedSchema() => customStatement('''
    CREATE TABLE IF NOT EXISTS unsigned_incidents (
      incident_id TEXT PRIMARY KEY NOT NULL,
      payload_type TEXT NOT NULL,
      priority TEXT NOT NULL,
      details_json TEXT NOT NULL,
      is_exercise INTEGER NOT NULL CHECK (is_exercise IN (0, 1)),
      hold_seconds INTEGER NOT NULL CHECK (hold_seconds >= 0),
      saved_at TEXT NOT NULL
    );
  ''');

  /// Added in schema version 5.
  Future<void> _createBatterySchema() => customStatement('''
    CREATE TABLE IF NOT EXISTS battery_samples (
      recorded_at TEXT PRIMARY KEY NOT NULL,
      percent INTEGER NOT NULL CHECK (percent BETWEEN 0 AND 100),
      is_charging INTEGER NOT NULL CHECK (is_charging IN (0, 1))
    );
  ''');

  /// Added in schema version 4. Every step can be repeated.
  Future<void> _createReceiptSchema() async {
    await _addColumn('outbound_messages', 'state_changed_at', 'TEXT');
    await _addColumn('outbound_messages', 'state_reason', 'TEXT');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS message_receipts (
        envelope_id TEXT PRIMARY KEY NOT NULL,
        message_id TEXT NOT NULL,
        incident_id TEXT,
        state TEXT NOT NULL CHECK (state IN ($_provenStates)),
        reason TEXT,
        signer_id TEXT NOT NULL,
        signed_at TEXT NOT NULL,
        received_at TEXT NOT NULL,
        envelope_json TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        UNIQUE (message_id, signer_id, state)
      );
    ''');
    for (final change in ['UPDATE', 'DELETE']) {
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS message_receipts_no_${change.toLowerCase()}
        BEFORE $change ON message_receipts
        BEGIN
          SELECT RAISE(ABORT, 'receipts are immutable');
        END;
      ''');
    }
    // The app must not claim more than somebody signed for, whatever code
    // writes the state.
    for (final change in ['INSERT', 'UPDATE']) {
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS outbound_state_proof_${change.toLowerCase()}
        BEFORE $change ON outbound_messages
        WHEN NEW.receipt_state IN ($_provenStates) AND NOT EXISTS (
          SELECT 1 FROM message_receipts
          WHERE message_id = NEW.message_id AND state = NEW.receipt_state
        )
        BEGIN
          SELECT RAISE(ABORT, 'this state needs a signed receipt');
        END;
      ''');
    }
  }

  static const _provenStates =
      "'relayed', 'uploaded', 'received', 'acknowledged', 'verified', 'rejected'";

  /// Added in schema version 3. Every step can be repeated, because the app may
  /// be closed before the new version number is stored.
  Future<void> _createSignedOutboxSchema() async {
    await _addColumn('outbound_messages', 'incident_id', 'TEXT');
    await _addColumn(
      'outbound_messages',
      'logical_counter',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _addColumn('incident_drafts', 'incident_id', 'TEXT');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS logical_clocks (
        node_id TEXT PRIMARY KEY NOT NULL,
        counter INTEGER NOT NULL CHECK (counter >= 1)
      );
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_outbound_incident
      ON outbound_messages(incident_id);
    ''');

    // History stays immutable once any other device could have seen it. Until
    // then the person who wrote the report may remove it completely.
    await customStatement(
      'DROP TRIGGER IF EXISTS incident_revisions_no_delete',
    );
    await customStatement('''
      CREATE TRIGGER incident_revisions_no_delete
      BEFORE DELETE ON incident_revisions
      WHEN NOT EXISTS (
        SELECT 1 FROM outbound_messages WHERE incident_id = OLD.incident_id
      ) OR EXISTS (
        SELECT 1 FROM outbound_messages
        WHERE incident_id = OLD.incident_id
          AND (receipt_state != 'cancelled' OR attempt_count > 0)
      )
      BEGIN
        SELECT RAISE(ABORT, 'incident revisions are immutable');
      END;
    ''');
  }

  Future<void> _addColumn(String table, String column, String type) async {
    final existing = await customSelect(
      'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
      variables: [Variable.withString(table), Variable.withString(column)],
    ).get();
    if (existing.isEmpty) {
      await customStatement('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  /// Added in schema version 2. Existing tables are left untouched.
  Future<void> _createEvidenceSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS incident_drafts (
        draft_id TEXT PRIMARY KEY NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('editing', 'saved')),
        draft_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS evidence_attachments (
        attachment_id TEXT PRIMARY KEY NOT NULL,
        draft_id TEXT NOT NULL
          REFERENCES incident_drafts(draft_id) ON DELETE CASCADE,
        kind TEXT NOT NULL,
        origin TEXT NOT NULL,
        display_name TEXT NOT NULL,
        added_at TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS evidence_variants (
        attachment_id TEXT NOT NULL
          REFERENCES evidence_attachments(attachment_id) ON DELETE CASCADE,
        variant TEXT NOT NULL
          CHECK (variant IN ('original', 'transfer', 'thumbnail')),
        mime_type TEXT NOT NULL,
        byte_length INTEGER NOT NULL CHECK (byte_length >= 0),
        stored_length INTEGER NOT NULL CHECK (stored_length >= 0),
        content_hash TEXT NOT NULL,
        file_name TEXT NOT NULL UNIQUE,
        file_key BLOB NOT NULL CHECK (length(file_key) = 32),
        width INTEGER,
        height INTEGER,
        PRIMARY KEY (attachment_id, variant)
      );
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_incident_drafts_status
      ON incident_drafts(status, updated_at);
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_evidence_attachments_draft
      ON evidence_attachments(draft_id, added_at);
    ''');
  }

  Future<void> _createTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS inbound_messages (
        envelope_id TEXT PRIMARY KEY NOT NULL,
        message_id TEXT NOT NULL,
        schema_version TEXT NOT NULL,
        payload_type TEXT NOT NULL,
        priority TEXT NOT NULL,
        audience_type TEXT NOT NULL,
        audience_id TEXT,
        hop_limit INTEGER NOT NULL CHECK (hop_limit >= 0),
        payload_hash TEXT NOT NULL,
        signature_key_id TEXT NOT NULL,
        encryption_mode TEXT NOT NULL,
        receipt_state TEXT NOT NULL,
        received_at TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        from_peer_id TEXT,
        envelope_json TEXT NOT NULL,
        payload_json TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS outbound_messages (
        envelope_id TEXT PRIMARY KEY NOT NULL,
        message_id TEXT NOT NULL,
        schema_version TEXT NOT NULL,
        payload_type TEXT NOT NULL,
        priority TEXT NOT NULL,
        audience_type TEXT NOT NULL,
        audience_id TEXT,
        hop_limit INTEGER NOT NULL CHECK (hop_limit >= 0),
        payload_hash TEXT NOT NULL,
        signature_key_id TEXT NOT NULL,
        encryption_mode TEXT NOT NULL,
        receipt_state TEXT NOT NULL,
        queued_at TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        next_attempt_at TEXT,
        attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
        envelope_json TEXT NOT NULL,
        payload_json TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS incident_revisions (
        revision_id TEXT PRIMARY KEY NOT NULL,
        incident_id TEXT NOT NULL,
        parent_revision_id TEXT,
        revision_number INTEGER NOT NULL CHECK (revision_number >= 1),
        organisation_id TEXT,
        actor_id TEXT NOT NULL,
        payload_hash TEXT NOT NULL,
        revision_json TEXT NOT NULL,
        created_at TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS audit_events (
        event_id TEXT PRIMARY KEY NOT NULL,
        event_type TEXT NOT NULL,
        actor_id TEXT NOT NULL,
        actor_role TEXT NOT NULL,
        organisation_id TEXT,
        incident_id TEXT,
        event_json TEXT NOT NULL,
        event_hash TEXT NOT NULL,
        previous_event_hash TEXT,
        occurred_at TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS peer_checkpoints (
        peer_id TEXT PRIMARY KEY NOT NULL,
        organisation_id TEXT,
        last_envelope_id TEXT,
        last_logical_counter INTEGER NOT NULL DEFAULT 0 CHECK (last_logical_counter >= 0),
        last_seen_at TEXT NOT NULL,
        trusted_until TEXT,
        checkpoint_json TEXT NOT NULL
      );
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_cursors (
        cursor_id TEXT PRIMARY KEY NOT NULL,
        scope_type TEXT NOT NULL,
        scope_id TEXT NOT NULL,
        direction TEXT NOT NULL,
        position TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        cursor_json TEXT NOT NULL
      );
    ''');
  }

  Future<void> _createIntegrityTriggers() async {
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS incident_revisions_no_update
      BEFORE UPDATE ON incident_revisions
      BEGIN
        SELECT RAISE(ABORT, 'incident revisions are immutable');
      END;
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS incident_revisions_no_delete
      BEFORE DELETE ON incident_revisions
      BEGIN
        SELECT RAISE(ABORT, 'incident revisions are immutable');
      END;
    ''');
  }

  Future<void> _createIndexes() async {
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_inbound_message_id
      ON inbound_messages(message_id);
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_outbound_queue
      ON outbound_messages(priority, queued_at, expires_at);
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_incident_revision_number
      ON incident_revisions(incident_id, revision_number);
    ''');
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_audit_scope
      ON audit_events(organisation_id, incident_id, occurred_at);
    ''');
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_sync_cursor_scope
      ON sync_cursors(scope_type, scope_id, direction);
    ''');
  }
}

/// Throws when the key does not match, or when the start of the file is damaged.
void unlockSqlCipher(sqlite.Database database, String keyLiteral) {
  database.execute('PRAGMA key = "$keyLiteral"');
  // The work in the background may still be closing the same file.
  database.execute('PRAGMA busy_timeout = 5000');

  // Plain SQLite ignores PRAGMA key without an error, so check explicitly.
  if (database.select('PRAGMA cipher_version').isEmpty) {
    throw const DatabaseEncryptionUnavailableException();
  }

  // The first read fails when the key does not match the file.
  database.select('SELECT count(*) FROM sqlite_master');
  database.execute('PRAGMA cipher_memory_security = ON');
  database.execute('PRAGMA temp_store = MEMORY');
  database.execute('PRAGMA foreign_keys = ON');
}
