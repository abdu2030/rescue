import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:v_video_compressor/v_video_compressor.dart';

import '../domain/entities/evidence_attachment.dart';

/// An unencrypted thumbnail or compressed copy, either in memory or as a
/// temporary file.
class DerivedMedia {
  const DerivedMedia.bytes(
    this.kind,
    this.mimeType,
    Uint8List this.bytes, {
    this.width,
    this.height,
  }) : path = null;

  const DerivedMedia.file(
    this.kind,
    this.mimeType,
    String this.path, {
    this.width,
    this.height,
  }) : bytes = null;

  final EvidenceVariantKind kind;
  final String mimeType;
  final Uint8List? bytes;
  final String? path;
  final int? width;
  final int? height;
}

abstract interface class EvidenceMediaProcessor {
  /// Creates what it can. Unsupported or damaged media gives an empty list,
  /// because the original is still useful without a preview.
  Future<List<DerivedMedia>> derive(
    EvidenceKind kind,
    String sourcePath,
    Directory workDirectory,
  );
}

class DeviceEvidenceMediaProcessor implements EvidenceMediaProcessor {
  const DeviceEvidenceMediaProcessor();

  static const _videoTimeout = Duration(minutes: 3);

  @override
  Future<List<DerivedMedia>> derive(
    EvidenceKind kind,
    String sourcePath,
    Directory workDirectory,
  ) async {
    switch (kind) {
      case EvidenceKind.photo:
        try {
          return await Isolate.run(() => derivePhotoVariants(sourcePath));
        } on Object {
          return const [];
        }
      case EvidenceKind.video:
        return [
          ?await _videoThumbnail(sourcePath, workDirectory),
          ?await _compressedVideo(sourcePath, workDirectory),
        ];
      case EvidenceKind.voiceNote ||
          EvidenceKind.audio ||
          EvidenceKind.document:
        return const [];
    }
  }

  Future<DerivedMedia?> _videoThumbnail(
    String sourcePath,
    Directory workDirectory,
  ) async {
    if (!_supportsVideo) return null;
    try {
      final result = await VVideoCompressor().getVideoThumbnail(
        sourcePath,
        VVideoThumbnailConfig(
          maxWidth: _thumbnailEdge,
          maxHeight: _thumbnailEdge,
          quality: 70,
          // The plugin expects a directory here, not a file name.
          outputPath: workDirectory.path,
        ),
      );
      if (result == null) return null;
      return DerivedMedia.file(
        EvidenceVariantKind.thumbnail,
        'image/jpeg',
        result.thumbnailPath,
        width: result.width,
        height: result.height,
      );
    } on Object {
      return null;
    }
  }

  Future<DerivedMedia?> _compressedVideo(
    String sourcePath,
    Directory workDirectory,
  ) async {
    if (!_supportsVideo) return null;
    final compressor = VVideoCompressor();
    try {
      final result = await compressor
          .compressVideo(
            sourcePath,
            VVideoCompressionConfig(
              quality: VVideoCompressQuality.low,
              outputPath: workDirectory.path,
              // The original may contain the recording location, so it must not
              // stand in for the copy meant for relay.
              fallbackToOriginalIfNotSmaller: false,
              includeMetadata: false,
              copyMetadata: false,
            ),
          )
          .timeout(
            _videoTimeout,
            onTimeout: () async {
              await compressor.cancelCompression();
              return null;
            },
          );
      if (result == null || result.usedOriginalFile) return null;
      return DerivedMedia.file(
        EvidenceVariantKind.transfer,
        'video/mp4',
        result.compressedFilePath,
      );
    } on Object {
      return null;
    }
  }

  static bool get _supportsVideo => Platform.isAndroid || Platform.isIOS;
}

const _thumbnailEdge = 320;
const _transferEdge = 1600;

/// Larger images could exhaust memory on a low-end phone when decoded.
const _maxDecodedPixels = 60 * 1000 * 1000;

/// Decodes a photo and returns a compressed copy and a thumbnail, both without
/// EXIF data such as GPS position. Runs in a background isolate.
List<DerivedMedia> derivePhotoVariants(String sourcePath) {
  final bytes = File(sourcePath).readAsBytesSync();
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (decoder == null || info == null) return const [];
  if (info.width * info.height > _maxDecodedPixels) return const [];

  final decoded = decoder.decode(bytes, frame: 0);
  if (decoded == null) return const [];

  final transfer = _shrink(img.bakeOrientation(decoded), _transferEdge);
  final thumbnail = _shrink(transfer, _thumbnailEdge);
  return [
    _jpeg(EvidenceVariantKind.transfer, transfer, quality: 75),
    _jpeg(EvidenceVariantKind.thumbnail, thumbnail, quality: 70),
  ];
}

img.Image _shrink(img.Image image, int longestEdge) {
  if (image.width <= longestEdge && image.height <= longestEdge) return image;
  return image.width >= image.height
      ? img.copyResize(
          image,
          width: longestEdge,
          interpolation: img.Interpolation.average,
        )
      : img.copyResize(
          image,
          height: longestEdge,
          interpolation: img.Interpolation.average,
        );
}

DerivedMedia _jpeg(
  EvidenceVariantKind kind,
  img.Image image, {
  required int quality,
}) {
  image.exif = img.ExifData();
  return DerivedMedia.bytes(
    kind,
    'image/jpeg',
    img.encodeJpg(image, quality: quality),
    width: image.width,
    height: image.height,
  );
}
