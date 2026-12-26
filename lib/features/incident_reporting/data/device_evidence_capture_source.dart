import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../../../core/identifiers/opaque_id.dart';
import '../domain/entities/evidence_attachment.dart';
import '../domain/entities/evidence_policy.dart';
import '../domain/incident_reporting_services.dart';
import 'evidence_file_type.dart';

/// Captures evidence with the device camera, microphone, and system pickers.
///
/// Every result is moved or copied into [workDirectory], which the vault empties
/// on start, so no plaintext outlives the import.
class DeviceEvidenceCaptureSource implements EvidenceCaptureSource {
  DeviceEvidenceCaptureSource({
    required this.workDirectory,
    this.policy = const EvidencePolicy(),
  });

  final Directory workDirectory;
  final EvidencePolicy policy;

  final _imagePicker = ImagePicker();
  late final _recorder = AudioRecorder();

  /// On phones the image picker returns temporary copies that belong to the app.
  /// On desktop it returns the user's own file, which must never be moved.
  static bool get _picksAreAppCopies => Platform.isAndroid || Platform.isIOS;

  @override
  bool get hasCamera => _imagePicker.supportsImageSource(ImageSource.camera);

  @override
  Future<CapturedEvidence?> takePhoto() => _photo(ImageSource.camera);

  @override
  Future<CapturedEvidence?> choosePhoto() => _photo(ImageSource.gallery);

  @override
  Future<CapturedEvidence?> recordVideo() => _video(ImageSource.camera);

  @override
  Future<CapturedEvidence?> chooseVideo() => _video(ImageSource.gallery);

  @override
  Future<CapturedEvidence?> chooseAudio() {
    return _file(EvidenceKind.audio, () {
      return FilePicker.pickFile(type: FileType.audio);
    });
  }

  @override
  Future<CapturedEvidence?> chooseDocument() {
    return _file(EvidenceKind.document, () {
      return FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: evidenceDocumentExtensions,
      );
    });
  }

  @override
  Future<List<CapturedEvidence>> recoverInterruptedCaptures() async {
    if (!Platform.isAndroid) return const [];
    return _guard(() async {
      final response = await _imagePicker.retrieveLostData();
      final kind = switch (response.type) {
        RetrieveType.image => EvidenceKind.photo,
        RetrieveType.video => EvidenceKind.video,
        _ => null,
      };
      if (response.isEmpty || kind == null) return const [];
      return [
        for (final file in response.files ?? const <XFile>[])
          // Android does not report whether this came from the camera.
          await _adopt(file, kind, EvidenceOrigin.importedFromDevice),
      ];
    });
  }

  @override
  Future<void> startVoiceNote() {
    return _guard(() async {
      if (!await _recorder.hasPermission()) {
        throw const EvidenceException(EvidenceFailureReason.permissionDenied);
      }
      // Mono speech at a low bit rate is already small enough to relay.
      await _recorder.start(
        const RecordConfig(bitRate: 32000, sampleRate: 16000, numChannels: 1),
        path: _workPath('.m4a'),
      );
    });
  }

  @override
  Future<CapturedEvidence?> finishVoiceNote() {
    return _guard(() async {
      final path = await _recorder.stop();
      if (path == null) return null;
      return CapturedEvidence(
        kind: EvidenceKind.voiceNote,
        origin: EvidenceOrigin.capturedInApp,
        path: path,
        displayName: 'Voice note.m4a',
      );
    });
  }

  @override
  Future<void> discardVoiceNote() => _guard(_recorder.cancel);

  Future<CapturedEvidence?> _photo(ImageSource source) {
    return _guard(() async {
      final file = await _imagePicker.pickImage(
        source: source,
        requestFullMetadata: false,
      );
      return file == null
          ? null
          : _adopt(file, EvidenceKind.photo, _originOf(source));
    });
  }

  Future<CapturedEvidence?> _video(ImageSource source) {
    return _guard(() async {
      final file = await _imagePicker.pickVideo(
        source: source,
        maxDuration: policy.maxVideoDuration,
      );
      return file == null
          ? null
          : _adopt(file, EvidenceKind.video, _originOf(source));
    });
  }

  Future<CapturedEvidence?> _file(
    EvidenceKind kind,
    Future<PlatformFile?> Function() pick,
  ) {
    return _guard(() async {
      final file = await pick();
      if (file == null) return null;

      final target = File(_workPath(p.extension(file.name)));
      await copyWithLimit(
        file.readAsByteStream(),
        target,
        maxBytes: policy.maxFileBytes(kind),
      );
      return CapturedEvidence(
        kind: kind,
        origin: EvidenceOrigin.importedFromDevice,
        path: target.path,
        displayName: file.name,
      );
    });
  }

  Future<CapturedEvidence> _adopt(
    XFile file,
    EvidenceKind kind,
    EvidenceOrigin origin,
  ) async {
    final target = _workPath(p.extension(file.path));
    final source = File(file.path);
    if (origin == EvidenceOrigin.capturedInApp || _picksAreAppCopies) {
      try {
        await source.rename(target);
      } on FileSystemException {
        // Renaming fails across storage volumes.
        await source.copy(target);
        await _deleteIfPresent(source);
      }
    } else {
      await source.copy(target);
    }
    return CapturedEvidence(
      kind: kind,
      origin: origin,
      path: target,
      displayName: file.name,
    );
  }

  String _workPath(String extension) =>
      p.join(workDirectory.path, '${newOpaqueId('tmp')}$extension');

  static EvidenceOrigin _originOf(ImageSource source) =>
      source == ImageSource.camera
      ? EvidenceOrigin.capturedInApp
      : EvidenceOrigin.importedFromDevice;

  static Future<void> _deleteIfPresent(File file) async {
    if (await file.exists()) await file.delete();
  }

  /// Turns plugin failures into reasons the UI can explain.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on EvidenceException {
      rethrow;
    } on Object catch (error) {
      // Plugins report refusals as `PlatformException(camera_access_denied, …)`.
      // That type lives in services.dart, which this repository keeps out of
      // feature code, so match its text.
      throw EvidenceException(
        error.toString().contains('access_denied')
            ? EvidenceFailureReason.permissionDenied
            : EvidenceFailureReason.captureFailed,
      );
    }
  }
}

/// Copies [source] to [target] and stops as soon as it exceeds [maxBytes].
///
/// The size a picker reports is not trusted. A failed copy leaves no file.
Future<void> copyWithLimit(
  Stream<List<int>> source,
  File target, {
  required int maxBytes,
}) async {
  final output = await target.open(mode: FileMode.write);
  var copied = 0;
  try {
    await for (final chunk in source) {
      copied += chunk.length;
      if (copied > maxBytes) {
        throw const EvidenceException(EvidenceFailureReason.fileTooLarge);
      }
      await output.writeFrom(chunk);
    }
    await output.close();
  } on Object {
    await output.close().catchError((_) {});
    await target.delete();
    rethrow;
  }
}
