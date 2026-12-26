import 'dart:typed_data';

import '../domain/entities/evidence_attachment.dart';

/// File extensions offered in the document picker.
const evidenceDocumentExtensions = [
  'pdf',
  'txt',
  'doc',
  'docx',
  'odt',
  'xls',
  'xlsx',
  'ods',
];

/// Number of leading bytes [evidenceMimeType] needs.
const evidenceHeaderLength = 64;

const _zipDocuments = {
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'odt': 'application/vnd.oasis.opendocument.text',
  'ods': 'application/vnd.oasis.opendocument.spreadsheet',
};

const _legacyOfficeDocuments = {
  'doc': 'application/msword',
  'xls': 'application/vnd.ms-excel',
};

/// Identifies the content from its leading bytes and returns null when it is
/// not an accepted type for [kind].
///
/// A file name alone is never trusted, so an app package renamed to `.jpg` is
/// refused. The extension only separates formats that share a container.
String? evidenceMimeType(EvidenceKind kind, Uint8List header, String fileName) {
  final dot = fileName.lastIndexOf('.');
  final extension = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();

  return switch (kind) {
    EvidenceKind.photo => _photoType(header),
    EvidenceKind.video => _videoType(header),
    EvidenceKind.voiceNote || EvidenceKind.audio => _audioType(header),
    EvidenceKind.document => _documentType(header, extension),
  };
}

String? _photoType(Uint8List header) {
  if (_hasBytes(header, 0, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (_hasBytes(header, 0, [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (_hasText(header, 0, 'RIFF') && _hasText(header, 8, 'WEBP')) {
    return 'image/webp';
  }
  const heifBrands = ['heic', 'heix', 'hevc', 'mif1', 'msf1'];
  if (heifBrands.contains(_mediaBrand(header))) return 'image/heic';
  return null;
}

String? _videoType(Uint8List header) {
  final brand = _mediaBrand(header);
  if (brand != null) {
    if (brand.startsWith('M4A')) return null;
    if (brand.startsWith('he') || brand == 'mif1') return null;
    if (brand == 'qt  ') return 'video/quicktime';
    return brand.startsWith('3g') ? 'video/3gpp' : 'video/mp4';
  }
  if (_hasBytes(header, 0, [0x1A, 0x45, 0xDF, 0xA3])) return 'video/webm';
  return null;
}

String? _audioType(Uint8List header) {
  final brand = _mediaBrand(header);
  if (brand != null) {
    if (brand.startsWith('he') || brand == 'mif1') return null;
    return brand.startsWith('3g') ? 'audio/3gpp' : 'audio/mp4';
  }
  if (_hasText(header, 0, 'RIFF') && _hasText(header, 8, 'WAVE')) {
    return 'audio/wav';
  }
  if (_hasText(header, 0, 'OggS')) return 'audio/ogg';
  if (_hasText(header, 0, 'fLaC')) return 'audio/flac';
  if (_hasText(header, 0, '#!AMR')) return 'audio/amr';
  if (_hasText(header, 0, 'ID3')) return 'audio/mpeg';
  if (header.length > 1 && header[0] == 0xFF) {
    // Layer bits 00 mean AAC in an ADTS stream; other values mean MPEG audio.
    if (header[1] & 0xF6 == 0xF0) return 'audio/aac';
    if (header[1] & 0xE0 == 0xE0) return 'audio/mpeg';
  }
  return null;
}

String? _documentType(Uint8List header, String extension) {
  if (_hasText(header, 0, '%PDF')) return 'application/pdf';
  if (_hasBytes(header, 0, [0x50, 0x4B, 0x03, 0x04])) {
    return _zipDocuments[extension];
  }
  if (_hasBytes(header, 0, [0xD0, 0xCF, 0x11, 0xE0])) {
    return _legacyOfficeDocuments[extension];
  }
  if (extension == 'txt' && !header.contains(0)) return 'text/plain';
  return null;
}

/// The four-character brand of an ISO media file (MP4, MOV, 3GP, HEIC).
String? _mediaBrand(Uint8List header) {
  if (header.length < 12 || !_hasText(header, 4, 'ftyp')) return null;
  return String.fromCharCodes(header, 8, 12);
}

bool _hasText(Uint8List header, int offset, String text) =>
    _hasBytes(header, offset, text.codeUnits);

bool _hasBytes(Uint8List header, int offset, List<int> expected) {
  if (header.length < offset + expected.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (header[offset + i] != expected[i]) return false;
  }
  return true;
}
