import 'dart:typed_data';

import '../../../core/protocol/attached_file.dart';
import '../../../core/protocol/refusal_pauses.dart';

/// A photo or recording that this phone has, or has a place for. It is locked,
/// and nobody here knows what it shows.
class FileItem implements NamedMessage {
  const FileItem({
    required this.keyId,
    required this.messageId,
    required this.bytes,
    required this.pieces,
  });

  @override
  final String keyId;

  /// Of the message that describes the file.
  @override
  final String messageId;
  final int bytes;

  /// How many pieces are here and checked, from the first one on.
  final int pieces;

  int get count => AttachedFile.countFor(bytes);

  bool get isComplete => pieces == count;
}

/// What became of a piece.
enum StoredPiece {
  kept,

  /// It is not what the writer of the file signed.
  damaged,

  /// This phone cannot or need not store it.
  notKept,
}

/// The locked files on this phone, its own and those of others.
abstract interface class FileStock {
  /// The most important first. A file that this phone has no place for is
  /// missing.
  Future<List<FileItem>> load();

  /// Null when this is not here, or may not leave any more.
  Future<Uint8List?> read(
    FileItem item, {
    required int from,
    required int length,
  });

  /// Checks the next piece of a file and stores it.
  Future<StoredPiece> add(
    FileItem item, {
    required int piece,
    required Uint8List data,
  });
}
