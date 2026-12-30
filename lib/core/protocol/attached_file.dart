import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';

/// One locked photo, recording, or document, as its writer describes it. Phones
/// that carry it can check every piece, but cannot open any.
///
/// It is the readable half of a [PayloadType.attachmentAdded] message. The key
/// is in the other half, which only the coordination centre can open.
class AttachedFile {
  AttachedFile({required this.bytes, required this.hash, required this.pieces})
    : assert(pieces.length == countFor(bytes) * hashBytes);

  /// Reads what another phone wrote. Throws a [FormatException] unless it has
  /// exactly the right form. The sizes are checked before anything is unpacked.
  factory AttachedFile.fromPayload(Object? payload) {
    if (payload
        case {
          'file':
              {
                'bytes': final int bytes,
                'hash': final String hash,
                'pieceBytes': pieceBytes,
                'pieces': final String pieces,
              } &&
              final Map<String, Object?> file,
          'sealed': final String sealed,
        }
        when payload.length == 2 &&
            file.length == 4 &&
            bytes > 0 &&
            bytes <= mostBytes &&
            _hash.hasMatch(hash) &&
            _text.hasMatch(sealed) &&
            _text.hasMatch(pieces) &&
            pieces.length == (countFor(bytes) * hashBytes * 4 / 3).ceil()) {
      return AttachedFile(
        bytes: bytes,
        hash: hash,
        pieces: base64Url.decode(base64Url.normalize(pieces)),
      );
    }
    throw const FormatException('No description of a file.');
  }

  /// A phone checks and keeps this much at once (section 10.6 of the plan).
  static const pieceBytes = 256 * 1024;

  /// The largest video of a report, and room for its encryption. The hashes of
  /// more pieces would not fit into one message.
  static const mostBytes = 64 * 1024 * 1024;

  static const hashBytes = 32;
  static final _hash = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _text = RegExp(r'^[A-Za-z0-9_-]+$');

  /// How many pieces a file with [bytes] has.
  static int countFor(int bytes) => (bytes / pieceBytes).ceil();

  /// Of the locked file, as it is stored.
  final int bytes;

  /// SHA-256 of the whole locked file, in base64url.
  final String hash;

  /// The SHA-256 hashes of all pieces, one after the other.
  final Uint8List pieces;

  int get count => countFor(bytes);

  int lengthOf(int piece) =>
      piece == count - 1 ? bytes - piece * pieceBytes : pieceBytes;

  /// Whether [data] is exactly this piece.
  bool isPiece(int piece, List<int> data) {
    if (piece < 0 || piece >= count || data.length != lengthOf(piece)) {
      return false;
    }
    final found = sha256.convert(data).bytes;
    final start = piece * hashBytes;
    for (var i = 0; i < hashBytes; i++) {
      if (found[i] != pieces[start + i]) return false;
    }
    return true;
  }

  /// What everybody can read.
  Map<String, Object?> toJson() => {
    'file': {
      'bytes': bytes,
      'hash': hash,
      'pieceBytes': pieceBytes,
      'pieces': base64UrlOf(pieces),
    },
  };
}
