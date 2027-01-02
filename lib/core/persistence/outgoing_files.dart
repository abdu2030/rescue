import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../identifiers/opaque_id.dart';
import '../protocol/attached_file.dart';
import '../protocol/canonical_json.dart';
import '../protocol/incident_payload.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../protocol/sender_quota.dart';
import '../security/encrypted_file_codec.dart';
import '../security/envelope_signing.dart';
import '../security/sealed_payload.dart';
import 'evidence_store.dart';
import 'file_pieces.dart';
import 'outgoing_messages.dart';
import 'repositories.dart';

/// The photos and recordings of this phone, on their way to others.
///
/// They are encrypted already, each with a key of its own. So a phone gets the
/// stored file as it is, and only the coordination centre gets the key.
class OutgoingFiles {
  OutgoingFiles({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    required CentreKey? centreKey,
    required Directory directory,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _centreKey = centreKey,
       _directory = directory,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final CentreKey? _centreKey;
  final Directory _directory;
  final DateTime Function() _clock;

  Future<void>? _describing;

  /// Files that could not be read. The next start of the app tries again.
  final _unreadable = <String>{};

  /// Signs a description of each file whose report another phone has. The report
  /// always goes first.
  Future<void> describeNew() =>
      _describing ??= _describeAll().whenComplete(() => _describing = null);

  Future<void> _describeAll() async {
    final key = _centreKey;
    // Nobody could open them.
    if (key == null) return;
    for (final row in await _undescribed()) {
      final id = row.read<String>('attachment_id');
      if (_unreadable.contains(id)) continue;
      try {
        await _describe(row, key);
      } on Object catch (error) {
        _unreadable.add(id);
        developer.log(
          'A file could not be prepared for other phones',
          name: 'rescuemesh.storage',
          error: error.runtimeType,
        );
      }
    }
  }

  Future<void> _describe(QueryRow row, CentreKey key) async {
    final attachmentId = row.read<String>('attachment_id');
    final incidentId = row.read<String>('incident_id');
    final variant = row.read<String>('variant');
    final file = await describeFile(
      File(p.join(_directory.path, row.read<String>('file_name'))),
    );
    final nodeId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(nodeId);
    final now = _clock().toUtc();
    final report = MessagePriority.values.byName(row.read('priority'));
    final reportEnds = DateTime.parse(row.read('expires_at'));
    if (!reportEnds.isAfter(now)) return;
    final longest = now.add(incidentLifetime);

    final (:envelope, :payload) = await sealFor(
      key,
      signer: _signer,
      content: EnvelopeContent(
        envelopeId: newOpaqueId('env'),
        messageId: newOpaqueId('msg'),
        createdAt: now,
        // Nobody needs the file for longer than its report.
        expiresAt: reportEnds.isBefore(longest) ? reportEnds : longest,
        nodeId: nodeId,
        logicalCounter: counter,
        // A file never counts as much as the report itself.
        priority: report.index <= MessagePriority.urgent.index
            ? MessagePriority.normal
            : MessagePriority.low,
        trustLevel: SenderTrustLevel.guest,
        isExercise: _isExercise(row.read('envelope_json')),
        audience: {'type': 'incident', 'incidentId': incidentId},
        hopLimit: SenderQuota.hops,
        payloadType: PayloadType.attachmentAdded,
        payloadHash: '',
        encryption: unsealedEncryption,
      ).toJson(),
      payload: {
        'incidentId': incidentId,
        'attachmentId': attachmentId,
        'variant': variant,
        'format': encryptedFileFormat,
        'key': base64UrlOf(row.read<Uint8List>('file_key')),
      },
      readable: file.toJson(),
    );
    await _store.database.transaction(() async {
      // The report may have been cancelled in the meantime.
      final isNeeded = (await _undescribed()).any(
        (row) => row.read<String>('attachment_id') == attachmentId,
      );
      if (!isNeeded) return;
      await _store.database.customStatement(
        'INSERT OR REPLACE INTO described_files VALUES (?, ?, ?)',
        [attachmentId, variant, envelope.messageId],
      );
      await _store.enqueueOutbound(
        StoredMessageDraft(
          envelopeId: envelope.envelopeId,
          messageId: envelope.messageId,
          schemaVersion: envelopeSchemaVersion,
          payloadType: envelope.payloadType,
          priority: envelope.priority.name,
          audienceType: 'incident',
          audienceId: incidentId,
          hopLimit: envelope.hopLimit,
          payloadHash: payloadHashOf(payload),
          signatureKeyId: envelope.signature.keyId,
          encryptionMode: envelope.encryptionMode,
          receiptState: ReceiptState.queued.name,
          expiresAt: envelope.expiresAt,
          envelopeJson: canonicalizeJson(envelope.toJson()),
          payloadJson: canonicalizeJson(payload),
          incidentId: incidentId,
          logicalCounter: counter,
        ),
        now,
      );
    });
  }

  static bool _isExercise(String envelopeJson) => MessageEnvelope.fromJson(
    jsonDecode(envelopeJson) as Map<String, Object?>,
  ).isExercise;

  Future<List<QueryRow>> _undescribed() => _store.database
      .customSelect(
        '''
        SELECT file.attachment_id, copy.variant, copy.file_name, copy.file_key,
          report.incident_id, report.priority, report.expires_at,
          report.envelope_json
        FROM evidence_attachments AS file
        JOIN incident_drafts AS draft ON draft.draft_id = file.draft_id
        JOIN outbound_messages AS report
          ON report.incident_id = draft.incident_id
          AND report.payload_type = ?1
        JOIN evidence_variants AS copy
          ON copy.attachment_id = file.attachment_id
          AND copy.variant = ($travellingVariant)
        WHERE report.receipt_state IN ($_arrivedStates)
          AND report.expires_at > ?2
          AND NOT EXISTS (
            SELECT 1 FROM described_files AS done
            JOIN outbound_messages AS message
              ON message.message_id = done.message_id
            WHERE done.attachment_id = file.attachment_id
          )
        ORDER BY report.queued_at, file.added_at, file.attachment_id
      ''',
        variables: [
          Variable.withString(PayloadType.reportCreated),
          Variable.withString(_clock().toUtc().toIso8601String()),
        ],
      )
      .get();

  /// The report is on another phone. After a cancellation it has another state.
  static final _arrivedStates = [
    ReceiptState.relayed,
    ReceiptState.uploaded,
    ReceiptState.received,
    ReceiptState.acknowledged,
    ReceiptState.verified,
  ].map((state) => "'${state.name}'").join(', ');

  static const _travelling =
      '''
    FROM described_files AS file
    JOIN outbound_messages AS message ON message.message_id = file.message_id
      AND NOT EXISTS (
        SELECT 1 FROM outbound_messages AS report
        WHERE report.incident_id = message.incident_id
          AND report.payload_type = '${PayloadType.reportCreated}'
          AND report.receipt_state = 'rejected'
      )
    JOIN evidence_variants AS copy
      ON copy.attachment_id = file.attachment_id AND copy.variant = file.variant
  ''';

  static final _travellingStates = travellingStates
      .map((state) => "'${state.name}'")
      .join(', ');

  /// Those that other phones may take, the most important first.
  Future<List<StoredFile>> load() async {
    final rows = await _store.database
        .customSelect(
          '''
          SELECT signature_key_id, message.message_id, stored_length
          $_travelling
          WHERE receipt_state IN ($_travellingStates) AND expires_at > ?
          ORDER BY $priorityRank, queued_at, message.message_id
        ''',
          variables: [Variable.withString(_clock().toUtc().toIso8601String())],
        )
        .get();
    return [
      for (final row in rows)
        (
          keyId: row.read('signature_key_id'),
          messageId: row.read('message_id'),
          bytes: row.read('stored_length'),
          pieces: AttachedFile.countFor(row.read('stored_length')),
        ),
    ];
  }

  /// Null when it is not a file of this phone, or when it may not leave any
  /// more.
  Future<Uint8List?> read({
    required String keyId,
    required String messageId,
    required int from,
    required int length,
  }) async {
    final row = await _store.database
        .customSelect(
          '''
          SELECT file_name $_travelling
          WHERE message.message_id = ? AND signature_key_id = ?
            AND receipt_state IN ($_travellingStates) AND expires_at > ?
        ''',
          variables: [
            Variable.withString(messageId),
            Variable.withString(keyId),
            Variable.withString(_clock().toUtc().toIso8601String()),
          ],
        )
        .getSingleOrNull();
    if (row == null) return null;
    return readPart(
      File(p.join(_directory.path, row.read<String>('file_name'))),
      from: from,
      length: length,
    );
  }
}
