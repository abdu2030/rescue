import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../protocol/attached_file.dart';
import '../protocol/canonical_json.dart';

/// A locked file, by the message that describes it.
typedef StoredFile = ({
  String keyId,
  String messageId,
  int bytes,

  /// How many pieces are here and checked, from the first one on.
  int pieces,
});

/// Reads [file] once and calculates all of its hashes, away from the screen.
/// Throws when it cannot be read, or when it is empty or too large.
Future<AttachedFile> describeFile(File file) {
  final path = file.path;
  return Isolate.run(() => _describe(path));
}

AttachedFile _describe(String path) {
  final reader = File(path).openSync();
  try {
    final bytes = reader.lengthSync();
    if (bytes == 0 || bytes > AttachedFile.mostBytes) {
      throw FormatException('A file with $bytes bytes cannot travel.');
    }
    final whole = _Result();
    final hasher = sha256.startChunkedConversion(whole);
    final pieces = BytesBuilder(copy: false);
    for (var from = 0; from < bytes; from += AttachedFile.pieceBytes) {
      final piece = _read(reader, min(AttachedFile.pieceBytes, bytes - from));
      if (piece == null) throw const FileSystemException('It became shorter.');
      hasher.add(piece);
      pieces.add(sha256.convert(piece).bytes);
    }
    hasher.close();
    return AttachedFile(
      bytes: bytes,
      hash: whole.text,
      pieces: pieces.toBytes(),
    );
  } finally {
    reader.closeSync();
  }
}

/// Null when the file is gone or shorter.
Future<Uint8List?> readPart(
  File file, {
  required int from,
  required int length,
}) async {
  try {
    final reader = await file.open();
    try {
      await reader.setPosition(from);
      return _read(reader, length);
    } finally {
      await reader.close();
    }
  } on FileSystemException {
    return null;
  }
}

Uint8List? _read(RandomAccessFile reader, int length) {
  final data = Uint8List(length);
  var filled = 0;
  while (filled < length) {
    final count = reader.readIntoSync(data, filled);
    if (count == 0) return null;
    filled += count;
  }
  return data;
}

class _Result implements Sink<Digest> {
  late final String text;

  @override
  void add(Digest digest) => text = base64UrlOf(digest.bytes);

  @override
  void close() {}
}
