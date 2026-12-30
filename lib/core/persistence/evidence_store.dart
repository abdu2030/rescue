import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryRow, TableUpdate, Variable;

import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import 'local_database.dart';

class IncidentDraftRecord {
  const IncidentDraftRecord({
    required this.draftId,
    required this.draftJson,
    required this.updatedAt,
  });

  final String draftId;
  final String draftJson;
  final DateTime updatedAt;
}

class EvidenceAttachmentRecord {
  const EvidenceAttachmentRecord({
    required this.attachmentId,
    required this.draftId,
    required this.kind,
    required this.origin,
    required this.displayName,
    required this.addedAt,
    required this.variants,
  });

  final String attachmentId;
  final String draftId;
  final String kind;
  final String origin;
  final String displayName;
  final DateTime addedAt;
  final List<EvidenceVariantRecord> variants;
}

class EvidenceVariantRecord {
  const EvidenceVariantRecord({
    required this.variant,
    required this.mimeType,
    required this.byteLength,
    required this.storedLength,
    required this.contentHash,
    required this.fileName,
    required this.fileKey,
    this.width,
    this.height,
  });

  final String variant;
  final String mimeType;
  final int byteLength;
  final int storedLength;
  final String contentHash;
  final String fileName;

  /// Random per-file key. Deleting the row makes the file unreadable even if
  /// its bytes survive on flash storage.
  final Uint8List fileKey;
  final int? width;
  final int? height;
}

class EvidenceUsage {
  const EvidenceUsage({
    required this.draftFileCount,
    required this.draftBytes,
    required this.totalBytes,
  });

  final int draftFileCount;
  final int draftBytes;
  final int totalBytes;
}

/// The copy of a file that other phones get: the smaller one when there is one.
/// It comes last in the alphabet.
const travellingVariant = '''
  SELECT max(variant) FROM evidence_variants
  WHERE attachment_id = file.attachment_id
    AND variant IN ('original', 'transfer')
''';

/// A photo or recording of a report, and the message that describes it.
typedef EvidenceOfIncident = ({
  String kind,

  /// Of the copy that travels.
  int byteLength,

  /// Null until the report itself is on another phone.
  String? messageId,
});

abstract interface class IncidentDraftRepository {
  /// Creates or updates a draft that is still being edited.
  Future<void> upsertDraft({
    required String draftId,
    required String draftJson,
    required DateTime now,
  });

  /// Drafts that were not submitted, the last changed first.
  Future<List<IncidentDraftRecord>> editingDrafts();

  /// Closes the draft and links it to the incident made from it. Throws when it
  /// already has one, so that a report cannot be queued twice.
  Future<void> markDraftSaved(
    String draftId, {
    required String incidentId,
    required DateTime now,
  });

  /// Reports that earlier versions saved without placing them in the outbox.
  Future<List<IncidentDraftRecord>> savedDraftsWithoutIncident();

  /// Deletes abandoned drafts and returns the evidence file names they owned.
  Future<List<String>> deleteEditingDraftsBefore(DateTime cutoff);

  /// Deletes the draft that [incidentId] was made from and returns the evidence
  /// file names it owned. Without their keys the files are unreadable.
  Future<List<String>> deleteDraftOfIncident(String incidentId);

  /// When the person began to write each report.
  Future<Map<String, DateTime>> startTimesByIncident();
}

abstract interface class EvidenceAttachmentRepository {
  Future<void> insertAttachment(EvidenceAttachmentRecord attachment);

  Future<void> addVariant(String attachmentId, EvidenceVariantRecord variant);

  Future<EvidenceAttachmentRecord?> attachment(String attachmentId);

  Future<List<EvidenceAttachmentRecord>> attachmentsForDraft(String draftId);

  /// Deletes the attachment and returns the file names it owned.
  Future<List<String>> deleteAttachment(String attachmentId);

  Future<EvidenceUsage> usage(String draftId);

  Future<Set<String>> allFileNames();

  /// The photos and recordings of each report, in the order of the person.
  Future<Map<String, List<EvidenceOfIncident>>> evidenceByIncident();

  /// Reports with evidence that were cancelled or refused before [cutoff].
  Future<List<String>> closedIncidentsWithEvidence(DateTime cutoff);

  /// Deletes the evidence and its keys. The report itself stays.
  Future<void> deleteEvidenceOfIncident(String incidentId);
}

class DriftEvidenceStore
    implements IncidentDraftRepository, EvidenceAttachmentRepository {
  DriftEvidenceStore(this.database);

  final RescueMeshDatabase database;

  @override
  Future<void> upsertDraft({
    required String draftId,
    required String draftJson,
    required DateTime now,
  }) async {
    final timestamp = _encodeDate(now);
    await database.customStatement(
      '''
        INSERT INTO incident_drafts (
          draft_id, status, draft_json, created_at, updated_at
        ) VALUES (?, 'editing', ?, ?, ?)
        ON CONFLICT(draft_id) DO UPDATE SET
          draft_json = excluded.draft_json,
          updated_at = excluded.updated_at
        WHERE incident_drafts.status = 'editing'
      ''',
      [draftId, draftJson, timestamp, timestamp],
    );
    database.notifyUpdates({const TableUpdate('incident_drafts')});
  }

  @override
  Future<List<IncidentDraftRecord>> editingDrafts() async {
    final rows = await database.customSelect('''
      SELECT * FROM incident_drafts
      WHERE status = 'editing'
      ORDER BY updated_at DESC
    ''').get();
    return rows.map(_draft).toList(growable: false);
  }

  @override
  Future<void> markDraftSaved(
    String draftId, {
    required String incidentId,
    required DateTime now,
  }) async {
    final changed = await database.customUpdate(
      '''
        UPDATE incident_drafts
        SET status = 'saved', incident_id = ?, updated_at = ?
        WHERE draft_id = ? AND incident_id IS NULL
      ''',
      variables: [
        Variable.withString(incidentId),
        Variable.withString(_encodeDate(now)),
        Variable.withString(draftId),
      ],
    );
    if (changed != 1) {
      throw StateError('Draft $draftId is not available to save.');
    }
  }

  @override
  Future<List<IncidentDraftRecord>> savedDraftsWithoutIncident() async {
    final rows = await database.customSelect('''
      SELECT * FROM incident_drafts
      WHERE status = 'saved' AND incident_id IS NULL
      ORDER BY updated_at
    ''').get();
    return rows.map(_draft).toList(growable: false);
  }

  @override
  Future<List<String>> deleteEditingDraftsBefore(DateTime cutoff) =>
      _deleteDrafts(
        "status = 'editing' AND updated_at < ?",
        _encodeDate(cutoff),
      );

  @override
  Future<List<String>> deleteDraftOfIncident(String incidentId) =>
      _deleteDrafts('incident_id = ?', incidentId);

  Future<List<String>> _deleteDrafts(String condition, String value) {
    final variables = [Variable.withString(value)];
    return database.transaction(() async {
      final rows = await database.customSelect('''
        SELECT v.file_name FROM evidence_variants v
        JOIN evidence_attachments a ON a.attachment_id = v.attachment_id
        WHERE a.draft_id IN (
          SELECT draft_id FROM incident_drafts WHERE $condition
        )
      ''', variables: variables).get();
      await database.customUpdate(
        'DELETE FROM incident_drafts WHERE $condition',
        variables: variables,
      );
      return _fileNames(rows);
    });
  }

  @override
  Future<Map<String, DateTime>> startTimesByIncident() async {
    final rows = await database.customSelect('''
      SELECT incident_id, created_at FROM incident_drafts
      WHERE incident_id IS NOT NULL
    ''').get();
    return {
      for (final row in rows)
        row.read<String>('incident_id'): DateTime.parse(
          row.read<String>('created_at'),
        ).toUtc(),
    };
  }

  @override
  Future<void> insertAttachment(EvidenceAttachmentRecord attachment) {
    return database.transaction(() async {
      await database.customStatement(
        '''
          INSERT INTO evidence_attachments (
            attachment_id, draft_id, kind, origin, display_name, added_at
          ) VALUES (?, ?, ?, ?, ?, ?)
        ''',
        [
          attachment.attachmentId,
          attachment.draftId,
          attachment.kind,
          attachment.origin,
          attachment.displayName,
          _encodeDate(attachment.addedAt),
        ],
      );
      for (final variant in attachment.variants) {
        await addVariant(attachment.attachmentId, variant);
      }
    });
  }

  @override
  Future<void> addVariant(String attachmentId, EvidenceVariantRecord variant) {
    return database.customStatement(
      '''
        INSERT INTO evidence_variants (
          attachment_id, variant, mime_type, byte_length, stored_length,
          content_hash, file_name, file_key, width, height
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        attachmentId,
        variant.variant,
        variant.mimeType,
        variant.byteLength,
        variant.storedLength,
        variant.contentHash,
        variant.fileName,
        variant.fileKey,
        variant.width,
        variant.height,
      ],
    );
  }

  @override
  Future<EvidenceAttachmentRecord?> attachment(String attachmentId) async {
    final attachments = await _attachmentsWhere(
      'attachment_id = ?',
      attachmentId,
    );
    return attachments.isEmpty ? null : attachments.single;
  }

  @override
  Future<List<EvidenceAttachmentRecord>> attachmentsForDraft(String draftId) {
    return _attachmentsWhere('draft_id = ?', draftId);
  }

  @override
  Future<List<String>> deleteAttachment(String attachmentId) {
    final variables = [Variable.withString(attachmentId)];
    return database.transaction(() async {
      final rows = await database
          .customSelect(
            'SELECT file_name FROM evidence_variants WHERE attachment_id = ?',
            variables: variables,
          )
          .get();
      await database.customUpdate(
        'DELETE FROM evidence_attachments WHERE attachment_id = ?',
        variables: variables,
      );
      return _fileNames(rows);
    });
  }

  @override
  Future<EvidenceUsage> usage(String draftId) async {
    final row = await database
        .customSelect(
          '''
        SELECT
          (SELECT count(*) FROM evidence_attachments WHERE draft_id = ?1)
            AS draft_files,
          (SELECT coalesce(sum(v.stored_length), 0) FROM evidence_variants v
            JOIN evidence_attachments a ON a.attachment_id = v.attachment_id
            WHERE a.draft_id = ?1) AS draft_bytes,
          (SELECT coalesce(sum(stored_length), 0) FROM evidence_variants)
            AS total_bytes
      ''',
          variables: [Variable.withString(draftId)],
        )
        .getSingle();
    return EvidenceUsage(
      draftFileCount: row.read<int>('draft_files'),
      draftBytes: row.read<int>('draft_bytes'),
      totalBytes: row.read<int>('total_bytes'),
    );
  }

  @override
  Future<Set<String>> allFileNames() async {
    final rows = await database
        .customSelect('SELECT file_name FROM evidence_variants')
        .get();
    return _fileNames(rows).toSet();
  }

  @override
  Future<Map<String, List<EvidenceOfIncident>>> evidenceByIncident() async {
    final rows = await database.customSelect('''
      SELECT draft.incident_id, file.kind, copy.byte_length, done.message_id
      FROM evidence_attachments AS file
      JOIN incident_drafts AS draft ON draft.draft_id = file.draft_id
      JOIN evidence_variants AS copy
        ON copy.attachment_id = file.attachment_id
        AND copy.variant = ($travellingVariant)
      LEFT JOIN described_files AS done
        ON done.attachment_id = file.attachment_id
      WHERE draft.incident_id IS NOT NULL
      ORDER BY file.added_at, file.attachment_id
    ''').get();
    final files = <String, List<EvidenceOfIncident>>{};
    for (final row in rows) {
      (files[row.read<String>('incident_id')] ??= []).add((
        kind: row.read('kind'),
        byteLength: row.read('byte_length'),
        messageId: row.readNullable('message_id'),
      ));
    }
    return files;
  }

  @override
  Future<List<String>> closedIncidentsWithEvidence(DateTime cutoff) async {
    // A refused correction does not close a report.
    final rows = await database
        .customSelect(
          '''
        SELECT DISTINCT d.incident_id FROM incident_drafts d
        JOIN evidence_attachments a ON a.draft_id = d.draft_id
        JOIN outbound_messages m ON m.incident_id = d.incident_id
        WHERE (m.payload_type = ?1 AND m.queued_at < ?2)
          OR (m.payload_type = ?3 AND m.receipt_state = ?4 AND EXISTS (
            SELECT 1 FROM message_receipts r
            WHERE r.message_id = m.message_id AND r.state = ?4
              AND r.received_at < ?2
          ))
      ''',
          variables: [
            Variable.withString(PayloadType.incidentCancelled),
            Variable.withString(_encodeDate(cutoff)),
            Variable.withString(PayloadType.reportCreated),
            Variable.withString(ReceiptState.rejected.name),
          ],
        )
        .get();
    return [for (final row in rows) row.read<String>('incident_id')];
  }

  @override
  Future<void> deleteEvidenceOfIncident(String incidentId) {
    return database.customUpdate(
      '''
        DELETE FROM evidence_attachments WHERE draft_id IN (
          SELECT draft_id FROM incident_drafts WHERE incident_id = ?
        )
      ''',
      variables: [Variable.withString(incidentId)],
    );
  }

  Future<List<EvidenceAttachmentRecord>> _attachmentsWhere(
    String condition,
    String value,
  ) async {
    final rows = await database
        .customSelect(
          '''
        SELECT * FROM evidence_attachments
        WHERE $condition
        ORDER BY added_at, attachment_id
      ''',
          variables: [Variable.withString(value)],
        )
        .get();

    return [
      for (final row in rows)
        EvidenceAttachmentRecord(
          attachmentId: row.read<String>('attachment_id'),
          draftId: row.read<String>('draft_id'),
          kind: row.read<String>('kind'),
          origin: row.read<String>('origin'),
          displayName: row.read<String>('display_name'),
          addedAt: DateTime.parse(row.read<String>('added_at')).toUtc(),
          variants: await _variants(row.read<String>('attachment_id')),
        ),
    ];
  }

  Future<List<EvidenceVariantRecord>> _variants(String attachmentId) async {
    final rows = await database
        .customSelect(
          'SELECT * FROM evidence_variants WHERE attachment_id = ?',
          variables: [Variable.withString(attachmentId)],
        )
        .get();
    return rows.map(_variant).toList(growable: false);
  }
}

IncidentDraftRecord _draft(QueryRow row) {
  return IncidentDraftRecord(
    draftId: row.read<String>('draft_id'),
    draftJson: row.read<String>('draft_json'),
    updatedAt: DateTime.parse(row.read<String>('updated_at')).toUtc(),
  );
}

EvidenceVariantRecord _variant(QueryRow row) {
  return EvidenceVariantRecord(
    variant: row.read<String>('variant'),
    mimeType: row.read<String>('mime_type'),
    byteLength: row.read<int>('byte_length'),
    storedLength: row.read<int>('stored_length'),
    contentHash: row.read<String>('content_hash'),
    fileName: row.read<String>('file_name'),
    fileKey: row.read<Uint8List>('file_key'),
    width: row.readNullable<int>('width'),
    height: row.readNullable<int>('height'),
  );
}

List<String> _fileNames(List<QueryRow> rows) {
  return rows
      .map((row) => row.read<String>('file_name'))
      .toList(growable: false);
}

String _encodeDate(DateTime dateTime) => dateTime.toUtc().toIso8601String();
