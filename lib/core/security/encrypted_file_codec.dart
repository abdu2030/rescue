import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Digest, sha256;
import 'package:cryptography/cryptography.dart'
    show Mac, SecretBox, SecretBoxAuthenticationError, SecretKey, Xchacha20;

/// Tells the coordination centre how a file is encrypted, see
/// [EncryptedFileCodec].
const encryptedFileFormat = 'rmev-v1';

class EncryptedFileInfo {
  const EncryptedFileInfo({
    required this.plainLength,
    required this.storedLength,
    required this.contentHash,
  });

  final int plainLength;
  final int storedLength;

  /// `sha256:` followed by the unpadded base64url digest of the plaintext.
  final String contentHash;
}

class EncryptedFileTooLargeException implements Exception {
  const EncryptedFileTooLargeException(this.maxBytes);

  final int maxBytes;

  @override
  String toString() =>
      'EncryptedFileTooLargeException: more than $maxBytes bytes.';
}

/// The file was truncated, reordered, modified, or opened with the wrong key.
class EncryptedFileCorruptException implements Exception {
  const EncryptedFileCorruptException();

  @override
  String toString() =>
      'EncryptedFileCorruptException: the encrypted file failed verification.';
}

/// Encrypts files in authenticated chunks, so large media never has to be held
/// in memory.
///
/// Layout: `RMEV`, version, chunk size, 19-byte nonce prefix, then chunks of
/// XChaCha20-Poly1305 ciphertext each followed by its 16-byte tag. A chunk nonce
/// is the prefix, the chunk index, and a last-chunk flag, so dropping, moving,
/// or truncating chunks fails verification. The header and caller context are
/// authenticated with every chunk.
class EncryptedFileCodec {
  const EncryptedFileCodec({this.chunkSize = 64 * 1024});

  static const keyLength = 32;

  final int chunkSize;

  static Uint8List newKey([Random? random]) {
    final source = random ?? Random.secure();
    return Uint8List.fromList(
      List<int>.generate(keyLength, (_) => source.nextInt(256)),
    );
  }

  Future<EncryptedFileInfo> encryptFile({
    required String sourcePath,
    required String destinationPath,
    required Uint8List key,
    required String context,
    required int maxBytes,
  }) {
    final size = chunkSize;
    return Isolate.run(() async {
      final input = File(sourcePath).openSync();
      try {
        return await _encrypt(
          read: (count) => _readFully(input, count),
          destinationPath: destinationPath,
          key: key,
          context: context,
          chunkSize: size,
          maxBytes: maxBytes,
        );
      } finally {
        input.closeSync();
      }
    });
  }

  Future<EncryptedFileInfo> encryptBytes({
    required Uint8List bytes,
    required String destinationPath,
    required Uint8List key,
    required String context,
  }) {
    final size = chunkSize;
    return Isolate.run(() {
      var offset = 0;
      return _encrypt(
        read: (count) {
          final end = min(offset + count, bytes.length);
          final chunk = Uint8List.sublistView(bytes, offset, end);
          offset = end;
          return chunk;
        },
        destinationPath: destinationPath,
        key: key,
        context: context,
        chunkSize: size,
        maxBytes: bytes.length,
      );
    });
  }

  /// Decrypts a whole file into memory. Use only for small content such as
  /// thumbnails. Throws [EncryptedFileCorruptException] when verification fails.
  Future<Uint8List> decryptToBytes({
    required String sourcePath,
    required Uint8List key,
    required String context,
    required String expectedContentHash,
  }) {
    return Isolate.run(() async {
      final output = BytesBuilder(copy: false);
      final digest = _DigestSink();
      final hash = sha256.startChunkedConversion(digest);
      await _decrypt(
        sourcePath: sourcePath,
        key: key,
        context: context,
        onChunk: (chunk) {
          hash.add(chunk);
          output.add(chunk);
        },
      );
      hash.close();
      if (_formatHash(digest.value) != expectedContentHash) {
        throw const EncryptedFileCorruptException();
      }
      return output.takeBytes();
    });
  }
}

const _magic = [0x52, 0x4D, 0x45, 0x56]; // RMEV
const _version = 1;
const _noncePrefixLength = 19;
const _headerLength = 4 + 1 + 4 + _noncePrefixLength;
const _tagLength = 16;
const _maxChunkSize = 1024 * 1024;

Future<EncryptedFileInfo> _encrypt({
  required Uint8List Function(int count) read,
  required String destinationPath,
  required Uint8List key,
  required String context,
  required int chunkSize,
  required int maxBytes,
}) async {
  final cipher = Xchacha20.poly1305Aead();
  final secretKey = SecretKey(key);
  final header = _newHeader(chunkSize);
  final authenticatedData = _authenticatedData(header, context);
  final digest = _DigestSink();
  final hash = sha256.startChunkedConversion(digest);
  final partial = File('$destinationPath.part');
  var plainLength = 0;

  try {
    final output = partial.openSync(mode: FileMode.write);
    try {
      output.writeFromSync(header);
      var chunk = read(chunkSize);
      for (var index = 0; ; index++) {
        final next = chunk.length < chunkSize ? Uint8List(0) : read(chunkSize);
        final isLast = next.isEmpty;

        plainLength += chunk.length;
        if (plainLength > maxBytes) {
          throw EncryptedFileTooLargeException(maxBytes);
        }
        hash.add(chunk);

        final box = await cipher.encrypt(
          chunk,
          secretKey: secretKey,
          nonce: _nonce(header, index, isLast: isLast),
          aad: authenticatedData,
        );
        output.writeFromSync(box.cipherText);
        output.writeFromSync(box.mac.bytes);

        if (isLast) break;
        chunk = next;
      }
      output.flushSync();
    } finally {
      output.closeSync();
    }

    // The final name only ever refers to a complete file.
    final storedLength = partial.lengthSync();
    partial.renameSync(destinationPath);
    hash.close();
    return EncryptedFileInfo(
      plainLength: plainLength,
      storedLength: storedLength,
      contentHash: _formatHash(digest.value),
    );
  } on Object {
    if (partial.existsSync()) partial.deleteSync();
    rethrow;
  }
}

Future<void> _decrypt({
  required String sourcePath,
  required Uint8List key,
  required String context,
  required void Function(Uint8List chunk) onChunk,
}) async {
  final cipher = Xchacha20.poly1305Aead();
  final secretKey = SecretKey(key);
  final input = File(sourcePath).openSync();

  try {
    final header = _readFully(input, _headerLength);
    final chunkSize = _chunkSizeFrom(header);
    final authenticatedData = _authenticatedData(header, context);
    final storedChunkSize = chunkSize + _tagLength;

    var stored = _readFully(input, storedChunkSize);
    for (var index = 0; ; index++) {
      if (stored.length < _tagLength) {
        throw const EncryptedFileCorruptException();
      }
      final next = stored.length < storedChunkSize
          ? Uint8List(0)
          : _readFully(input, storedChunkSize);
      final isLast = next.isEmpty;
      final cipherLength = stored.length - _tagLength;

      final List<int> plain;
      try {
        plain = await cipher.decrypt(
          SecretBox(
            Uint8List.sublistView(stored, 0, cipherLength),
            nonce: _nonce(header, index, isLast: isLast),
            mac: Mac(Uint8List.sublistView(stored, cipherLength)),
          ),
          secretKey: secretKey,
          aad: authenticatedData,
        );
      } on SecretBoxAuthenticationError {
        throw const EncryptedFileCorruptException();
      }
      onChunk(plain is Uint8List ? plain : Uint8List.fromList(plain));

      if (isLast) break;
      stored = next;
    }
  } finally {
    input.closeSync();
  }
}

Uint8List _newHeader(int chunkSize) {
  if (chunkSize < 1 || chunkSize > _maxChunkSize) {
    throw ArgumentError.value(chunkSize, 'chunkSize', 'is out of range');
  }
  final random = Random.secure();
  final header = Uint8List(_headerLength)
    ..setAll(0, _magic)
    ..[4] = _version;
  ByteData.sublistView(header).setUint32(5, chunkSize);
  for (var i = 9; i < _headerLength; i++) {
    header[i] = random.nextInt(256);
  }
  return header;
}

int _chunkSizeFrom(Uint8List header) {
  if (header.length != _headerLength || header[4] != _version) {
    throw const EncryptedFileCorruptException();
  }
  for (var i = 0; i < _magic.length; i++) {
    if (header[i] != _magic[i]) throw const EncryptedFileCorruptException();
  }
  final chunkSize = ByteData.sublistView(header).getUint32(5);
  if (chunkSize < 1 || chunkSize > _maxChunkSize) {
    throw const EncryptedFileCorruptException();
  }
  return chunkSize;
}

Uint8List _nonce(Uint8List header, int index, {required bool isLast}) {
  final nonce = Uint8List(24)
    ..setAll(0, Uint8List.sublistView(header, 9, _headerLength));
  ByteData.sublistView(nonce).setUint32(_noncePrefixLength, index);
  nonce[23] = isLast ? 1 : 0;
  return nonce;
}

Uint8List _authenticatedData(Uint8List header, String context) {
  return Uint8List.fromList([...header, ...utf8.encode(context)]);
}

/// Reads [count] bytes, returning fewer only at the end of the file.
Uint8List _readFully(RandomAccessFile file, int count) {
  final buffer = Uint8List(count);
  var filled = 0;
  while (filled < count) {
    final read = file.readIntoSync(buffer, filled);
    if (read <= 0) break;
    filled += read;
  }
  return filled == count ? buffer : Uint8List.sublistView(buffer, 0, filled);
}

String _formatHash(Digest digest) {
  return 'sha256:${base64UrlEncode(digest.bytes).replaceAll('=', '')}';
}

class _DigestSink implements Sink<Digest> {
  late final Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
