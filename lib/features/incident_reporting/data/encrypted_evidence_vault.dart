import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/identifiers/opaque_id.dart';
import '../../../core/persistence/evidence_store.dart';
import '../../../core/security/encrypted_file_codec.dart';
import '../domain/entities/evidence_attachment.dart';
import '../domain/entities/evidence_policy.dart';
import '../domain/incident_reporting_services.dart';
import 'evidence_file_type.dart';
import 'evidence_media_processor.dart';

/// Stores evidence as individually encrypted files. Metadata and per-file keys
/// live in the encrypted database.
class EncryptedEvidenceVault implements EvidenceRepository {
  EncryptedEvidenceVault({
    required EvidenceAttachmentRepository records,
    required Directory evidenceDirectory,
    required Directory workDirectory,
    EvidenceMediaProcessor mediaProcessor =
        const DeviceEvidenceMediaProcessor(),
    EncryptedFileCodec codec = const EncryptedFileCodec(),
    EvidencePolicy policy = const EvidencePolicy(),
    Future<int?> Function()? freeBytes,
    DateTime Function() clock = DateTime.now,
  }) : _records = records,
       _directory = evidenceDirectory,
       _workDirectory = workDirectory,
       _media = mediaProcessor,
       _codec = codec,
       _policy = policy,
       _freeBytes = freeBytes,
       _clock = clock;

  final EvidenceAttachmentRepository _records;
  final Directory _directory;
  final Directory _workDirectory;
  final EvidenceMediaProcessor _media;
  final EncryptedFileCodec _codec;
  final EvidencePolicy _policy;
  final Future<int?> Function()? _freeBytes;
  final DateTime Function() _clock;

  /// Limit checks and writes run one at a time, so that two files cannot both
  /// pass a check that only has room for one.
  final _storing = _SerialQueue();

  /// Decoding media is memory-heavy, so low-end phones do one file at a time.
  final _deriving = _SerialQueue();

  /// Removes plaintext left by an interrupted capture, and encrypted files that
  /// no report refers to. Call once, before any capture starts.
  Future<void> cleanUp() async {
    if (await _workDirectory.exists()) {
      await _workDirectory.delete(recursive: true);
    }
    await _workDirectory.create(recursive: true);
    await _directory.create(recursive: true);

    final known = await _records.allFileNames();
    await for (final entry in _directory.list()) {
      if (entry is File && !known.contains(p.basename(entry.path))) {
        await _deleteQuietly(entry.path);
      }
    }
  }

  @override
  Future<List<EvidenceAttachment>> attachmentsFor(String draftId) async {
    final records = await _records.attachmentsForDraft(draftId);
    return records.map(_toEntity).toList(growable: false);
  }

  @override
  Stream<EvidenceAttachment> store(
    String draftId,
    CapturedEvidence captured,
  ) async* {
    try {
      final stored = await _storing.run(() => _storeFirst(draftId, captured));
      yield _toEntity(stored);

      // An oversized file was already compressed while it was being stored.
      final keepsOriginal =
          stored.variants.first.variant == EvidenceVariantKind.original.name;
      if (keepsOriginal && _policy.canCompress(captured.kind)) {
        final updated = await _deriving.run(
          () => _addDerivedVariants(stored.attachmentId, captured),
        );
        if (updated != null) yield _toEntity(updated);
      }
    } finally {
      await _deleteQuietly(captured.path);
    }
  }

  @override
  Future<void> remove(String attachmentId) async {
    // The rows hold the keys, so deleting them first makes the files unreadable
    // even if the app stops before the files are gone.
    final fileNames = await _records.deleteAttachment(attachmentId);
    for (final fileName in fileNames) {
      await _deleteQuietly(p.join(_directory.path, fileName));
    }
  }

  @override
  Future<Uint8List?> thumbnail(String attachmentId) async {
    final record = await _records.attachment(attachmentId);
    if (record == null) return null;
    for (final variant in record.variants) {
      if (variant.variant != EvidenceVariantKind.thumbnail.name) continue;
      try {
        return await _codec.decryptToBytes(
          sourcePath: p.join(_directory.path, variant.fileName),
          key: variant.fileKey,
          context: _context(attachmentId, EvidenceVariantKind.thumbnail),
          expectedContentHash: variant.contentHash,
        );
      } on EncryptedFileCorruptException {
        return null;
      } on FileSystemException {
        return null;
      }
    }
    return null;
  }

  /// Stores the original, or a compressed copy when the original is too large.
  Future<EvidenceAttachmentRecord> _storeFirst(
    String draftId,
    CapturedEvidence captured,
  ) async {
    final (:length, :header) = await _inspect(captured.path);
    if (length == 0) {
      throw const EvidenceException(EvidenceFailureReason.emptyFile);
    }
    final mimeType = evidenceMimeType(
      captured.kind,
      header,
      captured.displayName,
    );
    if (mimeType == null) {
      throw const EvidenceException(EvidenceFailureReason.unsupportedType);
    }

    final limit = _policy.maxFileBytes(captured.kind);
    if (length <= limit) {
      await _checkRoom(draftId, length);
      return _persist(draftId, captured, [
        DerivedMedia.file(
          EvidenceVariantKind.original,
          mimeType,
          captured.path,
        ),
      ]);
    }

    if (!_policy.canCompress(captured.kind) ||
        length > _policy.maxImportBytes) {
      throw const EvidenceException(EvidenceFailureReason.fileTooLarge);
    }
    final derived = await _deriving.run(
      () => _media.derive(captured.kind, captured.path, _workDirectory),
    );
    try {
      final transferLength = await _transferLength(derived);
      if (transferLength == null || transferLength > limit) {
        throw const EvidenceException(EvidenceFailureReason.fileTooLarge);
      }
      await _checkRoom(draftId, transferLength);
      return await _persist(draftId, captured, derived);
    } finally {
      await _deleteDerivedFiles(derived);
    }
  }

  /// Adds a thumbnail and compressed copy. Returns null when none were added,
  /// including when the user removed the evidence in the meantime.
  Future<EvidenceAttachmentRecord?> _addDerivedVariants(
    String attachmentId,
    CapturedEvidence captured,
  ) async {
    final derived = await _media.derive(
      captured.kind,
      captured.path,
      _workDirectory,
    );
    var added = false;
    try {
      for (final media in derived) {
        EvidenceVariantRecord? variant;
        try {
          variant = await _encrypt(attachmentId, media);
          await _records.addVariant(attachmentId, variant);
          added = true;
        } on Object {
          // The original is already safe; only this optional copy is lost.
          if (variant != null) {
            await _deleteQuietly(p.join(_directory.path, variant.fileName));
          }
        }
      }
    } finally {
      await _deleteDerivedFiles(derived);
    }
    return added ? _records.attachment(attachmentId) : null;
  }

  Future<EvidenceAttachmentRecord> _persist(
    String draftId,
    CapturedEvidence captured,
    List<DerivedMedia> media,
  ) async {
    final attachmentId = newOpaqueId('att');
    final variants = <EvidenceVariantRecord>[];
    try {
      for (final item in media) {
        variants.add(await _encrypt(attachmentId, item));
      }
      final record = EvidenceAttachmentRecord(
        attachmentId: attachmentId,
        draftId: draftId,
        kind: captured.kind.name,
        origin: captured.origin.name,
        displayName: captured.displayName,
        addedAt: _clock().toUtc(),
        variants: variants,
      );
      await _records.insertAttachment(record);
      return record;
    } on Object catch (error) {
      for (final variant in variants) {
        await _deleteQuietly(p.join(_directory.path, variant.fileName));
      }
      throw EvidenceException(_failureReason(error));
    }
  }

  Future<EvidenceVariantRecord> _encrypt(
    String attachmentId,
    DerivedMedia media,
  ) async {
    final fileName = '$attachmentId.${media.kind.name}.rmev';
    final destinationPath = p.join(_directory.path, fileName);
    final key = EncryptedFileCodec.newKey();
    final context = _context(attachmentId, media.kind);
    final bytes = media.bytes;

    final info = bytes != null
        ? await _codec.encryptBytes(
            bytes: bytes,
            destinationPath: destinationPath,
            key: key,
            context: context,
          )
        : await _codec.encryptFile(
            sourcePath: media.path!,
            destinationPath: destinationPath,
            key: key,
            context: context,
            maxBytes: _policy.maxImportBytes,
          );

    return EvidenceVariantRecord(
      variant: media.kind.name,
      mimeType: media.mimeType,
      byteLength: info.plainLength,
      storedLength: info.storedLength,
      contentHash: info.contentHash,
      fileName: fileName,
      fileKey: key,
      width: media.width,
      height: media.height,
    );
  }

  Future<void> _checkRoom(String draftId, int byteLength) async {
    final usage = await _records.usage(draftId);
    _policy.checkRoom(
      byteLength: byteLength,
      reportFileCount: usage.draftFileCount,
      reportBytes: usage.draftBytes,
      totalBytes: usage.totalBytes,
      freeBytes: await _freeBytes?.call(),
    );
  }

  Future<({int length, Uint8List header})> _inspect(String path) async {
    try {
      final file = await File(path).open();
      try {
        return (
          length: await file.length(),
          header: await file.read(evidenceHeaderLength),
        );
      } finally {
        await file.close();
      }
    } on FileSystemException {
      throw const EvidenceException(EvidenceFailureReason.captureFailed);
    }
  }

  Future<int?> _transferLength(List<DerivedMedia> derived) async {
    for (final media in derived) {
      if (media.kind != EvidenceVariantKind.transfer) continue;
      return media.bytes?.length ?? await File(media.path!).length();
    }
    return null;
  }

  Future<void> _deleteDerivedFiles(List<DerivedMedia> derived) async {
    for (final media in derived) {
      final path = media.path;
      if (path != null) await _deleteQuietly(path);
    }
  }
}

class _SerialQueue {
  Future<void> _tail = Future.value();

  Future<T> run<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

/// Binds a file to its attachment and role, so swapping two encrypted files is
/// detected when either is opened.
String _context(String attachmentId, EvidenceVariantKind kind) =>
    '$attachmentId/${kind.name}';

EvidenceFailureReason _failureReason(Object error) {
  if (error is EvidenceException) return error.reason;
  if (error is EncryptedFileTooLargeException) {
    return EvidenceFailureReason.fileTooLarge;
  }
  // ENOSPC on Android, iOS, and Linux; ERROR_DISK_FULL on Windows.
  if (error is FileSystemException &&
      const [28, 112].contains(error.osError?.errorCode)) {
    return EvidenceFailureReason.deviceStorageFull;
  }
  return EvidenceFailureReason.storageUnavailable;
}

Future<void> _deleteQuietly(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    // Already gone, or retried by cleanUp on the next start.
  }
}

EvidenceAttachment _toEntity(EvidenceAttachmentRecord record) {
  return EvidenceAttachment(
    attachmentId: record.attachmentId,
    draftId: record.draftId,
    kind: EvidenceKind.values.byName(record.kind),
    origin: EvidenceOrigin.values.byName(record.origin),
    displayName: record.displayName,
    addedAt: record.addedAt,
    variants: [
      for (final variant in record.variants)
        EvidenceVariant(
          kind: EvidenceVariantKind.values.byName(variant.variant),
          mimeType: variant.mimeType,
          byteLength: variant.byteLength,
          contentHash: variant.contentHash,
          width: variant.width,
          height: variant.height,
        ),
    ],
  );
}
